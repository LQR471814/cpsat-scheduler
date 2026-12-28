module

public import CpsatScheduler.Internal.CpsatSolver.Domain.Interval
public import CpsatScheduler.Internal.CpsatSolver.Unit.Set
public import CpsatScheduler.Internal.CpsatSolver.Domain.NonemptyDomain

public section

namespace CpsatSolver

structure IntVar where
  id : ℕ
  label : Option String := none
  domain : NonemptyDomain
deriving DecidableEq

structure BoolVar where
  id : ℕ
  label : Option String := none
deriving DecidableEq

inductive BoolLit where
  | var (v : BoolVar)
  | neg (v : BoolVar)
deriving DecidableEq

structure UnitAwareIntVar (us : Unit.Set) where
  intVar : IntVar
  scale : us.elem
deriving DecidableEq

@[expose] def IntVar.domainHull (i : IntVar) : Interval :=
  i.domain.hull

inductive LinearExpr.Raw where
  | fromVar (value : IntVar)
  | fromConst (value : Int64)
  | fromNeg (a : LinearExpr.Raw)
  | fromMulConst (a : LinearExpr.Raw) (v : Int64)
  | fromAdd (a b : LinearExpr.Raw)
  | fromSub (a b : LinearExpr.Raw)
deriving DecidableEq

/-- Conservative bounding interval of a raw expression. Total now that the
    `Nonoverflow` obligations are gone; the endpoints may exceed int64 range,
    which is what the runtime overflow check inspects. -/
@[expose]
def LinearExpr.Raw.interval : LinearExpr.Raw → Interval
  | .fromVar v => v.domainHull
  | .fromConst v => Interval.ofValue v
  | .fromNeg a => (interval a).neg
  | .fromMulConst a v => (interval a).mul (Interval.ofValue v)
  | .fromAdd a b => (interval a).add (interval b)
  | .fromSub a b => (interval a).sub (interval b)

structure LinearExpr where
  raw : LinearExpr.Raw
  interval : Interval
  interval_eq : interval = raw.interval
deriving DecidableEq

/-- Half-open interval `[start, start + size)`. -/
structure FixedSizeIntervalVar where
  id : ℕ
  start : LinearExpr
  size : Int64
  size_nonneg : (0 : ℤ) ≤ size
  label : Option String := none
deriving DecidableEq

inductive BoundedLinearExpr.Rel where
  | eq | neq | gt | gte | lt | lte
deriving DecidableEq

structure BoundedLinearExpr where
  rel : BoundedLinearExpr.Rel
  left : LinearExpr
  right : LinearExpr
deriving DecidableEq

structure Constraint.CumulativeItem where
  interval : FixedSizeIntervalVar
  demand : LinearExpr
deriving DecidableEq

inductive Constraint.Enforcement where
  | always
  | onlyWhenAll (literals : List BoolLit) (h : literals ≠ [])
deriving DecidableEq

inductive Constraint.Variant where
  | bounded_linear (expr : BoundedLinearExpr)
  | max_equality
    (target : LinearExpr)
    (exprs : List LinearExpr)
    (nonempty : exprs.length > 0 := by native_decide)
  | div_eq
    (target : LinearExpr)
    (numerator : LinearExpr)
    (divisor : Int64)
    (divisor_pos : (0 : ℤ) < divisor := by native_decide)
  | allowed_assignments {n : Nat}
    (vars : Vector IntVar n)
    (rows : List (Vector Int64 n))
    (nonempty : rows.length > 0 := by native_decide)
    (within_domain :
      ∀ row ∈ rows,
      ∀ i : Fin vars.size,
        (row[i].val : ℤ) ∈ vars[i].domain.domain
      := by native_decide)
  | cumulative
    (items : List Constraint.CumulativeItem)
    (capacity : LinearExpr)
  | bool_and (terms : List BoolLit)
    (nonempty : terms.length > 0)
  | bool_or (terms : List BoolLit)
    (nonempty : terms.length > 0)
  | implication (src : BoolLit) (dst : BoolLit)
deriving DecidableEq

structure Constraint where
  label : Option String := none
  enforcement : Constraint.Enforcement
  variant : Constraint.Variant
deriving DecidableEq

inductive Objective where
  | none
  | minimize (expr : LinearExpr)
  | maximize (expr : LinearExpr)
deriving DecidableEq

end CpsatSolver
