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

abbrev Horizon.scheduleTimeValue (h : Horizon)
    (u : Unit.Scale) (t : Std.Time.Timestamp) : ℤ :=
  ((unixInt t) - (unixInt h.epoch)) /
    (u.val * (intDur h.atomicDur))

structure Horizon.ValidTimestamp (h : Horizon) (u : Unit.Scale) where
  time : Std.Time.Timestamp
deriving DecidableEq

structure Horizon.ValidDuration (h : Horizon) (u : Unit.Scale) where
  duration : Std.Time.Duration
deriving DecidableEq

def Horizon.toScheduleTime
  (h : Horizon)
  (u : Unit.Scale)
  (vt : h.ValidTimestamp u) : Time :=
  {
    val := h.scheduleTimeValue u vt.time
    unit := u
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
  }

def Horizon.toStandardDuration (h : Horizon) (d : Duration) :
    Std.Time.Duration :=
  d.val * d.unit.val * h.atomicDur

theorem Duration.intDur_lt_of_lt {a b : Std.Time.Duration} (h : a > b) :
    intDur a > intDur b :=
  h

theorem Timestamp.unixInt_lt_of_le {a b : Std.Time.Timestamp} (h : a ≤ b) :
    unixInt a ≤ unixInt b :=
  h

def Horizon.ofStandardTime (start finish : Std.Time.Timestamp)
  (atomicDur : Std.Time.Duration)
  (in_order : start ≤ finish := by native_decide)
  (atomicDur_pos : atomicDur > 0 := by native_decide) :
    Horizon :=
  let endTick := (unixInt finish - unixInt start) / intDur atomicDur
  have hElapsed := Int.sub_nonneg.mpr (Timestamp.unixInt_lt_of_le in_order)
  have hZero : intDur (0 : Std.Time.Duration) = 0 := by decide
  have hStep : 0 < intDur atomicDur :=
    hZero ▸ Duration.intDur_lt_of_lt atomicDur_pos
  have hEnd : 0 ≤ endTick := Int.ediv_nonneg hElapsed (Int.le_of_lt hStep)
  {
    epoch := start
    atomicDur := atomicDur
    atomicDur_pos := atomicDur_pos
    startTimes := Interval.of 0 endTick (hlr := hEnd)
    startTimes_pos := Int.le_refl 0
  }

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
      }
      let next := iter (remaining - 1)
        (Nat.le_trans (Nat.sub_le remaining 1) rem_in_range)
      cur :: next
  iter (finish.val - start.val).toNat (Nat.le_refl _)

end CpsatScheduler

