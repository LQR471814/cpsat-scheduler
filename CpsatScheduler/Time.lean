module

public import CpsatScheduler.Defs
public import CpsatScheduler.Internal.CpsatSolver

import all Std.Time.Duration
import all Std.Time.DateTime.Timestamp
import Std.Time.Internal.UnitVal

@[expose] public section

namespace CpsatScheduler

open CpsatSolver

abbrev unixInt (t : Std.Time.Timestamp) :=
  t.toNanosecondsSinceUnixEpoch.toInt

abbrev intDur (d : Std.Time.Duration) :=
  d.toNanoseconds.toInt

theorem Time.nonoverflow (t : Time) :
    CpsatSolver.Int64.Nonoverflow t.val := by
  unfold Int64.Nonoverflow
  constructor
  · have h1 := t.nonneg
    have h2 : Int64.min ≤ 0 := by native_decide
    exact Int.le_trans h2 h1
  · exact t.le_max

abbrev Horizon.NonnegStandardTime (h : Horizon)
    (t : Std.Time.Timestamp) : Prop :=
  (unixInt t) - (unixInt h.epoch) ≥ 0

abbrev Horizon.scheduleTimeValue (h : Horizon)
    (u : Unit.Scale) (t : Std.Time.Timestamp) : ℤ :=
  ((unixInt t) - (unixInt h.epoch)) /
    (u.val * (intDur h.atomicDur))

structure Horizon.ValidTimestamp (h : Horizon) (u : Unit.Scale) where
  time : Std.Time.Timestamp
  nonneg_since_ref : h.NonnegStandardTime time := by native_decide
  within_bounds : h.scheduleTimeValue u time ∈ h.startTimes := by native_decide
deriving DecidableEq

def Horizon.ScheduleDurationLeMax (h : Horizon)
    (d : Std.Time.Duration) (u : Unit.Scale) : Prop :=
  (intDur d) / (intDur h.atomicDur) / u.val ≤
    CpsatSolver.Int64.max

instance : Decidable (Horizon.ScheduleDurationLeMax H D U) := by
  unfold Horizon.ScheduleDurationLeMax
  infer_instance

structure Horizon.ValidDuration (h : Horizon) (u : Unit.Scale) where
  duration : Std.Time.Duration
  nonneg_dur : (intDur duration) ≥ 0 := by native_decide
  div_safe : h.ScheduleDurationLeMax duration u := by native_decide
deriving DecidableEq

def Horizon.toScheduleTime
  (h : Horizon)
  (u : Unit.Scale)
  (vt : h.ValidTimestamp u) : Time :=
  {
    val := h.scheduleTimeValue u vt.time
    unit := u
    nonneg := Int.le_trans h.startTimes_pos vt.within_bounds.1
    le_max := Int.le_trans vt.within_bounds.2 h.startTimes.right.property.2
  }

def Horizon.toStandardTime (h : Horizon) (t : Time) :
    Std.Time.Timestamp :=
  h.epoch + t.val * t.unit.val * h.atomicDur

def Horizon.toScheduleDuration (h : Horizon) (u : Unit.Scale)
  (vd : h.ValidDuration u) :
    Duration :=
  let d := vd.duration
  let units := (intDur d) / (intDur h.atomicDur) / u.val
  {
    val := units
    unit := u
    nonneg := by
      unfold units
      apply Int.ediv_nonneg
      · apply Int.ediv_nonneg
        · exact vd.nonneg_dur
        · exact Int.le_of_lt h.atomicDur_pos
      · exact Int.le_of_lt u.pos
    le_max := vd.div_safe
  }

def Horizon.toStandardDuration (h : Horizon) (d : Duration) :
    Std.Time.Duration :=
  d.val * d.unit.val * h.atomicDur

theorem Duration.intDur_lt_of_lt {a b : Std.Time.Duration} (h : a > b) :
    intDur a > intDur b :=
  h

theorem Duration.intDur_lt_of_le {a b : Std.Time.Duration} (h : a ≤ b) :
    intDur a ≤ intDur b :=
  h

theorem Timestamp.unixInt_lt_of_lt {a b : Std.Time.Timestamp} (h : a > b) :
    unixInt a > unixInt b :=
  h

theorem Timestamp.unixInt_lt_of_le {a b : Std.Time.Timestamp} (h : a ≤ b) :
    unixInt a ≤ unixInt b :=
  h

def Horizon.ofStandardTime (start finish : Std.Time.Timestamp)
  (atomicDur : Std.Time.Duration)
  (in_order : start ≤ finish := by native_decide)
  (atomicDur_pos : atomicDur > 0 := by native_decide)
  (end_le_max :
    (unixInt finish - unixInt start) / intDur atomicDur ≤ Int64.max := by native_decide) :
    Horizon :=
  let endTick := (unixInt finish - unixInt start) / intDur atomicDur
  have hElapsed := Int.sub_nonneg.mpr (Timestamp.unixInt_lt_of_le in_order)
  have hZero : intDur (0 : Std.Time.Duration) = 0 := by decide
  have hStep : 0 < intDur atomicDur :=
    hZero ▸ Duration.intDur_lt_of_lt atomicDur_pos
  have hEnd : 0 ≤ endTick := Int.ediv_nonneg hElapsed (Int.le_of_lt hStep)
  have hMin : Int64.min ≤ 0 := by decide
  {
    epoch := start
    atomicDur := atomicDur
    atomicDur_pos := atomicDur_pos
    startTimes := Interval.of 0 endTick
      (hl := by decide) (hr := ⟨Int.le_trans hMin hEnd, end_le_max⟩) (hlr := hEnd)
    startTimes_pos := Int.le_refl 0
  }

theorem Horizon.toScheduleTime_val_mono
  (h : Horizon) (u : Unit.Scale) {a b : h.ValidTimestamp u}
  (hab : a.time ≥ b.time) :
    (h.toScheduleTime u a).val ≥ (h.toScheduleTime u b).val := by
  apply Int.ediv_le_ediv
  · have h1 := h.atomicDur_pos
    have h2 : (0 : ℤ) < u.val := by exact_mod_cast u.pos
    exact mul_pos h2 h1
  · exact Int.sub_le_sub_right (Timestamp.unixInt_lt_of_le hab) _

theorem Horizon.toScheduleTime_val_anti
  (h : Horizon) (u : Unit.Scale) {a b : h.ValidTimestamp u}
  (hab : a.time ≤ b.time) :
    (h.toScheduleTime u a).val ≤ (h.toScheduleTime u b).val :=
  h.toScheduleTime_val_mono u hab

theorem Horizon.toScheduleDuration_val_mono
  (h : Horizon) (u : Unit.Scale) {a b : h.ValidDuration u}
  (hab : a.duration ≥ b.duration) :
    (h.toScheduleDuration u a).val ≥ (h.toScheduleDuration u b).val := by
  apply Int.ediv_le_ediv (by exact_mod_cast u.pos)
  apply Int.ediv_le_ediv h.atomicDur_pos
  exact Duration.intDur_lt_of_le hab

theorem Horizon.toScheduleDuration_val_anti
  (h : Horizon) (u : Unit.Scale) {a b : h.ValidDuration u}
  (hab : a.duration ≤ b.duration) :
    (h.toScheduleDuration u a).val ≤ (h.toScheduleDuration u b).val :=
  h.toScheduleDuration_val_mono u hab

structure Event (H : Horizon) (u : Unit.Scale) where
  start : H.ValidTimestamp u
  finish : H.ValidTimestamp u
  in_order : finish.time ≥ start.time
deriving DecidableEq

def Event.mapOverUnits (e : Event H u) (map : Time → α) :=
  let start := H.toScheduleTime u e.start
  let finish := H.toScheduleTime u e.finish
  let rec iter (remaining : ℕ)
    (rem_in_range : remaining ≤ (finish.val - start.val).toNat) :=
    if remaining = 0 then
      List.nil
    else
      let i := finish.val - remaining
      let cur := map {
        val := i
        unit := u
        nonneg := by
          unfold i
          have finish_ge_start : finish.val ≥ start.val := by
            apply Horizon.toScheduleTime_val_mono
            exact e.in_order
          have finish_nonneg : finish.val - start.val ≥ 0 := by
            apply Int.sub_nonneg.mpr
            exact finish_ge_start
          have h : (remaining : ℤ) ≤ (finish.val - start.val).toNat :=
            Int.ofNat_le.mpr rem_in_range
          rw [Int.toNat_of_nonneg finish_nonneg] at h
          have := start.nonneg
          omega
        le_max := by
          unfold i
          have h1 : finish.val - (remaining : ℤ) ≤ finish.val :=
            Int.sub_le_self _ (Int.natCast_nonneg remaining)
          exact Int.le_trans h1 finish.le_max
      }
      let next := iter (remaining - 1)
        (Nat.le_trans (Nat.sub_le remaining 1) rem_in_range)
      cur :: next
  iter (finish.val - start.val).toNat (Nat.le_refl _)

end CpsatScheduler

