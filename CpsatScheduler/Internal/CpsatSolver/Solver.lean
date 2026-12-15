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
  bools : Std.TreeMap CpsatID Bool
  ints : Std.TreeMap CpsatID ℤ

public inductive SolveStatus where
  | unknown
  | infeasible
  | modelInvalid
  | feasible (result : SolveResult)
  | optimal (result : SolveResult)

public def solve (py : Python.DaemonProcess) (m : Model) :
    IO (Except String SolveStatus) := do
  let script := CpsatSolver.Python.modelScript m
  let result ← py.execWithJson script
  pure (do
    let data ← result
    let dict ← data.getObj?
      |> Except.mapError fun err => s!"expected JSON object: {err}"
    let status ← dict.get? Python.Literals.status
      |> mustSome s!"key '{Python.Literals.status}' is missing"
    let status ← status.getStr?
    match status with
    | "CpSolverStatus.OPTIMAL" | "CpSolverStatus.FEASIBLE" =>
      let bools ← dict.get? Python.Literals.bools
        |> mustSome s!"key '{Python.Literals.bools}' is missing"
      let bools ← bools.getObj?
      let boolEntries ←
        bools.toList.mapM (fun pair => do
          let id ← String.toNat? pair.fst
          let res ← optionFromExcept pair.snd.getBool?
          pure (Prod.mk id res))
        |> mustSome "invalid ID key or non-bool value"
      let bools : Std.TreeMap String Lean.Json :=
        Std.TreeMap.ofList boolEntries
      let ints ← dict.get? Python.Literals.ints
        |> mustSome s!"key '{Python.Literals.ints}' is missing"
      let ints ← ints.getObj?
      let ints : Std.TreeMap String Lean.Json :=
        Std.TreeMap.ofList ints.toList
      let objectiveValue ← dict.get? Python.Literals.solverObjective
        |> mustSome s!"key '{Python.Literals.solverObjective}' is missing"
      let objectiveValue ← objectiveValue.getNum?
      let objectiveValue := objectiveValue.toFloat
      let result : SolveResult := {
        objectiveValue := objectiveValue
        bools := Std.TreeMap.map (fun a b => sorry) bools
        ints := Std.TreeMap.map (fun a b => sorry) ints
      }
      if status == "CpSolverStatus.OPTIMAL" then
        .ok (.optimal result)
      else
        .ok (.feasible result)
    | "CpSolverStatus.MODEL_INVALID" => .ok SolveStatus.modelInvalid
    | "CpSolverStatus.INFEASIBLE" => .ok SolveStatus.infeasible
    | "CpSolverStatus.UNKNOWN" => .ok SolveStatus.unknown
    | status => .error s!"unknown status: {status}"
  )

end CpsatSolver
