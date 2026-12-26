module

public meta import CpsatScheduler.Internal.CpsatSolver.Domain.Defs

import CpsatScheduler.Internal.CpsatSolver.Domain.Defs
public import CpsatScheduler.Internal.Util.Finset
import Mathlib.Tactic.Basify

public section

namespace CpsatSolver.Unit

@[ext]
structure Scale where
  val : ℤ
  pos : 0 < val
deriving DecidableEq

instance : Coe Scale ℕ where
  coe u := u.val.toNat

instance : Coe Scale ℤ where
  coe u := u.val

instance : LE Scale where
  le a b := a.val ≤ b.val

instance : LT Scale where
  lt a b := a.val < b.val

instance : Dvd Scale where
  dvd a b := a.val ∣ b.val

instance : DecidableLE Scale := by infer_instance

instance : DecidableLT Scale := by infer_instance

def Scale.of
  (val : ℤ)
  (pos : 0 < val := by native_decide) :
    Scale :=
  {
    val := val
    pos := pos
  }

def Scale.atomic : Scale :=
  {
    val := 1
    pos := by native_decide
  }

def Scale.exactRatio (u v : Scale) (_hv : v.val ∣ u.val) :
    CpsatSolver.Int64 :=
  ⟨u.val / v.val⟩

instance : Coe Scale CpsatSolver.Int64 where
  coe v := ⟨v.val⟩

private def scaleSetKey (s : Finset Scale) : s → ℤ :=
  fun x => x.val.val

private theorem scaleSetKey_inj (s : Finset Scale) :
    Function.Injective (scaleSetKey s) :=
  by
    intro a1 a2 h
    ext
    exact h

def Scale.sort (s : Finset Scale) : List Scale :=
  Finset.sortByKey s (scaleSetKey s) (scaleSetKey_inj s)

theorem Scale.mem_sort {us : Finset Scale}
  (u : Scale) (h : u ∈ Scale.sort us) :
    u ∈ us :=
  us.mem_sortByKey.mpr h

end CpsatSolver.Unit
