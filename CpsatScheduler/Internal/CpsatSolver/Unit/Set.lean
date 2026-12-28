module

public import CpsatScheduler.Internal.CpsatSolver.Unit.Scale
public import Mathlib.Data.Finset.Defs

@[expose] public section

namespace CpsatSolver.Unit

def Set.Divisibility (set : Finset Scale) : Prop :=
  ∀ a ∈ set, ∀ b ∈ set, b ≤ a → b.val ∣ a.val

instance (fs : Finset Scale) : Decidable (Set.Divisibility fs) := by
  unfold Set.Divisibility
  infer_instance

structure Set where
  set : Finset Scale
  has_atomic : Scale.atomic ∈ set
  divisibility : Set.Divisibility set
deriving DecidableEq

def Set.of
  (fs : Finset Scale)
  (has_atomic : Scale.atomic ∈ fs := by native_decide)
  (divisibility : Set.Divisibility fs := by native_decide) : Set :=
  ⟨fs, has_atomic, divisibility⟩

def Set.atomic (s : Set) : s.set := ⟨Scale.atomic, s.has_atomic⟩

abbrev Set.elem (s : Set) : Type := { x : Scale // x ∈ s.set }

theorem Set.pos {S : Set} (e : S.elem) : e.val > (0 : ℤ) :=
  e.val.pos

end CpsatSolver.Unit
