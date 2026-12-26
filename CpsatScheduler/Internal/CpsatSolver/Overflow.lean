module

public import CpsatScheduler.Internal.CpsatSolver.Model
public import CpsatScheduler.Internal.CpsatSolver.LinearExpr
public import Mathlib.Data.Multiset.Sort
public import Mathlib.Data.Multiset.Bind

public section

namespace CpsatSolver

/- Runtime overflow check.

With the static `Nonoverflow` obligations removed, nothing stops a model from
containing values or expression bounds outside the int64 range OR-Tools
requires. These functions walk a finished model and report every such value so
`Model.solve` can refuse to emit a model that would overflow. -/

def Int64.overflowError (where_ : String) (n : Int64) : Option String :=
  if Int64.Nonoverflow n.val then none
  else some s!"{where_}: value {n.val} is outside the int64 range [{Int64.min}, {Int64.max}]"

def LinearExpr.overflowError (where_ : String) (e : LinearExpr) : Option String :=
  if e.fitsInt64 then none
  else
    some s!"{where_}: expression bound \
[{e.interval.left.val}, {e.interval.right.val}] exceeds the int64 range \
[{Int64.min}, {Int64.max}]"

def Domain.overflowErrors (where_ : String) (d : Domain) : List String :=
  d.intervals.flatMap fun i =>
    (Int64.overflowError s!"{where_} (lower bound)" i.left).toList ++
    (Int64.overflowError s!"{where_} (upper bound)" i.right).toList

def IntVar.overflowErrors (v : IntVar) : List String :=
  Domain.overflowErrors s!"int var {v.label.getD (toString v.id)}" v.domain.domain

def FixedSizeIntervalVar.overflowErrors (v : FixedSizeIntervalVar) : List String :=
  let name := v.label.getD (toString v.id)
  (LinearExpr.overflowError s!"interval {name} start" v.start).toList ++
  (Int64.overflowError s!"interval {name} size" v.size).toList

def BoundedLinearExpr.overflowErrors (where_ : String) (e : BoundedLinearExpr) :
    List String :=
  (LinearExpr.overflowError s!"{where_} (left)" e.left).toList ++
  (LinearExpr.overflowError s!"{where_} (right)" e.right).toList

def Constraint.CumulativeItem.overflowErrors (where_ : String)
    (item : Constraint.CumulativeItem) : List String :=
  (LinearExpr.overflowError s!"{where_} demand" item.demand).toList

def Constraint.Variant.overflowErrors (where_ : String) :
    Constraint.Variant → List String
  | .bounded_linear expr => BoundedLinearExpr.overflowErrors where_ expr
  | .max_equality target exprs _ =>
    (LinearExpr.overflowError s!"{where_} target" target).toList ++
    (exprs.toList.flatMap fun e =>
      (LinearExpr.overflowError s!"{where_} operand" e).toList)
  | .div_eq target numerator divisor _ =>
    (LinearExpr.overflowError s!"{where_} target" target).toList ++
    (LinearExpr.overflowError s!"{where_} numerator" numerator).toList ++
    (Int64.overflowError s!"{where_} divisor" divisor).toList
  | .allowed_assignments _ rows _ _ =>
    rows.toList.flatMap fun row =>
      row.toList.flatMap fun n =>
        (Int64.overflowError s!"{where_} assignment entry" n).toList
  | .cumulative items capacity =>
    (LinearExpr.overflowError s!"{where_} capacity" capacity).toList ++
    (items.toList.flatMap (Constraint.CumulativeItem.overflowErrors where_))
  | .bool_and _ _ => []
  | .bool_or _ _ => []
  | .implication _ _ => []

def Constraint.overflowErrors (c : Constraint) : List String :=
  let name := c.label.getD "<unlabeled>"
  c.variant.overflowErrors s!"constraint {name}"

def Objective.overflowErrors : Objective → List String
  | .none => []
  | .minimize expr => (LinearExpr.overflowError "objective (minimize)" expr).toList
  | .maximize expr => (LinearExpr.overflowError "objective (maximize)" expr).toList

def Model.overflowErrors (m : Model) : List String :=
  let errs : Multiset String :=
    (Multiset.bind m.raw.ints.val (fun v => (IntVar.overflowErrors v : Multiset String))) +
    (Multiset.bind m.raw.intervals.val
      (fun v => (FixedSizeIntervalVar.overflowErrors v : Multiset String))) +
    (Multiset.bind m.raw.constraints.val
      (fun c => (Constraint.overflowErrors c : Multiset String))) +
    (m.raw.objective.overflowErrors : Multiset String)
  errs.sort (· ≤ ·)

end CpsatSolver
