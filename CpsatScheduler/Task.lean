module

public import CpsatScheduler.Defs
public import CpsatScheduler.Internal.CpsatSolver.Domain.Defs

public section

namespace CpsatScheduler

open CpsatSolver

def Task.unit (task : Task S) :=
  task.start.scale

def demandDomainFor (unit : Unit.Scale) :=
  (NonemptyDomain.interval
    (CpsatSolver.Interval.of 0 unit.val
      (hl := by native_decide)
      (hr := unit.nonoverflow)
      (hlr := Int.le_of_lt unit.pos)))

def Task.demandDomain (task : Task S) :=
  demandDomainFor task.unit.val

@[expose] def Task.MemDemandInterval (task : Task S) (x : ℤ) : Prop :=
  0 ≤ x ∧ x ≤ task.unit.val

instance {S : TaskParams} (T : Task S) (x : ℤ) : Decidable (Task.MemDemandInterval T x) :=
  (inferInstance : Decidable (0 ≤ x ∧ x ≤ T.unit.val))

def Task.MemDemand (task : Task S) (x : ℤ) : Prop :=
  x ∈ (Task.demandDomain task).domain

theorem Task.mem_demand_domain (task : Task S) (x : ℤ)
  : Task.MemDemandInterval task x ↔ Task.MemDemand task x
  := by
    unfold Task.MemDemandInterval Task.MemDemand Task.demandDomain demandDomainFor
    rw [show (NonemptyDomain.interval _).domain = Domain.interval _ from rfl,
      Domain.mem_interval]
    change (0 ≤ x ∧ x ≤ task.unit.val) ↔ (0 ≤ x ∧ x ≤ task.unit.val)
    rfl

theorem Task.memDemand_iff (task : Task S) (x : ℤ) :
    Task.MemDemand task x ↔ 0 ≤ x ∧ x ≤ task.unit.val :=
  (Task.mem_demand_domain task x).symm

instance {S : TaskParams} (T : Task S) (x : ℤ) : Decidable (Task.MemDemand T x) :=
  if h : Task.MemDemandInterval T x then
    Decidable.isTrue ((Task.mem_demand_domain T x).mp
      h)
  else
    Decidable.isFalse (fun assump => by
      have h1 := (Task.mem_demand_domain T x).mpr assump
      exact h h1)

-- def Task.startDomainOf {us : Unit.Set} (horizon : Horizon)
--   (unit : us.elem)
--   (lo : ℤ := horizon.start)
--   (hi : ℤ := horizon.end / unit.val.val - 1)
--   (label : Option String := none)
--   (hle : lo ≤ hi := by native_decide)
--   (hbegin : (horizon.start : ℤ) ≤ lo * unit.val.val := by native_decide)
--   (hend : (hi + 1) * unit.val.val ≤ horizon.end := by native_decide) :=
--

end CpsatScheduler

