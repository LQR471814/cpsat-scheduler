import CpsatScheduler.Internal.CpsatSolver.Solver
import CpsatScheduler.Internal.CpsatSolver.LinearExpr
import CpsatScheduler.Internal.CpsatSolver.LinearExpr
import CpsatScheduler.Internal.CpsatSolver.Model

import Std.Data.TreeMap.Basic

open CpsatSolver

def cubeDomainX : NonemptyDomain := NonemptyDomain.of (Domain.ofInts #[1, 4, 7])
def cubeDomainY : NonemptyDomain := NonemptyDomain.of (Domain.ofInts #[2, 4, 5, 7, 9])
def cubeDomainZ : NonemptyDomain := NonemptyDomain.of (Domain.ofInts #[1, 2, 3, 6, 9])

def cubeBuilder : Model.Raw (IntVar × IntVar × IntVar) :=
  let m := Model.Raw.empty
  -- ID 1
  let m := m.newIntVar cubeDomainX (some "x")
  let x := m.result
  -- ID 2
  let m := m.newIntVar cubeDomainY (some "y")
  let y := m.result
  -- ID 3
  let m := m.newIntVar cubeDomainZ (some "z")
  let z := m.result
  let sum := LinearExpr.add (LinearExpr.add (.var x) (.var y)) (.var z)
  let diff := LinearExpr.sub
    (LinearExpr.add (LinearExpr.mul (.var x) (int 3)) (.var y)) (.var z)
  let bounded : BoundedLinearExpr :=
    { rel := .gt, left := diff, right := .const (int 2) }
  let constraint : Constraint := {
    enforcement := .always
    variant := .bounded_linear bounded
  }
  let m := m.addConstraint constraint
  let m := m.setObjective (.maximize sum)
  m.withResult (x, y, z)

def solveCube (py : Python.DaemonProcess) : EIO String SolveStatus := do
  let model ← cubeBuilder.finalize? |> EIO.ofExcept
  model.solve py

def main : IO Unit := do
  let py ← Python.DaemonProcess.spawn {
    path := ".venv/bin/python3"
  } #[]
  try
    let solution ← solveCube py
      |> EIO.toIO (fun err => IO.Error.mkOtherError 1 err)
    match solution with
    | .unknown => IO.println s!"unknown!"
    | .infeasible => IO.println s!"infeasible!"
    | .modelInvalid => IO.println s!"model invalid!"
    | .feasible solution | .optimal solution =>
      IO.println "solution";
      IO.println s!"objective value: {solution.objectiveValue}"
      IO.println s!"x: {solution.ints.get? 1}"
      IO.println s!"y: {solution.ints.get? 2}"
      IO.println s!"z: {solution.ints.get? 3}"
  finally
    py.child.kill
    let _ ← py.child.wait

