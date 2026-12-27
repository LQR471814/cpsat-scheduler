import CpsatScheduler

import Std.Time

open CpsatScheduler

def costTable := Constraints.CostDemand.Table.ofPERT {
  optimistic := int (2 * StandardUnits.fifteen_minute)
  expected := int (3 * StandardUnits.fifteen_minute)
  pessimistic := int (4 * StandardUnits.fifteen_minute)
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

def buildTask (m : Model α) (startCfg : StartVarConfig m)
  (costCfg : Constraints.CostDemand.Table) :=
  let m := m.startVar startCfg
  let start := m.result
  let m := m.costDemandVars costCfg .always
  m.addTask .none start
    m.result.demand
    m.result.cost

def addList (l : List CpsatSolver.IntVar) : CpsatSolver.LinearExpr :=
  match l with
  | .nil => .const ⟨0⟩
  | .cons head next =>
    .add (.var head) (addList next)

def model : (Model Unit) × (Solution → IO Unit) :=
  let m := Model.empty {
    horizon := Horizon.ofStandardTime
      epoch horizonEnd StandardUnits.atomicDuration
    units := StandardUnits.units
  }
  let m := buildTask m {
    startAfter := .none
    startBefore := .none
    label := .some "task 1"
    unit := StandardUnits.atomic
  } costTable
  let t1 := m.result
  let m := buildTask m {
    startAfter := .none
    startBefore := .none
    label := .some "task 2"
    unit := StandardUnits.atomic
  } costTable
  let t2 := m.result
  let m := m.setObjective (.minimize (addList [ t1.cost, t2.cost ]))
  (
    m.withResult (),
    fun solution => do
      match solution.raw with
      | .feasible res | .optimal res =>
        IO.println s!"t1_start: {res.ints.get? t1.start.intVar.id}"
        IO.println s!"t2_start: {res.ints.get? t2.start.intVar.id}"
        IO.println s!"t1_demand: {res.ints.get? t1.demand.id}"
        IO.println s!"t2_demand: {res.ints.get? t2.demand.id}"
        IO.println s!"t1_cost: {res.ints.get? t1.cost.id}"
        IO.println s!"t2_cost: {res.ints.get? t2.cost.id}"
        IO.println s!"objective: {res.objectiveValue}"
        IO.println res.objectiveValue
      | _ =>
        IO.println "model error"
  )

def main : IO Unit := do
  let py ← Python.DaemonProcess.spawn { path := "./.venv/bin/python3" } #[]
  try
    let ⟨model, handleSolution⟩ := model
    let solution ← model.solve py
      |> EIO.toIO fun err => IO.userError err
    handleSolution solution
  finally
    py.child.kill
    py.child.wait

-- TODO planning:
-- 1. WIP features: objective fn
-- 2. begin use, discover gaps

