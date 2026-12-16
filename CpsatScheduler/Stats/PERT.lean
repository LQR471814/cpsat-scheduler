module

public import Init.Data.Rat.Basic
import Init.Omega

public section

namespace Stats.PERT

/-- Three expert estimates in the same nonnegative duration unit. -/
structure Estimate where
  optimistic : Nat
  mostLikely : Nat
  pessimistic : Nat
  optimistic_le : optimistic ≤ mostLikely
  mostLikely_le : mostLikely ≤ pessimistic

def Estimate.of? (optimistic mostLikely pessimistic : Nat) : Option Estimate :=
  if h : optimistic ≤ mostLikely ∧ mostLikely ≤ pessimistic then
    some ⟨optimistic, mostLikely, pessimistic, h.1, h.2⟩
  else
    none

private def Estimate.weightedSum (e : Estimate) : Nat :=
  e.optimistic + 4 * e.mostLikely + e.pessimistic

/-- The weighted three-point estimate, with no loss of precision. -/
def Estimate.mean (e : Estimate) : Rat :=
  (e.weightedSum : Rat) / 6

/-- Reserve whole time units by rounding the estimate up. -/
def Estimate.roundUp (e : Estimate) : Nat :=
  (e.weightedSum + 5) / 6

theorem Estimate.roundUp_bounds (e : Estimate) :
    e.optimistic ≤ e.roundUp ∧ e.roundUp ≤ e.pessimistic := by
  have hlo := e.optimistic_le
  have hhi := e.mostLikely_le
  unfold Estimate.roundUp Estimate.weightedSum
  omega

end Stats.PERT
