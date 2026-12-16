import CpsatScheduler
import CpsatScheduler.Schedule
import CpsatScheduler.Stats.PERT

open CpsatSolver
open CpsatScheduler CpsatScheduler.Build

private def pert : Stats.PERT.Estimate := ⟨1, 2, 4, by decide, by decide⟩

example : pert.mean = 13 / 6 := by native_decide
example : pert.roundUp = 3 := by native_decide
example : (Stats.PERT.Estimate.of? 5 5 5).map (·.roundUp) = some 5 := by native_decide
example : (Stats.PERT.Estimate.of? 2 1 4).isNone = true := by native_decide
example : (Stats.PERT.Estimate.of? 1 4 3).isNone = true := by native_decide

def xDomain : NonemptyDomain :=
  NonemptyDomain.interval (Interval.of 0 10 ⟨by native_decide, by native_decide⟩ (by native_decide))

def yDomain : NonemptyDomain :=
  NonemptyDomain.interval (Interval.of 0 5 ⟨by native_decide, by native_decide⟩ (by native_decide))

def demo : Model.Raw (IntVar × IntVar) :=
  let m := Model.Raw.empty.newIntVar xDomain (some "x (not a python ident!)")
  let x := m.result
  let m := m.newIntVar yDomain (some "y")
  let y := m.result
  m.withResult (x, y)

def x : IntVar := demo.result.1
def y : IntVar := demo.result.2

example : x.id = 1 ∧ y.id = 2 ∧ demo.counter = 2 := by decide

private def coarse := CpsatSolver.Unit.Scale.of 4
private def params : TaskParams := {
  horizon := Horizon.of (Interval.of 0 7)
  units := CpsatSolver.Unit.Set.of {CpsatSolver.Unit.Scale.atomic, coarse}
}

private def fixture : TaskSpec params := {
  id := 10
  scale := ⟨CpsatSolver.Unit.Scale.atomic, by native_decide⟩
  startDomain := NonemptyDomain.interval (Interval.of 3 4)
  startInHorizon := by
    unfold Horizon.contains_interval
    exact ⟨by native_decide, by native_decide⟩
  costDomain := NonemptyDomain.singleton (int 2)
  costDemand := #[⟨int 1, int 2⟩]
}

private def spec : Spec params := {
  tasks := #[fixture]
  blockedUnit := ⟨coarse, by native_decide⟩
  blocked := #[⟨int 0, int 4⟩]
}

private def eventBuckets : List Int :=
  let config : Schedule.Config := {
    reference := Std.Time.Timestamp.ofSecondsSinceUnixEpoch 0
    atomicDur := Std.Time.Duration.ofSeconds 1
    atomic_dur_pos := by native_decide
  }
  let event : Schedule.Event := {
    start := Std.Time.Timestamp.ofSecondsSinceUnixEpoch 8
    finish := Std.Time.Timestamp.ofSecondsSinceUnixEpoch 16
    in_order := by native_decide
  }
  event.mapOverUnits config coarse (·.val)
    (by unfold Schedule.Config.NonnegStandardTime; native_decide)
    (by unfold Schedule.Config.ScheduleTimeLeMax; native_decide)
    (by unfold Schedule.Config.NonnegStandardTime; native_decide)
    (by unfold Schedule.Config.ScheduleTimeLeMax; native_decide)

example : eventBuckets = [2, 3] := by native_decide

private def verify (py : Python.DaemonProcess) : EIO String Unit := do
  let built ← EIO.ofExcept (buildModel spec)
  let ids := (built.model.raw.intervals.val.map (·.id)).sort
  unless ids.length == 3 && ids.Nodup do
    throw "expected three distinct registered intervals"
  match ← built.model.solve py with
  | .optimal result =>
    let rows ← EIO.ofExcept (assignments built result)
    let some row := rows[0]? | throw "expected one task assignment"
    unless row.start.val == 4 && row.demand == 1 && row.cost == 2 &&
        result.objectiveValue == 2 do
      throw "expected the task to move into coarse bucket 1"
  | _ => throw "expected an optimal schedule"
  let infeasible ← EIO.ofExcept (buildModel { spec with blocked := spec.blocked.push ⟨int 1, int 4⟩ })
  match ← infeasible.model.solve py with
  | .infeasible => pure ()
  | _ => throw "expected infeasible when both coarse buckets are blocked"

def main : IO Unit := do
  let executable := (← IO.getEnv "CPSAT_PYTHON").getD ".venv/bin/python3"
  let py ← Python.DaemonProcess.spawn ⟨executable⟩ #[]
  try
    verify py |>.toIO IO.userError
    IO.println "Packing and solver integration checks passed"
  finally
    py.child.kill
    let _ ← py.child.wait
    pure ()
