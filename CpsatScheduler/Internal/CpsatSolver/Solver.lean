module

public import CpsatScheduler.Internal.CpsatSolver.Model
public import CpsatScheduler.Internal.CpsatSolver.Python
public import CpsatScheduler.Internal.Python

namespace CpsatSolver

def optionFromExcept (o : Except String α) : Option α :=
  match o with
  | .ok data => .some data
  | .error _ => .none

def mustSome (ifNone : String) (o : Option α) : Except String α :=
  match o with
  | .some a => .ok a
  | .none => .error ifNone

public structure SolveResult where
  objectiveValue : Float
  bools : Std.TreeMap ℕ Bool
  ints : Std.TreeMap ℕ ℤ

public inductive SolveStatus where
  | unknown
  | infeasible
  | modelInvalid
  | feasible (result : SolveResult)
  | optimal (result : SolveResult)

public def solve (py : Python.DaemonProcess) (m : Model.Raw α) :
    EIO String SolveStatus := do
  let model ← m.finalize? |> EIO.ofExcept
  let script := CpsatSolver.Python.modelScript model
  let data ← py.execWithJson script
  let dict ← data.getObj?
    |> Except.mapError (fun err => s!"expected JSON object: {err}")
    |> EIO.ofExcept
  let status ← dict.get? Python.Literals.status
    |> mustSome s!"key '{Python.Literals.status}' is missing"
    |> EIO.ofExcept
  let status ← status.getStr? |> EIO.ofExcept
  match status with
  | "CpSolverStatus.OPTIMAL" | "CpSolverStatus.FEASIBLE" =>
    -- parse bools
    let bools ← dict.get? Python.Literals.bools
      |> mustSome s!"key '{Python.Literals.bools}' is missing"
      |> EIO.ofExcept
    let bools ← bools.getObj? |> EIO.ofExcept
    let boolEntries ←
      bools.toList.mapM (fun pair => do
        let id ← String.toNat? pair.fst
        let res ← optionFromExcept pair.snd.getBool?
        pure (Prod.mk id res))
      |> mustSome "invalid ID key or non-bool value"
      |> EIO.ofExcept
    let bools : Std.TreeMap ℕ Bool := Std.TreeMap.ofList boolEntries
    -- parse ints
    let ints ← dict.get? Python.Literals.ints
      |> mustSome s!"key '{Python.Literals.ints}' is missing"
      |> EIO.ofExcept
    let ints ← ints.getObj? |> EIO.ofExcept
    let intEntries ←
      ints.toList.mapM (fun pair => do
        let id ← String.toNat? pair.fst
        let res ← optionFromExcept pair.snd.getInt?
        pure (Prod.mk id res))
      |> mustSome "invalid ID key or non-int value"
      |> EIO.ofExcept
    let ints : Std.TreeMap ℕ ℤ := Std.TreeMap.ofList intEntries
    -- parse objective
    let objectiveValue ← dict.get? Python.Literals.solverObjective
      |> mustSome s!"key '{Python.Literals.solverObjective}' is missing"
      |> EIO.ofExcept
    let objectiveValue ← objectiveValue.getNum? |> EIO.ofExcept
    let objectiveValue := objectiveValue.toFloat
    let result : SolveResult := {
      objectiveValue := objectiveValue
      bools := bools
      ints := ints
    }
    if status == "CpSolverStatus.OPTIMAL" then
      .ok (.optimal result)
    else
      .ok (.feasible result)
  | "CpSolverStatus.MODEL_INVALID" => .ok SolveStatus.modelInvalid
  | "CpSolverStatus.INFEASIBLE" => .ok SolveStatus.infeasible
  | "CpSolverStatus.UNKNOWN" => .ok SolveStatus.unknown
  | status => .error s!"unknown status: {status}"

end CpsatSolver
