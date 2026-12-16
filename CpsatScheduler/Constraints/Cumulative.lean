module

public import CpsatScheduler.Internal.CpsatSolver.Model
public import CpsatScheduler.Internal.CpsatSolver.LinearExpr

public section

namespace CpsatScheduler.Constraints.Cumulative

open CpsatSolver

structure Alloc where
  bucket : CpsatSolver.Int64
  value : CpsatSolver.Int64

def addItem (model : Model.Raw α) (start demand : LinearExpr)
    (label : Option String := none) : Model.Raw Constraint.CumulativeItem :=
  let next := model.newFixedSizeIntervalVar start (int 1) (label := label)
  next.withResult { interval := next.result, demand }

def addAlloc (model : Model.Raw α) (alloc : Alloc) :
    Model.Raw Constraint.CumulativeItem :=
  addItem model (.const alloc.bucket) (.const alloc.value)

end CpsatScheduler.Constraints.Cumulative
