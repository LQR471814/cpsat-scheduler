module

public import Mathlib.Data.Nat.Notation

import Aesop.BuiltinRules
import Mathlib.Tactic.Attr.Core
import Mathlib.Tactic.ToAdditive
import Mathlib.Tactic.ToDual

public section

namespace Stats.PERT

@[expose]
def Estimate.Valid (o e p : ℕ) : Prop :=
  o ≤ e ∧ e ≤ p

instance : Decidable (Estimate.Valid o e p) :=
  (inferInstance : Decidable (o ≤ e ∧ e ≤ p))

structure Estimate where
  optimistic : ℕ
  expected : ℕ
  pessimistic : ℕ
  valid : Estimate.Valid optimistic expected pessimistic

def Estimate.of (o e p : ℕ)
  (h : Estimate.Valid o e p := by native_decide) : Estimate :=
  ⟨o, e, p, h.1, h.2⟩

def Estimate.of? (o e p : ℕ) : Option Estimate :=
  if h : Estimate.Valid o e p then
    some ⟨o, e, p, h.1, h.2⟩
  else
    none

private def Estimate.weightedSum (e : Estimate) : ℕ :=
  e.optimistic + 4 * e.expected + e.pessimistic

def Estimate.mean (e : Estimate) : Rat :=
  (e.weightedSum : Rat) / 6

def Estimate.roundUp (e : Estimate) : ℕ :=
  (e.weightedSum + 5) / 6

theorem Estimate.roundUp_bounds (e : Estimate) :
    e.optimistic ≤ e.roundUp ∧ e.roundUp ≤ e.pessimistic := by
  have hlo := e.valid.1
  have hhi := e.valid.2
  unfold Estimate.roundUp Estimate.weightedSum
  omega

end Stats.PERT
