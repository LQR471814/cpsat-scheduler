import CpsatScheduler
import CpsatScheduler.Schedule
import CpsatScheduler.Stats.PERT
import Lean.Data.Json

open CpsatScheduler CpsatScheduler.Build CpsatSolver Std.Time Lean

private def scale2 := CpsatSolver.Unit.Scale.of 2
private def scale4 := CpsatSolver.Unit.Scale.of 4
private def scale8 := CpsatSolver.Unit.Scale.of 8
private def scale16 := CpsatSolver.Unit.Scale.of 16

private def params : TaskParams := {
  horizon := Horizon.of (Interval.of 0 32)
  units := CpsatSolver.Unit.Set.of {CpsatSolver.Unit.Scale.atomic, scale2, scale4, scale8, scale16}
}

private def config : Schedule.Config := {
  reference := Timestamp.ofSecondsSinceUnixEpoch 1767225600
  atomicDur := Duration.ofSeconds 900
  atomic_dur_pos := by native_decide
}

private def taskSpec (py : Python.DaemonProcess) (id : Nat) (label : String)
    (scale : params.units.elem) (startDomain : NonemptyDomain)
    (h : params.horizon.contains_interval startDomain.hull)
    (optimistic expected pessimistic : Float) : EIO String (TaskSpec params) := do
  let result ← Stats.PERT.costDemandPairs py optimistic expected pessimistic 1000
    (Stats.PERT.Distribute.cubic 3) |>.toEIO (·.toString)
  let pairs ← EIO.ofExcept result
  let points ← pairs.mapM fun pair => do
    let some demand := CpsatSolver.Int64.ofFloat? pair.demand
      | throw s!"demand overflows for {label}"
    let some cost := CpsatSolver.Int64.ofFloat? pair.cost
      | throw s!"cost overflows for {label}"
    pure { timeDemanded := demand, encodedCost := cost }
  pure {
    id, label := some label, scale, startDomain, startInHorizon := h
    costDomain := NonemptyDomain.interval (Interval.of 0 1000)
    costDemand := points
  }

private def dateString (scale : CpsatSolver.Unit.Scale) (value : Int) :
    Except String String :=
  if h : 0 ≤ value ∧ value ≤ CpsatSolver.Int64.max then
    let ts := config.toStandardTime ⟨value, scale, h.1, h.2⟩
    .ok (toString (DateTime.ofTimestampWithZone ts TimeZone.UTC))
  else
    .error s!"invalid schedule bucket {value}"

private def specJson (spec : Spec params) : Except String Lean.Json := do
  let atomic := CpsatSolver.Unit.Scale.atomic
  let begin_ := params.horizon.start
  let end_ := params.horizon.end
  pure <| Lean.Json.mkObj [
    ("atomicSec", toJson (900 : Nat)),
    ("horizon", Lean.Json.mkObj [
      ("beginBucket", toJson begin_.val), ("endBucket", toJson end_.val),
      ("begin", toJson (← dateString atomic begin_.val)),
      ("end", toJson (← dateString atomic end_.val))]),
    ("tasks", Lean.Json.mkObj (spec.tasks.toList.map fun task =>
      (toString task.id, Lean.Json.mkObj [
        ("label", toJson (task.label.getD s!"task_{task.id}")),
        ("unit", toJson task.scale.val.val)])))]

private def solutionJson (status : String) (rows : Array TaskAssignment) :
    Except String Lean.Json := do
  let tasks ← rows.toList.mapM fun row => do
    let datetime ← dateString row.scale row.start.val
    pure (toString row.id, Lean.Json.mkObj [
      ("datetime", toJson datetime), ("cost", toJson row.cost),
      ("demandAtomic", toJson row.demand)])
  pure <| Lean.Json.mkObj [("status", toJson status), ("tasks", Lean.Json.mkObj tasks)]

private def solveDemo (py : Python.DaemonProcess) : EIO String Unit := do
  let a ← taskSpec py 0 "task_a" ⟨scale4, by native_decide⟩
    (NonemptyDomain.interval (Interval.of 0 7)) ⟨by native_decide, by native_decide⟩ 1 2 4
  let b ← taskSpec py 1 "task_b" ⟨scale8, by native_decide⟩
    (NonemptyDomain.interval (Interval.of 0 3)) ⟨by native_decide, by native_decide⟩ 2 4 8
  let c ← taskSpec py 2 "task_c" ⟨scale16, by native_decide⟩
    (NonemptyDomain.singleton (int 0)) ⟨by native_decide, by native_decide⟩ 2 5 9
  let spec : Spec params := {
    tasks := #[a, b, c]
    prerequisites := #[⟨c.id, a.id⟩]
    containments := #[⟨a.id, b.id⟩]
    blocked := #[⟨int 1, int 1⟩]
    blockedUnit := a.scale
  }
  let model ← EIO.ofExcept (buildModel spec)
  let specData ← EIO.ofExcept (specJson spec)
  IO.FS.writeFile "schedule.spec.json" specData.pretty |>.toEIO (·.toString)
  let writeSolution (status : String) (result : SolveResult) : EIO String Unit := do
    let rows ← EIO.ofExcept (assignments model result)
    let data ← EIO.ofExcept (solutionJson status rows)
    IO.FS.writeFile "schedule.solution.json" data.pretty |>.toEIO (·.toString)
    IO.println s!"wrote schedule.solution.json (status: {status})" |>.toEIO (·.toString)
  match ← model.model.solve py with
  | .optimal result => writeSolution "optimal" result
  | .feasible result => writeSolution "feasible" result
  | .infeasible => throw "schedule is infeasible"
  | .modelInvalid => throw "CP-SAT rejected the schedule model"
  | .unknown => throw "CP-SAT returned unknown status"

def main : IO Unit := do
  let executable := (← IO.getEnv "CPSAT_PYTHON").getD ".venv/bin/python3"
  let py ← Python.DaemonProcess.spawn ⟨executable⟩ #[]
  try
    Stats.PERT.init py
    solveDemo py |>.toIO IO.userError
  finally
    py.child.kill
    let _ ← py.child.wait
    pure ()
