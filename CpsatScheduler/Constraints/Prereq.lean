module

public import CpsatScheduler.Internal.CpsatSolver.LinearExpr

public section

namespace CpsatScheduler.Constraints

open CpsatSolver

def prerequisite (succ pred : IntVar) :
    BoundedLinearExpr :=
  let succE := LinearExpr.var succ
  let predE := LinearExpr.var pred
  let one : LinearExpr := LinearExpr.const (Int64.of 1)
  let predEnd := LinearExpr.add predE one
  {
    rel := .gte
    left := succE
    right := predEnd
  }

end CpsatScheduler.Constraints

