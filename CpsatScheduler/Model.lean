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

public def Model.empty (time : TimeConfig) : Model Unit := {
  raw := Model.Raw.empty
  lastTaskID := 0
  tasks := Std.TreeMap.empty
  time := time
  result := ()
}

@[expose] public def Model.units (m : Model α) :=
  m.time.units

@[expose] public def Model.horizon (m : Model α) :=
  m.time.horizon

def Model.nextTaskID (m : Model α) : ℕ := m.lastTaskID + 1

public def Model.withResult (m : Model α) (res : β) : Model β :=
  { m with result := res }

public def Model.setObjective (m : Model α) (o : Objective) :
    Model Unit :=
  { m with raw := m.raw.setObjective o, result := () }

public def Model.addTask (m : Model α)
  (label : Option String)
  (start : UnitAwareIntVar m.units)
  (demand cost : IntVar)
  (start_in_horizon :
    m.horizon.contains_interval start.intVar.domainHull := by native_decide) :
    Model (Task m.time) :=
  let task : Task m.time := {
    id := m.nextTaskID
    label, start, demand, cost, start_in_horizon
  }
  { m with
    result := task
    lastTaskID := m.nextTaskID
    tasks := m.tasks.insert m.nextTaskID task }

public def ValidStartConstraints {H : Horizon} {unit : Unit.Scale}
  (startAfter startBefore : Option (H.ValidTimestamp unit)) :=
  match startAfter, startBefore with
  | .some startAfter, .some startBefore =>
    unixInt startAfter.time < unixInt startBefore.time
  | _, _ => True

instance : Decidable (ValidStartConstraints b a) := by
  unfold ValidStartConstraints
  split
  repeat infer_instance

public structure StartVarConfig (m : Model α) where
  label : Option String := .none
  unit : m.units.elem
  startAfter : Option (m.horizon.ValidTimestamp ↑unit)
  startBefore : Option (m.horizon.ValidTimestamp ↑unit)
  left_lt_right : ValidStartConstraints startAfter startBefore

public def Model.startVar (m : Model α) (cfg : StartVarConfig m) :
    Model (UnitAwareIntVar m.units) :=
  let left : CpsatSolver.Int64 := match cfg.startAfter with
    | .some startAfter =>
      let result := m.horizon.toScheduleTime cfg.unit startAfter
      result.toInt64
    | .none => m.horizon.start
  let right : CpsatSolver.Int64 := match cfg.startBefore with
    | .some startBefore =>
      let result := m.horizon.toScheduleTime cfg.unit startBefore
      result.toInt64
    | .none => m.horizon.end
  have left_le_right : left ≤ right := by
    unfold left right
    cases h₁ : cfg.startAfter with
    | none =>
      cases h₂ : cfg.startBefore with
      | none => exact m.horizon.startTimes.left_le_right
      | some before => exact before.within_bounds.1
    | some after =>
      cases h₂ : cfg.startBefore with
      | none => exact after.within_bounds.2
      | some before =>
        have h : after.time ≤ before.time := by
          have h' := cfg.left_lt_right
          rw [h₁, h₂] at h'
          unfold ValidStartConstraints at h'
          simp only at h'
          apply Int.le_of_lt at h'
          exact h'
        exact m.horizon.toScheduleTime_val_anti ↑cfg.unit h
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
      result := {
        intVar := raw.result
        scale := cfg.unit
      } }

public structure Solution where
  model : Model Unit
  raw : CpsatSolver.Solution

public def Model.solve (m : Model α) (py : Python.DaemonProcess) :
    EIO String Solution := do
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

