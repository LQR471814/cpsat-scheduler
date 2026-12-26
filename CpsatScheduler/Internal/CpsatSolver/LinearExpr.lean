module

public import CpsatScheduler.Internal.CpsatSolver.Defs

public section

namespace CpsatSolver.LinearExpr

@[expose] def var (value : IntVar) : LinearExpr :=
  {
    raw := .fromVar value
    interval := value.domainHull
    interval_eq := rfl
  }

@[expose] def const (value : Int64) : LinearExpr :=
  {
    raw := .fromConst value
    interval := Interval.ofValue value
    interval_eq := rfl
  }

def neg (a : LinearExpr) :
    LinearExpr :=
  {
    raw := .fromNeg a.raw
    interval := a.interval.neg
    interval_eq := by rw [a.interval_eq]; rfl
  }

def mul (a : LinearExpr) (v : Int64) :
    LinearExpr :=
  {
    raw := .fromMulConst a.raw v
    interval := a.interval.mul (Interval.ofValue v)
    interval_eq := by rw [a.interval_eq]; rfl
  }

@[expose] def add (l r : LinearExpr) :
    LinearExpr :=
  {
    raw := .fromAdd l.raw r.raw
    interval := l.interval.add r.interval
    interval_eq := by rw [l.interval_eq, r.interval_eq]; rfl
  }

def sub (l r : LinearExpr) :
    LinearExpr :=
  {
    raw := .fromSub l.raw r.raw
    interval := l.interval.sub r.interval
    interval_eq := by rw [l.interval_eq, r.interval_eq]; rfl
  }

instance : Coe IntVar LinearExpr where
  coe v := .var v

instance : Coe Int64 LinearExpr where
  coe v := .const v

end CpsatSolver.LinearExpr

namespace CpsatSolver

/-- Does the expression's conservative bound stay inside the int64 range
    OR-Tools requires? -/
@[expose]
def LinearExpr.fitsInt64 (e : LinearExpr) : Bool :=
  decide (Int64.Nonoverflow e.interval.left) ∧
  decide (Int64.Nonoverflow e.interval.right)

end CpsatSolver
