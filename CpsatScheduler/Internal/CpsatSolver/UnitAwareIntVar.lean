module

public import CpsatScheduler.Internal.CpsatSolver.LinearExpr

public section

namespace CpsatSolver.UnitAwareIntVar

def add (a b : UnitAwareIntVar U)
  (_same_scale : a.scale = b.scale) :=
  LinearExpr.add
    (LinearExpr.var a.intVar)
    (LinearExpr.var b.intVar)

def sub (a b : UnitAwareIntVar U)
  (_same_scale : a.scale = b.scale) :=
  LinearExpr.sub
    (LinearExpr.var a.intVar)
    (LinearExpr.var b.intVar)

def neg (a : UnitAwareIntVar U) :=
  LinearExpr.neg (LinearExpr.var a.intVar)

def mul (a : UnitAwareIntVar U) (v : Int64) :=
  LinearExpr.mul (LinearExpr.var a.intVar) v

def convertExact (a : UnitAwareIntVar U)
  (newScale : Unit.Scale)
  (h : newScale ∣ a.scale.val) :=
  let ratio := Unit.Scale.exactRatio a.scale.val newScale h;
  LinearExpr.mul (LinearExpr.var a.intVar) ratio

def convertTrunc (a : UnitAwareIntVar U)
  (newScale : Unit.Scale)
  (h : a.scale.val ∣ newScale) :=
  let ratio := Unit.Scale.exactRatio newScale a.scale.val h;
  LinearExpr.mul (LinearExpr.var a.intVar) ratio

end CpsatSolver.UnitAwareIntVar
