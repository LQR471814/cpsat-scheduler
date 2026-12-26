module

public import CpsatScheduler.Internal.CpsatSolver.Model
public import CpsatScheduler.Internal.CpsatSolver.Overflow
public import CpsatScheduler.Internal.CpsatSolver.Python
public import CpsatScheduler.Internal.Python

import Lean.Data.Json.FromToJson
import Lean.Elab.Deriving

namespace CpsatSolver

public structure SolveResult where
  objectiveValue : Float
  bools : Std.TreeMap ℕ Bool
  ints : Std.TreeMap ℕ ℤ

public inductive Solution where
  | unknown
  | infeasible
  | modelInvalid
  | feasible (result : SolveResult)
  | optimal (result : SolveResult)

private structure RawSolveStatus where
  status : String
deriving Lean.FromJson

private structure RawSolveAssignment where
  ints : Std.TreeMap String ℤ
  bools : Std.TreeMap String Bool
  solver_objective : Lean.JsonNumber
deriving Lean.FromJson

private def parseAssignmentKey (field key pref : String) (render : Nat → String) :
    Except String Nat := do
  if !key.startsWith pref then
    throw s!"invalid {field} key '{key}': expected prefix '{pref}'"
  let suffix := key.drop pref.length
  let id ← match suffix.toNat? with
    | some id => .ok id
    | none => .error s!"invalid {field} key '{key}': expected a numeric ID"
  if render id != key then
    throw s!"invalid {field} key '{key}': numeric ID does not round-trip"
  pure id

private def decodeAssignments (raw : RawSolveAssignment) : Except String SolveResult := do
  let ints ← raw.ints.toList.mapM fun (key, value) => do
    let id ← parseAssignmentKey "integer assignment" key "e_int_"
      (fun id => (Python.intVarName id).val)
    pure (id, value)
  let bools ← raw.bools.toList.mapM fun (key, value) => do
    let id ← parseAssignmentKey "boolean assignment" key "e_bool_"
      (fun id => (Python.boolVarName id).val)
    pure (id, value)
  pure {
    objectiveValue := raw.solver_objective.toFloat
    ints := Std.TreeMap.ofList ints
    bools := Std.TreeMap.ofList bools
  }

private def decodeSuccess (data : Lean.Json) : Except String SolveResult := do
  let obj ← data.getObj?
    |> Except.mapError (fun err => s!"expected JSON object: {err}")
  for field in [Python.Literals.ints, Python.Literals.bools,
      Python.Literals.solverObjective] do
    if (obj.get? field).isNone then
      throw s!"key '{field}' is missing"
  let assignment ← (Lean.FromJson.fromJson? data : Except String RawSolveAssignment)
  decodeAssignments assignment

public def decodeSolveResponse (data : Lean.Json) : Except String Solution := do
  let obj ← (Lean.FromJson.fromJson? data : Except String RawSolveStatus)
  match obj.status with
  | "CpSolverStatus.OPTIMAL" => .ok (.optimal (← decodeSuccess data))
  | "CpSolverStatus.FEASIBLE" => .ok (.feasible (← decodeSuccess data))
  | "CpSolverStatus.MODEL_INVALID" => .ok .modelInvalid
  | "CpSolverStatus.INFEASIBLE" => .ok .infeasible
  | "CpSolverStatus.UNKNOWN" => .ok .unknown
  | status => .error s!"unknown status: {status}"

public def Model.solve (model : Model) (py : Python.DaemonProcess) :
    EIO String Solution := do
  match model.overflowErrors with
  | [] => pure ()
  | errors =>
    throw s!"model has values outside the int64 range OR-Tools requires:\n{String.intercalate "\n" errors}"
  let script := CpsatSolver.Python.modelScript model
  let data ← py.execWithJson script
  decodeSolveResponse data |> EIO.ofExcept

end CpsatSolver
