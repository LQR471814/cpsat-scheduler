module

public import CpsatScheduler.Internal.CpsatSolver.LinearExpr

namespace CpsatScheduler.Constraints

open CpsatSolver

public def containedIn (child parent : IntVar) (ratio : CpsatSolver.Int64) :
    BoundedLinearExpr × BoundedLinearExpr :=
  let childE := LinearExpr.var child
  let parentE := LinearExpr.var parent
  let one : LinearExpr := LinearExpr.const (CpsatSolver.Int64.of 1)
  {
    fst := {
      rel := .gte
      left := childE
      right := LinearExpr.mul parentE ratio
    },
    snd := {
      rel := .lte
      left := LinearExpr.add childE one
      right := LinearExpr.mul (LinearExpr.add parentE one) ratio
    }
  }

end CpsatScheduler.Constraints
