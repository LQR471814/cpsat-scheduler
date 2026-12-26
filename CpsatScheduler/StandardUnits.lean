module

public import CpsatScheduler.Internal.CpsatSolver.Unit.Set
public meta import Mathlib.Data.Finset.Insert
public meta import CpsatScheduler.Internal.CpsatSolver.Unit.Scale
public meta import CpsatScheduler.Internal.CpsatSolver.Unit.Set
public import Std.Time

@[expose] public section

namespace CpsatScheduler.StandardUnits

open CpsatSolver

def atomicDuration : Std.Time.Duration :=
  Std.Time.Duration.ofSeconds 0 |>.addMinutes 15

namespace Raw

def atomic : Unit.Scale := Unit.Scale.of 1
abbrev fifteen_minute := atomic
def four_hour := Unit.Scale.of (16*fifteen_minute.val)
def day := Unit.Scale.of (24*four_hour.val)
def week := Unit.Scale.of (7*day.val)
def two_week := Unit.Scale.of (2*week.val)
def month := Unit.Scale.of (4*week.val)
def quarter := Unit.Scale.of (12*week.val)
def year := Unit.Scale.of (4*quarter.val)
def two_year := Unit.Scale.of (2*year.val)
def four_year := Unit.Scale.of (4*year.val)
def eight_year := Unit.Scale.of (8*year.val)
def sixteen_year := Unit.Scale.of (16*year.val)
def thirtytwo_year := Unit.Scale.of (32*year.val)
def sixtyfour_year := Unit.Scale.of (64*year.val)

end Raw

def units : Unit.Set := {
  set := {
    Raw.atomic,
    Raw.four_hour,
    Raw.day,
    Raw.week,
    Raw.two_week,
    Raw.month,
    Raw.quarter,
    Raw.year,
    Raw.two_year,
    Raw.four_year,
    Raw.eight_year,
    Raw.sixteen_year,
    Raw.thirtytwo_year,
    Raw.sixtyfour_year
  }
  has_atomic := by native_decide
  divisibility := by native_decide
}

def atomic : units.elem := ⟨Raw.atomic, by native_decide⟩
abbrev fifteen_minute := atomic
def four_hour : units.elem := ⟨Raw.four_hour, by native_decide⟩
def day : units.elem := ⟨Raw.day, by native_decide⟩
def week : units.elem := ⟨Raw.week, by native_decide⟩
def two_week : units.elem := ⟨Raw.two_week, by native_decide⟩
def month : units.elem := ⟨Raw.month, by native_decide⟩
def quarter : units.elem := ⟨Raw.quarter, by native_decide⟩
def year : units.elem := ⟨Raw.year, by native_decide⟩
def two_year : units.elem := ⟨Raw.two_year, by native_decide⟩
def four_year : units.elem := ⟨Raw.four_year, by native_decide⟩
def eight_year : units.elem := ⟨Raw.eight_year, by native_decide⟩
def sixteen_year : units.elem := ⟨Raw.sixteen_year, by native_decide⟩
def thirtytwo_year : units.elem := ⟨Raw.thirtytwo_year, by native_decide⟩
def sixtyfour_year : units.elem := ⟨Raw.sixtyfour_year, by native_decide⟩

end CpsatScheduler.StandardUnits

