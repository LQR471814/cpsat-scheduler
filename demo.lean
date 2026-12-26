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
  fun (start_in_horizon : m.horizon.contains_interval
    m.result.intVar.domainHull) =>
    let m := m.costDemandVars costCfg .always
    m.addTask .none start
      m.result.demand
      m.result.cost start_in_horizon

namespace TaskCostSum

open CpsatSolver

variable {T : TimeConfig}

/-- Lower bound of a task's cost variable. -/
def lo (t : Task T) : ℤ := t.cost.domainHull.left
/-- Upper bound of a task's cost variable. -/
def hi (t : Task T) : ℤ := t.cost.domainHull.right

def costLo (ts : List (Task T)) : ℤ := (ts.map lo).sum
def costHi (ts : List (Task T)) : ℤ := (ts.map hi).sum

@[simp] theorem costLo_nil : costLo ([] : List (Task T)) = 0 := rfl
@[simp] theorem costHi_nil : costHi ([] : List (Task T)) = 0 := rfl
@[simp] theorem costLo_cons (t : Task T) (ts) :
    costLo (t :: ts) = lo t + costLo ts := by simp [costLo]
@[simp] theorem costHi_cons (t : Task T) (ts) :
    costHi (t :: ts) = hi t + costHi ts := by simp [costHi]

theorem lo_le_hi (t : Task T) : lo t ≤ hi t :=
  t.cost.domainHull.left_le_right

/-- Precondition: every cost is nonnegative and the total upper bound fits
    in Int64. Nonnegativity makes every partial sum fit as well. -/
def Fits (ts : List (Task T)) : Prop :=
  (∀ t ∈ ts, 0 ≤ lo t) ∧ costHi ts ≤ Int64.max

instance (ts : List (Task T)) : Decidable (Fits ts) := by
  unfold Fits; infer_instance

theorem costLo_nonneg {ts : List (Task T)} (h : ∀ t ∈ ts, 0 ≤ lo t) :
    0 ≤ costLo ts := by
  induction ts with
  | nil => simp
  | cons t ts ih =>
    simp only [List.mem_cons, forall_eq_or_imp] at h
    simp only [costLo_cons]
    linarith [ih h.2, h.1]

theorem costLo_le_costHi (ts : List (Task T)) : costLo ts ≤ costHi ts := by
  induction ts with
  | nil => simp
  | cons t ts ih => simp only [costLo_cons, costHi_cons]; linarith [lo_le_hi t]

theorem Fits.tail {t : Task T} {ts : List (Task T)} (h : Fits (t :: ts)) :
    Fits ts := by
  obtain ⟨hnn, hmax⟩ := h
  simp only [List.mem_cons, forall_eq_or_imp] at hnn
  refine ⟨hnn.2, ?_⟩
  simp only [costHi_cons] at hmax
  linarith [hnn.1, lo_le_hi t]

end TaskCostSum

open TaskCostSum in
/-- Sum of task costs, with the resulting interval exactly
    `[costLo ts, costHi ts]`. -/
def taskCostSum {T : TimeConfig} : (ts : List (Task T)) → Fits ts →
    { e : CpsatSolver.LinearExpr //
        (e.interval.left : ℤ) = costLo ts ∧
        (e.interval.right : ℤ) = costHi ts }
  | [], _ =>
    ⟨.const (int 0), by
      simp [CpsatSolver.LinearExpr.const, CpsatSolver.Interval.ofValue,
        CpsatSolver.Int64.of]⟩
  | t :: ts, h =>
    let r := taskCostSum ts h.tail
    have hnn : 0 ≤ lo t := h.1 t (List.mem_cons_self ..)
    have hrest : 0 ≤ costLo ts := costLo_nonneg h.tail.1
    have hmax : hi t + costHi ts ≤ CpsatSolver.Int64.max := by
      simpa using h.2
    have hle := costLo_le_costHi ts
    have hlh := lo_le_hi t
    ⟨.add (.var t.cost) r.1 (by
        simp only [CpsatSolver.Interval.Nonoverflow.Add,
          CpsatSolver.Int64.Nonoverflow, CpsatSolver.LinearExpr.var,
          r.2.1, r.2.2]
        simp only [lo, hi] at hnn hmax hlh
        refine ⟨⟨?_, ?_⟩, ⟨?_, ?_⟩⟩ <;> linarith),
     by
      simp only [CpsatSolver.LinearExpr.add, CpsatSolver.LinearExpr.var,
        CpsatSolver.Interval.add, CpsatSolver.Interval.of,
        costLo_cons, costHi_cons, lo, hi, r.2.1, r.2.2]
      simp⟩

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
    left_lt_right := by native_decide
  } costTable (by native_decide)
  let t1 := m.result
  let m := buildTask m {
    startAfter := .none
    startBefore := .none
    label := .some "task 2"
    unit := StandardUnits.atomic
    left_lt_right := by native_decide
  } costTable (by native_decide)
  let t2 := m.result
  let m := m.setObjective (.minimize (.add t1.cost t2.cost))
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

