module

public import CpsatScheduler.Internal.CpsatSolver.Domain.Defs
public import Mathlib.Algebra.Group.Int.Defs

import Mathlib.Tactic.Linarith.Frontend
import Mathlib.Tactic.NormNum.Ineq

public section

namespace CpsatSolver.Int64

@[expose]
def max' (a b : ℤ) : ℤ :=
  if a ≤ b then b else a

@[expose]
def min' (a b : ℤ) : ℤ :=
  if a ≤ b then a else b

theorem le_max'_left (a b : ℤ) : a ≤ max' a b := by
  unfold max'
  split_ifs with h
  · exact h
  · exact le_rfl

theorem le_max'_right (a b : ℤ) : b ≤ max' a b := by
  unfold max'
  split_ifs with h
  · exact le_rfl
  · exact le_of_not_ge h

theorem min'_le_left (a b : ℤ) : min' a b ≤ a := by
  unfold min'
  split_ifs with h
  · exact le_rfl
  · exact le_of_not_ge h

theorem min'_le_right (a b : ℤ) : min' a b ≤ b := by
  unfold min'
  split_ifs with h
  · exact h
  · exact le_rfl

theorem max'_le {a b c : ℤ}
    (ha : a ≤ c) (hb : b ≤ c) : max' a b ≤ c := by
  unfold max'
  split_ifs
  · exact hb
  · exact ha

theorem le_min' {a b c : ℤ}
    (ha : c ≤ a) (hb : c ≤ b) : c ≤ min' a b := by
  unfold min'
  split_ifs
  · exact ha
  · exact hb

end CpsatSolver.Int64
