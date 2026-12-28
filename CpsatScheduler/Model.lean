module

public import CpsatScheduler.Time
public import CpsatScheduler.Constraints.Packing
import Std.Data.TreeMap.Basic
import all Std.Time.DateTime.Timestamp
import all Std.Time.Duration

namespace CpsatScheduler

open CpsatSolver

public structure StartRangeRequest where
  label : Option String
  after : CpsatSolver.Int64
  before : CpsatSolver.Int64

public structure Model (α : Type) where
  raw : Model.Raw Unit
  lastTaskID : ℕ
  time : TimeConfig
  tasks : Std.TreeMap ℕ (Task time)
  result : α
  startRanges : List StartRangeRequest := []

public def Model.empty (time : TimeConfig) : Model Unit := {
  raw := Model.Raw.empty
  lastTaskID := 0
  tasks := Std.TreeMap.empty
  time := time
  result := ()
  startRanges := []
}

@[expose] public def Model.units (m : Model α) :=
  m.time.units

@[expose] public def Model.horizon (m : Model α) :=
  m.time.horizon

def Model.nextTaskID (m : Model α) : ℕ := m.lastTaskID + 1

public def Model.withResult (m : Model α) (res : β) : Model β :=
  { m with result := res }

public def Model.newIntVar (m : Model α)
  (domain : NonemptyDomain)
  (label : Option String := none) :
    Model IntVar :=
  let raw := m.raw.newIntVar domain label
  { m with raw := raw.withResult (), result := raw.result }

public def Model.newBoolVar (m : Model α)
  (label : Option String := none) :
    Model BoolVar :=
  let raw := m.raw.newBoolVar label
  { m with raw := raw.withResult (), result := raw.result }

public def Model.newFixedSizeIntervalVar (m : Model α)
  (start : LinearExpr) (size : CpsatSolver.Int64)
  (size_nonneg : (0 : ℤ) ≤ size)
  (label : Option String := none) :
    Model FixedSizeIntervalVar :=
  let raw := m.raw.newFixedSizeIntervalVar start size size_nonneg label
  { m with raw := raw.withResult (), result := raw.result }

public def Model.addConstraint (m : Model α) (constraint : Constraint) :
    Model α :=
  { m with raw := m.raw.addConstraint constraint }

public def Model.setObjective (m : Model α) (o : Objective) :
    Model Unit :=
  { m with raw := m.raw.setObjective o, result := () }

public def Model.addTask (m : Model α)
  (label : Option String)
  (start : UnitAwareIntVar m.units)
  (demand cost : IntVar) :
    Model (Task m.time) :=
  let task : Task m.time := {
    id := m.nextTaskID
    label, start, demand, cost
  }
  { m with
    result := task
    lastTaskID := m.nextTaskID
    tasks := m.tasks.insert m.nextTaskID task }

public structure StartVarConfig (m : Model α) where
  label : Option String := .none
  unit : m.units.elem
  startAfter : Option (m.horizon.ValidTimestamp ↑unit)
  startBefore : Option (m.horizon.ValidTimestamp ↑unit)

public def Model.startVar (m : Model α) (cfg : StartVarConfig m) :
    Model (UnitAwareIntVar m.units) :=
  let rawLeft : CpsatSolver.Int64 := match cfg.startAfter with
    | .some startAfter => (m.horizon.toScheduleTime cfg.unit startAfter).toInt64
    | .none => m.horizon.start
  let rawRight : CpsatSolver.Int64 := match cfg.startBefore with
    | .some startBefore => (m.horizon.toScheduleTime cfg.unit startBefore).toInt64
    | .none => m.horizon.end
  -- Ordered unconditionally; a reversed range is reported at solve time.
  let left := Int64.min' rawLeft rawRight
  let right := Int64.max' rawLeft rawRight
  have left_le_right : left ≤ right :=
    le_trans (Int64.min'_le_left rawLeft rawRight) (Int64.le_max'_left rawLeft rawRight)
  let domain : NonemptyDomain := {
    domain := {
      intervals := [
        { left, right, left_le_right }
      ]
      pairwise := by
        exact
          List.pairwise_singleton Interval.separated
            { left, right, left_le_right }
    }
    nonempty := by
      exact List.cons_ne_nil ({ left, right, left_le_right } : Interval) []
  }
  let raw := m.raw.newIntVar domain cfg.label
  { m with
      raw := raw.withResult ()
      startRanges := { label := cfg.label, after := rawLeft, before := rawRight } ::
        m.startRanges
      result := {
        intVar := raw.result
        scale := cfg.unit
      } }

public def Model.constrainPack (m : Model α)
  (allocs : List Constraints.Cumulative.Alloc)
  (allocUnit : m.units.elem := m.units.atomic) :
    Except String (Model α) := do
  let raw ← Constraints.Cumulative.pack (P := m.time) m.raw
    m.tasks.values allocs allocUnit
  return { m with raw := raw.withResult () }

public structure Solution where
  model : Model Unit
  raw : CpsatSolver.Solution

public def Model.horizonErrors (m : Model α) : List String :=
  m.tasks.toList.filterMap fun (_, task) =>
    if m.horizon.contains_interval task.start.intVar.domainHull then none
    else
      let name := task.label.getD (toString task.id)
      some s!"task {name}: start domain
[{task.start.intVar.domainHull.left.val}, {task.start.intVar.domainHull.right.val}]
is outside the horizon [{m.horizon.start.val}, {m.horizon.end.val}]"

public def Model.startOrderErrors (m : Model α) : List String :=
  m.startRanges.filterMap fun r =>
    if r.after.val ≤ r.before.val then none
    else
      let name := r.label.getD "<unlabeled>"
      some s!"start range {name}: after {r.after.val} is greater than before {r.before.val}"

public def Model.solve (m : Model α) (py : Python.DaemonProcess) :
    EIO String Solution := do
  match m.horizonErrors ++ m.startOrderErrors with
  | [] => pure ()
  | errors =>
    throw s!"model validation failed:\n{String.intercalate "\n" errors}"
  let model ← m.raw.finalize?
    |> Except.mapError (s!"finalize model: {·}")
    |> EIO.ofExcept
  let solution ← model.solve py
    |> EIO.adapt (s!"solve: {·}")
  pure {
    model := m.withResult ()
    raw := solution
  }

end CpsatScheduler

