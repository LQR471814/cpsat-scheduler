module

public import CpsatScheduler.Internal.CpsatSolver

@[expose] public section

namespace CpsatScheduler

open CpsatSolver

structure Horizon where
  /-- what real timestamp corresponds to schedule timestamp 0 -/
  epoch : Std.Time.Timestamp
  /-- what duration the atomic unit (1) is in real time -/
  atomicDur : Std.Time.Duration
  atomicDur_pos : atomicDur > 0
  startTimes : CpsatSolver.Interval
  startTimes_pos : startTimes.left ≥ (0 : ℤ)

def Horizon.contains_interval (h : Horizon) (d : CpsatSolver.Interval) :=
  d ⊆ h.startTimes

instance : Decidable (Horizon.contains_interval h d) := by
  unfold Horizon.contains_interval HasSubset.Subset instHasSubsetInterval
  infer_instance

def Horizon.start (h : Horizon) := h.startTimes.left
def Horizon.end (h : Horizon) := h.startTimes.right

structure TimeConfig where
  horizon : Horizon
  units : CpsatSolver.Unit.Set

structure Task (P : TimeConfig) where
  id : ℕ
  label : Option String
  start : CpsatSolver.UnitAwareIntVar P.units
  demand : CpsatSolver.IntVar
  cost : CpsatSolver.IntVar
  start_in_horizon : P.horizon.contains_interval start.intVar.domainHull

def Task.unit (t : Task T) := t.start.scale

def demandDomainFor (unit : Unit.Scale) :=
  (NonemptyDomain.interval
    (CpsatSolver.Interval.of 0 unit.val
      (hl := by native_decide)
      (hr := unit.nonoverflow)
      (hlr := Int.le_of_lt unit.pos)))

def Task.demandDomain (t : Task T) :=
  demandDomainFor t.unit.val

def Task.MemDemandInterval (t : Task T) (x : ℤ) : Prop :=
  0 ≤ x ∧ x ≤ t.unit.val

instance {T : TimeConfig} (t : Task T) (x : ℤ) : Decidable (Task.MemDemandInterval t x) :=
  (inferInstance : Decidable (0 ≤ x ∧ x ≤ t.unit.val))

def Task.MemDemand (t : Task T) (x : ℤ) : Prop :=
  x ∈ (Task.demandDomain t).domain

theorem Task.mem_demand_domain (t : Task T) (x : ℤ)
  : Task.MemDemandInterval t x ↔ Task.MemDemand t x
  := by
    unfold Task.MemDemandInterval Task.MemDemand Task.demandDomain demandDomainFor
    rw [show (NonemptyDomain.interval _).domain = Domain.interval _ from rfl,
      Domain.mem_interval]
    change (0 ≤ x ∧ x ≤ t.unit.val) ↔ (0 ≤ x ∧ x ≤ t.unit.val)
    rfl

theorem Task.memDemand_iff (t : Task T) (x : ℤ) :
    Task.MemDemand t x ↔ 0 ≤ x ∧ x ≤ t.unit.val :=
  (Task.mem_demand_domain t x).symm

instance {T : TimeConfig} (t : Task T) (x : ℤ) : Decidable (Task.MemDemand t x) :=
  if h : Task.MemDemandInterval t x then
    Decidable.isTrue ((Task.mem_demand_domain t x).mp
      h)
  else
    Decidable.isFalse (fun assump => by
      have h1 := (Task.mem_demand_domain t x).mpr assump
      exact h h1)

/-- schedule time, converted to and from real time (Std.Time) -/
@[ext]
structure Time where
  val : ℤ
  unit : Unit.Scale
  nonneg : 0 ≤ val
  le_max : val ≤ CpsatSolver.Int64.max
deriving DecidableEq

def Time.toInt64 (t : Time) : CpsatSolver.Int64 :=
  {
    val := t.val,
    property := by
      unfold Int64.Nonoverflow
      constructor
      · have nonneg := t.nonneg
        have min_le_nonneg : Int64.min ≤ 0 :=
          by native_decide
        apply le_trans (b := 0)
        · exact min_le_nonneg
        · exact nonneg
      · exact t.le_max
  }

def Duration := Time

end CpsatScheduler

