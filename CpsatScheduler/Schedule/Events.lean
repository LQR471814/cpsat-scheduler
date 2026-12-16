module

public import CpsatScheduler.Schedule.Conversion
import Std.Time.DateTime.Timestamp

public section

namespace CpsatScheduler.Schedule

open CpsatSolver

structure Event where
  start : Std.Time.Timestamp
  finish : Std.Time.Timestamp
  in_order : finish ≥ start
deriving DecidableEq

def Event.mapOverUnits (e : Event) (c : Config)
    (u : Unit.Scale)
    (map : Time → α) := fun hs1 hs2 hf1 hf2 =>
  let start := c.toScheduleTime e.start u hs1 hs2
  let finish := c.toScheduleTime e.finish u hf1 hf2
  let rec iter (remaining : ℕ) (rem_in_range :
      remaining ≤ (finish.val - start.val).toNat) :=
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
            apply Config.toScheduleTime_val_mono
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

end CpsatScheduler.Schedule

