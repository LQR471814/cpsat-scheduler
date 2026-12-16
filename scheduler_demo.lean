import CpsatScheduler

open CpsatScheduler CpsatSolver
open CpsatScheduler.Constraints

private def aTable : Constraints.CostDemand.Table :=
  Constraints.CostDemand.Table.ofPERT 3 (int 1) (int 2) (int 4) (int 100)

private def bTable : Constraints.CostDemand.Table :=
  Constraints.CostDemand.Table.ofPERT 3 (int 2) (int 4) (int 8) (int 160)

private def cTable : Constraints.CostDemand.Table :=
  Constraints.CostDemand.Table.ofPERT 3 (int 2) (int 5) (int 9) (int 220)

private def addTask (model : CpsatSolver.Model.Raw α)
    (label : String) (starts : NonemptyDomain)
    (table : Constraints.CostDemand.Table) :
    CpsatSolver.Model.Raw (IntVar × IntVar × IntVar) :=
  let model := model.newIntVar starts (some s!"{label}_start")
  let start := model.result
  let model := model.newIntVar table.demand
    (some s!"{label}_demand")
  let demand := model.result
  let model := model.newIntVar table.cost
  let cost := model.result
  let model := model.addConstraint
    (table.constrain demand cost .always rfl rfl)
  model.withResult (start, demand, cost)

private def addTaskInterval (model : CpsatSolver.Model.Raw α)
    (label : String) (start demand : IntVar) :
    CpsatSolver.Model.Raw Constraint.CumulativeItem :=
  Cumulative.addItem model (.var start) (.var demand) (some label)

private def demoModel : Except String CpsatSolver.Model := do
  let model := CpsatSolver.Model.Raw.empty
  let next := addTask model "task_a" (NonemptyDomain.interval (Interval.of 0 7)) aTable
  let (aStart, aDemand, _) := next.result
  let next := addTask next "task_b" (NonemptyDomain.interval (Interval.of 0 3)) bTable
  let (bStart, bDemand, _) := next.result
  let next := addTask next "task_c" (NonemptyDomain.singleton (Int64.of 0)) cTable
  let (cStart, cDemand, _) := next.result
  let next := addTaskInterval next "task_a_interval" aStart aDemand
  let aInterval := next.result
  let next := addTaskInterval next "task_b_interval" bStart bDemand
  let bInterval := next.result
  let next := addTaskInterval next "task_c_interval" cStart cDemand
  let cInterval := next.result
  let items := #[aInterval, bInterval, cInterval]
  let next := next.addConstraint {
    enforcement := .always
    variant := .cumulative items (.const (Int64.of 16))
  }
  next.finalize? |>.mapError (s!"model finalize: {·}")

private def report (status : SolveStatus) : IO Unit :=
  match status with
  | .optimal result => do
    IO.println s!"optimal (objective: {result.objectiveValue})"
    IO.println s!"{result.ints.get? 1}"
    IO.println s!"{result.ints.get? 2}"
  | .feasible result =>
    IO.println s!"feasible (objective: {result.objectiveValue})"
  | .infeasible => IO.println "infeasible"
  | .modelInvalid => IO.println "model invalid"
  | .unknown => IO.println "unknown"

def main : IO Unit := do
  let model ← EIO.ofExcept demoModel |>.toIO IO.userError
  let executable := (← IO.getEnv "CPSAT_PYTHON").getD ".venv/bin/python3"
  let py ← Python.DaemonProcess.spawn ⟨executable⟩ #[]
  try
    let status ← CpsatSolver.Model.solve model py |>.toIO IO.userError
    report status
  finally
    py.child.kill
    let _ ← py.child.wait
