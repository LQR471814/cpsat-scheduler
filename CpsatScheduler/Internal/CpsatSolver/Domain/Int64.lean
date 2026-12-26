module

public import CpsatScheduler.Internal.CpsatSolver.Domain.Defs
public import Mathlib.Algebra.Group.Int.Defs

import Mathlib.Tactic.Linarith.Frontend
import Mathlib.Tactic.NormNum.Ineq

public section

namespace CpsatSolver.Int64

@[expose]
def max' (a b : Int64) : Int64 :=
  if (a : ℤ) ≤ b then b else a

@[expose]
def min' (a b : Int64) : Int64 :=
  if (a : ℤ) ≤ b then a else b

theorem le_max'_left (a b : Int64) : (a : ℤ) ≤ max' a b := by
  unfold max'
  split_ifs with h
  · exact h
  · exact le_rfl

theorem le_max'_right (a b : Int64) : (b : ℤ) ≤ max' a b := by
  unfold max'
  split_ifs with h
  · exact le_rfl
  · exact le_of_not_ge h

theorem min'_le_left (a b : Int64) : (min' a b : ℤ) ≤ a := by
  unfold min'
  split_ifs with h
  · exact le_rfl
  · exact le_of_not_ge h

theorem min'_le_right (a b : Int64) : (min' a b : ℤ) ≤ b := by
  unfold min'
  split_ifs with h
  · exact h
  · exact le_rfl

theorem max'_le {a b : Int64} {c : ℤ}
    (ha : (a : ℤ) ≤ c) (hb : (b : ℤ) ≤ c) : (max' a b : ℤ) ≤ c := by
  unfold max'
  split_ifs
  · exact hb
  · exact ha

theorem le_min' {a b : Int64} {c : ℤ}
    (ha : c ≤ (a : ℤ)) (hb : c ≤ (b : ℤ)) : c ≤ (min' a b : ℤ) := by
  unfold min'
  split_ifs
  · exact ha
  · exact hb

end CpsatSolver.Int64
