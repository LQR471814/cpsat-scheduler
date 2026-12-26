module

public import CpsatScheduler.Internal.CpsatSolver.Domain.Int64
public import Mathlib.Tactic.Linarith.Frontend
public import Mathlib.Tactic.NormNum.Ineq

public section

namespace CpsatSolver

namespace Interval

@[expose]
def mulLower (a b : Interval) : ℤ :=
  min (min ((a.left : ℤ) * b.left) ((a.left : ℤ) * b.right))
      (min ((a.right : ℤ) * b.left) ((a.right : ℤ) * b.right))

@[expose]
def mulUpper (a b : Interval) : ℤ :=
  max (max ((a.left : ℤ) * b.left) ((a.left : ℤ) * b.right))
      (max ((a.right : ℤ) * b.left) ((a.right : ℤ) * b.right))

end Interval

theorem Interval.mem_ofValue (v : Int64) (x : ℤ) :
    x ∈ Interval.ofValue v ↔ x = v.val := by
  constructor
  · intro h
    exact le_antisymm h.2 h.1
  · intro h
    subst h
    exact ⟨le_rfl, le_rfl⟩

def Interval.neg (i : Interval) :
    Interval :=
  {
    left := ⟨-(i.right : ℤ)⟩
    right := ⟨-(i.left : ℤ)⟩
    left_le_right := Int.neg_le_neg i.left_le_right
  }

def Interval.add (a b : Interval) : Interval :=
  Interval.of ((a.left : ℤ) + b.left) ((a.right : ℤ) + b.right)
    (hlr := add_le_add a.left_le_right b.left_le_right)

def Interval.sub (a b : Interval) : Interval :=
  Interval.of ((a.left : ℤ) - b.right) ((a.right : ℤ) - b.left)
    (hlr := by linarith [a.left_le_right, b.left_le_right])

theorem Interval.mulLower_le_mulUpper (a b : Interval) :
    a.mulLower b ≤ a.mulUpper b := by
  unfold mulLower mulUpper
  exact
    (min_le_left _ _).trans (
      (min_le_left _ _).trans (
        (le_max_left _ _).trans (
          le_max_left _ _)))

def Interval.mul (a b : Interval) : Interval :=
  Interval.of (a.mulLower b) (a.mulUpper b)
    (hlr := a.mulLower_le_mulUpper b)

theorem Interval.separated_trans
  (hxa : Interval.separated x a) (hay : Interval.separated a y) :
    Interval.separated x y := by
  have hlr := a.left_le_right
  have hx : (x.right : ℤ) + 1 < (a.left : ℤ) := hxa
  have hy : (a.right : ℤ) + 1 < (y.left : ℤ) := hay
  have : (x.right : ℤ) + 1 < (y.left : ℤ) := by linarith
  exact this

def Interval.span (a b : Interval) : Interval :=
  {
    left := if (a.left : ℤ) ≤ b.left then a.left else b.left
    right := if (a.right : ℤ) ≤ b.right then b.right else a.right
    left_le_right := by
      have ha := a.left_le_right
      have hb := b.left_le_right
      split_ifs with hl hr
      · exact le_trans ha hr
      · exact ha
      · exact hb
      · exact le_trans (le_of_not_ge hl) ha
  }

theorem Interval.span_left (a b : Interval) :
    ((a.span b).left : ℤ) = min (a.left : ℤ) (b.left : ℤ) := by
  unfold Interval.span
  dsimp
  split_ifs with h
  · exact (min_eq_left h).symm
  · exact (min_eq_right (le_of_not_ge h)).symm

theorem Interval.span_right (a b : Interval) :
    ((a.span b).right : ℤ) = max (a.right : ℤ) (b.right : ℤ) := by
  unfold Interval.span
  dsimp
  split_ifs with h
  · exact (max_eq_right h).symm
  · exact (max_eq_left (le_of_not_ge h)).symm

theorem Interval.mem_span (a b : Interval) {x : ℤ} :
    x ∈ a.span b ↔
      min (a.left : ℤ) b.left ≤ x ∧ x ≤ max (a.right : ℤ) b.right := by
  constructor
  · intro h
    rw [← Interval.span_left, ← Interval.span_right]
    exact h
  · intro h
    rw [← Interval.span_left, ← Interval.span_right] at h
    exact h

theorem Interval.separated_span {a x b : Interval}
    (hx : Interval.separated a x) (hb : Interval.separated a b) :
    Interval.separated a (x.span b) := by
  change (a.right : ℤ) + 1 < ((x.span b).left : ℤ)
  rw [Interval.span_left]
  exact lt_min hx hb

def Interval.inter? (a b : Interval) : Option Interval :=
  if h : (Int64.max' a.left b.left : ℤ) ≤ Int64.min' a.right b.right then
    some {
      left := Int64.max' a.left b.left
      right := Int64.min' a.right b.right
      left_le_right := h
    }
  else
    none

theorem Interval.mem_inter? (a b : Interval) (x : ℤ) :
    (∃ i, Interval.inter? a b = some i ∧ x ∈ i) ↔ x ∈ a ∧ x ∈ b := by
  unfold Interval.inter?
  split_ifs with h
  · constructor
    · rintro ⟨i, hi, hx⟩
      cases hi
      exact ⟨⟨le_trans (Int64.le_max'_left a.left b.left) hx.1,
          le_trans hx.2 (Int64.min'_le_left a.right b.right)⟩,
        ⟨le_trans (Int64.le_max'_right a.left b.left) hx.1,
          le_trans hx.2 (Int64.min'_le_right a.right b.right)⟩⟩
    · intro ⟨ha, hb⟩
      refine ⟨_, rfl, ?_⟩
      exact ⟨Int64.max'_le ha.1 hb.1, Int64.le_min' ha.2 hb.2⟩
  · constructor
    · rintro ⟨i, hi, _⟩
      cases hi
    · intro ⟨ha, hb⟩
      have hxmin : x ≤ (Int64.min' a.right b.right : ℤ) := Int64.le_min' ha.2 hb.2
      have hmaxx : (Int64.max' a.left b.left : ℤ) ≤ x := Int64.max'_le ha.1 hb.1
      exact (h (le_trans hmaxx hxmin)).elim

def Interval.divPosConst (i : Interval)
  (divisor : ℤ) (pos : divisor > 0) :
    Interval :=
  {
    left := ⟨i.left.val / divisor⟩
    right := ⟨i.right.val / divisor⟩
    left_le_right := Int.ediv_le_ediv
      pos
      i.left_le_right
  }

theorem Interval.mem_const_div (i : Interval)
  (divisor : ℤ) (pos : divisor > 0) :
    ∀ x ∈ i, x / divisor ∈ i.divPosConst divisor pos :=
  fun x x_mem_i => by
    change (i.mem x) at x_mem_i
    dsimp [Interval.mem] at x_mem_i
    constructor
    · dsimp [divPosConst]
      apply Int.ediv_le_ediv
      · exact pos
      · exact x_mem_i.1
    · dsimp [divPosConst]
      apply Int.ediv_le_ediv
      · exact pos
      · exact x_mem_i.2

end CpsatSolver
