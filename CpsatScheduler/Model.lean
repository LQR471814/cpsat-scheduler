module

public import CpsatScheduler.Time
import Std.Data.TreeMap.Basic
import all Std.Time.DateTime.Timestamp
import all Std.Time.Duration

namespace CpsatScheduler

open CpsatSolver

public structure Model (α : Type) where
  raw : Model.Raw Unit
  lastTaskID : ℕ
  time : TimeConfig
  tasks : Std.TreeMap ℕ (Task time)
  result : α

public def Model.empty (time : TimeConfig) (result : α) : Model α := {
  raw := Model.Raw.empty
  lastTaskID := 0
  tasks := Std.TreeMap.empty
  time := time
  result
}

@[expose] public def Model.units (m : Model α) :=
  m.time.units

@[expose] public def Model.horizon (m : Model α) :=
  m.time.horizon

def Model.nextTaskID (m : Model α) : ℕ := m.lastTaskID + 1

public def Model.addTask (m : Model α)
  (label : Option String)
  (start : UnitAwareIntVar m.units)
  (demand cost : IntVar)
  (start_in_horizon : m.horizon.contains_interval
    start.intVar.domainHull := by native_decide) :
    Model α :=
  { m with
    lastTaskID := m.nextTaskID
    tasks := m.tasks.insert m.nextTaskID {
      id := m.nextTaskID
      label, start, demand, cost, start_in_horizon
    }
  }

public abbrev ValidStartConstraints {H : Horizon} {unit : Unit.Scale}
  (startAfter startBefore : Option (H.ValidTimestamp unit)) :=
  match startAfter, startBefore with
  | .some startAfter, .some startBefore =>
    unixInt startAfter.time < unixInt startBefore.time
  | _, _ => True

public def Model.startVar (m : Model α)
  (unit : m.units.elem)
  (label : Option String)
  (startAfter startBefore : Option (m.horizon.ValidTimestamp unit.val))
  (left_lt_right : ValidStartConstraints startAfter startBefore :=
    by native_decide) :
    Model IntVar :=
  let left : CpsatSolver.Int64 := match startAfter with
    | .some startAfter =>
      let result := m.horizon.toScheduleTime unit startAfter
      result.toInt64
    | .none => m.horizon.start
  let right : CpsatSolver.Int64 := match startBefore with
    | .some startBefore =>
      let result := m.horizon.toScheduleTime unit startBefore
      result.toInt64
    | .none => m.horizon.end
  have left_le_right : left ≤ right := by
    cases startAfter with
    | none =>
      cases startBefore with
      | none => exact m.horizon.startTimes.left_le_right
      | some before => exact before.within_bounds.1
    | some after =>
      cases startBefore with
      | none => exact after.within_bounds.2
      | some before =>
        exact m.horizon.toScheduleTime_val_anti unit.val (Int.le_of_lt left_lt_right)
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
  let raw := m.raw.newIntVar domain label
  { m with
      raw := raw.withResult ()
      result := raw.result }

end CpsatScheduler

