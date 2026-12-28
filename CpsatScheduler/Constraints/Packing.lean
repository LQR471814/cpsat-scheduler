module

public import CpsatScheduler.Defs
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
  let next := model.newFixedSizeIntervalVar start (int 1)
    (by native_decide) (label := label)
  next.withResult { interval := next.result, demand }

def addAlloc (model : Model.Raw α) (alloc : Alloc) :
    Model.Raw Constraint.CumulativeItem :=
  addItem model (.const alloc.bucket) (.const alloc.value)

private def packLayer {P : TimeConfig} (model : Model.Raw α)
    (layer : P.units.elem) (tasks : List (Task P))
    (allocs : List Alloc) : Except String (Model.Raw α) := do
  let mut model := model
  let mut items := []
  for task in tasks do
    if h : task.unit.val ≤ layer.val then
      let start := LinearExpr.var task.start.intVar
      let (next, layerStart) ←
        if task.unit = layer then
          pure (model, start)
        else do
          let divides := P.units.divisibility layer.val layer.property
            task.unit.val task.unit.property h
          let ratio := Unit.Scale.exactRatio layer.val task.unit.val divides
          if positive : (0 : ℤ) < ratio.val then
            let domain := NonemptyDomain.interval (start.interval.divPosConst ratio.val positive)
            let quotient := model.newIntVar domain
            let target := LinearExpr.var quotient.result
            let next := quotient.addConstraint {
              enforcement := .always
              variant := .div_eq target start ratio positive
            }
            pure (next.withResult model.result, target)
          else
            throw s!"invalid packing ratio for task {task.id}"
      let item := addItem next layerStart (.var task.demand)
      items := items ++ [item.result]
      model := item.withResult model.result
  for alloc in allocs do
    if (alloc.bucket : ℤ) < 0 || (alloc.value : ℤ) < 0 || (alloc.value : ℤ) > layer.val.val then
      throw s!"invalid blocked allocation in bucket {alloc.bucket.val} at scale {layer.val.val}"
    let item := addAlloc model alloc
    items := items ++ [item.result]
    model := item.withResult model.result
  if items.isEmpty then
    return model
  return model.addConstraint {
    enforcement := .always
    variant := .cumulative items (.const (layer.val : CpsatSolver.Int64))
  }

def pack {P : TimeConfig} (model : Model.Raw α) (tasks : List (Task P))
  (allocs : List Alloc) (allocUnit : P.units.elem) :
    Except String (Model.Raw α) := do
  let mut model := model
  for u in (Unit.Scale.sort P.units.set).attach do
    let layer : P.units.elem := ⟨u.val, Unit.Scale.mem_sort u.val u.property⟩
    model ← packLayer model layer tasks (if layer = allocUnit then allocs else [])
  return model

end CpsatScheduler.Constraints.Cumulative
