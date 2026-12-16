module

public import CpsatScheduler.Internal.CpsatSolver.Solver
public import CpsatScheduler.Internal.CpsatSolver.LinearExpr
public meta import CpsatScheduler.Internal.CpsatSolver.LinearExpr
public meta import CpsatScheduler.Internal.CpsatSolver.Model

namespace CpsatSolver

def cubeDomainX : NonemptyDomain := NonemptyDomain.of (Domain.ofInts #[1, 4, 7])
def cubeDomainY : NonemptyDomain := NonemptyDomain.of (Domain.ofInts #[2, 4, 5, 7, 9])
def cubeDomainZ : NonemptyDomain := NonemptyDomain.of (Domain.ofInts #[1, 2, 3, 6, 9])

def cubeBuilder : Model.Raw (IntVar × IntVar × IntVar) :=
  let m := Model.Raw.empty
  let m := m.newIntVar cubeDomainX (some "x")
  let x := m.result
  let m := m.newIntVar cubeDomainY (some "y")
  let y := m.result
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

public def solveCube (py : Python.DaemonProcess) : EIO String SolveStatus := do
  let model ← cubeBuilder.finalize?
    |> EIO.ofExcept
  model.solve py


end CpsatSolver
