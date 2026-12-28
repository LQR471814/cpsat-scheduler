import CpsatScheduler

import Std.Time

open CpsatScheduler

def costTable := Constraints.CostDemand.Table.ofPERT {
  optimistic := int (4 * StandardUnits.fifteen_minute)
  expected := int (6 * StandardUnits.fifteen_minute)
  pessimistic := int (8 * StandardUnits.fifteen_minute)
  totalCost := int 1000
  points := 3
  range_valid := by native_decide
  points_valid := by native_decide
}

#eval costTable.points[2]? |>.map
  (fun x => Prod.mk x.encodedCost.val x.timeDemanded.val)

def zeroDur := Std.Time.Duration.ofSeconds 0
def fifteenMinute : Std.Time.Duration := zeroDur.addMinutes 15

def epoch : Std.Time.Timestamp := 0
def horizonEnd : Std.Time.Timestamp := Std.Time.Timestamp.ofDurationSinceUnixEpoch
  (zeroDur.addHours 48)

def buildTask (m : Model α) (label : Option String)
  (startCfg : StartVarConfig m)
  (costCfg : Constraints.CostDemand.Table)
  -- ensure that the start unit size (in terms of atomic unit) is larger than
  -- the largest demand (which is also in atomic units)
  (_fits : Constraints.CostDemand.Table.fits costCfg startCfg.unit :=
    by native_decide) :=
  let m := m.startVar {
    startCfg with
      label := label.map (s!"{·}_start") |>.getD "start"
  }
  let start := m.result
  let m := m.costDemandVars costCfg .always
    (label.map (s!"{·}_cost") |>.getD "cost")
    (label.map (s!"{·}_demand") |>.getD "demand")
  let cost := m.result
  m.addTask label start cost.demand cost.cost

def buildContainerTask (m : Model α) (label : Option String)
  (startCfg : StartVarConfig m)
  (contained : List (CpsatScheduler.Task m.time)) :=
  let m := m.startVar {
    startAfter with
      label := label.map (s!"{·}_start") |>.getD "start"
  }
  let start := m.result
  let m := m.costDemandVars costCfg .always


def addList (l : List CpsatSolver.LinearExpr) : CpsatSolver.LinearExpr :=
  match l with
  | .nil => .const ⟨0⟩
  | .cons head next =>
    .add head (addList next)

def totalTaskCost (l : List (CpsatScheduler.Task P)) : CpsatSolver.LinearExpr :=
  addList (l.map (·.cost))

def earlyBias (l : List (CpsatScheduler.Task P)) : CpsatSolver.LinearExpr :=
  let normalizedStartingTime (t : CpsatScheduler.Task P) :=
    t.start.convertExact P.units.atomic
      (by
        have le : P.units.atomic ≤ t.start.scale := by
          by_contra
          apply Int.lt_of_not_ge at this
          change t.start.scale.val < (1 : ℤ) at this
          have h := P.units.pos t.start.scale
          omega
        have div := P.units.divisibility
          t.start.scale.val t.start.scale.mem
          P.units.atomic P.units.has_atomic
          le
        exact div)
  addList (l.map normalizedStartingTime)

def weightedSum (l : List (CpsatSolver.Int64 × CpsatSolver.LinearExpr)) :
    CpsatSolver.LinearExpr :=
  addList (l.map fun p => .mul p.2 p.1)

def model (_zr : Std.Time.TimeZone.ZoneRules) :
    Except String ((Model Unit) × (Solution → IO Unit)) :=
  let m := Model.empty {
    horizon := Horizon.ofStandardTime
      epoch horizonEnd StandardUnits.atomicDuration
    units := StandardUnits.units
  }
  let m := buildTask m "task 1" {
    startAfter := .none
    startBefore := .none
    unit := StandardUnits.four_hour
  } costTable
  let t1 := m.result
  let m := buildTask m "task 2" {
    startAfter := .none
    startBefore := .none
    unit := StandardUnits.four_hour
  } costTable
  let t2 := m.result
  let tasks := m.tasks.values
  let m := buildTask m "task 3" {
    startAfter := .some (Std.Time.Timestamp.ofDurationSinceUnixEpoch
      (zeroDur.addHours 24))
    startBefore := .none
    unit := StandardUnits.four_hour
  } costTable
  let t3 := m.result
  let m := buildTask m "task 4" {
    startAfter := .some (Std.Time.Timestamp.ofDurationSinceUnixEpoch
      (zeroDur.addHours 24))
    startBefore := .none
    unit := StandardUnits.four_hour
  } costTable
  let tasks := m.tasks.values
  let m := m.setObjective (.minimize
    (weightedSum [
      (10, totalTaskCost tasks),
      (1, earlyBias tasks),
    ]))
  do
    let m ← m.constrainPack []
    pure (
      m.withResult (),
      fun solution => do
        match solution.raw with
        | .feasible res | .optimal res =>
          IO.println s!"t1_start: {res.ints.get? t1.start.intVar.id}"
          IO.println s!"t2_start: {res.ints.get? t2.start.intVar.id}"
          IO.println s!"t3_start: {res.ints.get? t3.start.intVar.id}"
          IO.println s!"t1_demand: {res.ints.get? t1.demand.id}"
          IO.println s!"t2_demand: {res.ints.get? t2.demand.id}"
          IO.println s!"t3_demand: {res.ints.get? t3.demand.id}"
          IO.println s!"t1_cost: {res.ints.get? t1.cost.id}"
          IO.println s!"t2_cost: {res.ints.get? t2.cost.id}"
          IO.println s!"t3_cost: {res.ints.get? t3.cost.id}"
          IO.println s!"objective: {res.objectiveValue}"
          IO.println res.objectiveValue
        | .infeasible => IO.println "infeasible"
        | .modelInvalid => IO.println "model invalid"
        | .unknown => IO.println "unknown error"
    )

def main : IO Unit := do
  let py ← Python.DaemonProcess.spawn { path := "./.venv/bin/python3" } []
  try
    let zr ← Std.Time.Database.defaultGetLocalZoneRules
    let ⟨model, handleSolution⟩ ← model zr
      |> EIO.ofExcept
      |> EIO.toIO fun err => IO.userError err
    let solution ← model.solve py
      |> EIO.toIO fun err => IO.userError err
    handleSolution solution
  finally
    py.child.kill
    py.child.wait

-- TODO planning:
-- 2. begin use, discover gaps

