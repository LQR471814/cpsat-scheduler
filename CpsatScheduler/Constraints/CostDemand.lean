module

public import CpsatScheduler.Internal.CpsatSolver
public import CpsatScheduler.Defs
public import CpsatScheduler.Model

import Mathlib.Tactic.IntervalCases
import CpsatScheduler.Internal.Util.PERT

namespace CpsatScheduler.Constraints.CostDemand

open CpsatSolver

public structure Point where
  -- time demanded is in terms of the atomic unit
  timeDemanded : CpsatSolver.Int64
  encodedCost : CpsatSolver.Int64
deriving DecidableEq

@[expose] public def PointsInDomain (points : List Point)
  (demand cost : NonemptyDomain) : Prop :=
    ∀ p ∈ points,
      ↑p.timeDemanded ∈ demand ∧
      ↑p.encodedCost ∈ cost

public structure Table where
  points : List Point
  nonempty : points.length > 0
  demand : NonemptyDomain
  cost : NonemptyDomain
  within : PointsInDomain points demand cost

def clampToInterval (i : Interval) (x : ℤ) :
    {v : CpsatSolver.Int64 // (v : ℤ) ∈ i} :=
  let value := max i.left.val (min i.right.val x)
  have lower : i.left.val ≤ value := le_max_left _ _
  have upper : value ≤ i.right.val :=
    max_le i.left_le_right (min_le_left _ _)
  ⟨⟨value⟩, lower, upper⟩

public structure PERTParams where
  points : ℕ
  optimistic : CpsatSolver.Int64
  expected : CpsatSolver.Int64
  pessimistic : CpsatSolver.Int64
  totalCost : CpsatSolver.Int64
  range_valid : optimistic.val ≤ expected.val ∧
    expected.val ≤ pessimistic.val ∧
    0 ≤ Float.ofInt (expected.val - optimistic.val) ∧
    Float.ofInt (expected.val - optimistic.val) ≤ Float.ofInt (pessimistic.val - optimistic.val)
  points_valid : points ≥ 2

public def Table.ofPERT (params : PERTParams) : Table :=
  let points := params.points
  let opt := params.optimistic
  let exp := params.expected
  let pes := params.pessimistic
  let totalCost := params.totalCost
  let valid := params.range_valid
  let demandRange : Interval := {
    left := opt
    right := pes
    left_le_right := le_trans valid.1 valid.2.1
  }
  let zero := CpsatSolver.Int64.of 0
  let costRange : Interval := if h : 0 ≤ totalCost.val then
    {left := zero, right := totalCost, left_le_right := h}
  else
    {left := totalCost, right := zero, left_le_right := le_of_not_ge h}
  let point (demand cost : ℤ) :
      {p : Point // (p.timeDemanded : ℤ) ∈ demandRange ∧ (p.encodedCost : ℤ) ∈ costRange} :=
    let d := clampToInterval demandRange demand
    let c := clampToInterval costRange cost
    {
      val := { timeDemanded := d.val, encodedCost := c.val }
      property := And.intro d.property c.property
    }
  -- Work with offsets so large absolute estimates do not take up precision
  -- needed for short spans.
  let mode := Float.ofInt (exp.val - opt.val)
  let span := Float.ofInt (pes.val - opt.val)
  let interpolated := points - 2
  let denominator := Float.ofNat (points - 1)
  let first := point opt.val totalCost.val
  let last := point pes.val 0
  let between := (List.range interpolated).map (fun step =>
    let step := (Float.ofNat step) + 1.0
    let p := step / denominator
    let offset := if opt = pes then
      0
    else
      let d : Stats.PERT.Distr := {
        opt := 0
        exp := mode
        pes := span
        valid := valid.2.2
      }
      (d.ppf (p ^ (1.0 / 3.0))).ceil.toUInt64.toNat
    let cost := (Float.ofInt totalCost.val * (1 - p)).toInt64.toInt
    point (opt.val + offset) cost)
  let rows := [first] ++ between ++ [last]
  {
    points := rows.map Subtype.val
    nonempty := by simp [rows]
    demand := NonemptyDomain.interval demandRange
    cost := NonemptyDomain.interval costRange
    within := by
      intro p hp
      obtain ⟨row, _, rfl⟩ := List.mem_map.mp hp
      exact ⟨(Domain.mem_interval _ _).mpr row.property.1,
        (Domain.mem_interval _ _).mpr row.property.2⟩
  }

@[expose] public def Point.toVector (p : Point) :
    Vector CpsatSolver.Int64 2 :=
  #v[p.timeDemanded, p.encodedCost]

instance (points : List Point) (demand costDom : NonemptyDomain) :
    Decidable (PointsInDomain points demand costDom) := by
  unfold PointsInDomain
  change Decidable (∀ p ∈ points,
    (↑p.timeDemanded : ℤ) ∈ demand.domain ∧
    (↑p.encodedCost : ℤ) ∈ costDom.domain)
  infer_instance

public def Table.ofPoints? (demand cost : NonemptyDomain)
  (points : List Point)
  (nonempty : points.length > 0) :
    Option Table :=
  if h : PointsInDomain points demand cost then
    some ⟨points, nonempty, demand, cost, h⟩
  else
    none

public def Table.constrain (table : Table)
  (demand cost : IntVar)
  (enforcement : Constraint.Enforcement)
  (hdemand : table.demand = demand.domain)
  (hcost : table.cost = cost.domain) :
    Constraint :=
  let targetVars : Vector IntVar 2 := #v[demand, cost]
  {
    variant := .allowed_assignments (n := 2)
      targetVars
      (table.points.map (fun p => Point.toVector p))
      (by
        -- length of a mapped list equals the length of the original
        rw [List.length_map]
        exact table.nonempty)
      (by
          -- every mapped row lies within the corresponding variable's domain
        intro row hrow i
        -- `row` comes from mapping `toVector` over the table points
        rw [List.mem_map] at hrow
        obtain ⟨p, hp, hpr⟩ := hrow
        subst hpr
        -- `targetVars` has exactly two entries, so `i` is 0 or 1
        obtain ⟨iv, hiv⟩ := i
        have hsize : targetVars.size = 2 := rfl
        rw [hsize] at hiv
        interval_cases iv
        · unfold targetVars Point.toVector
          simp only [Fin.zero_eta, Fin.isValue, Fin.getElem_fin, Nat.reduceAdd,
            Fin.coe_ofNat_eq_mod, Nat.zero_mod, Vector.getElem_mk, List.getElem_toArray,
            List.getElem_cons_zero]
          rw [Eq.symm hdemand]
          exact (table.within p hp).1
        · unfold targetVars Point.toVector
          simp only [Fin.mk_one, Fin.isValue, Fin.getElem_fin, Nat.reduceAdd, Fin.coe_ofNat_eq_mod,
            Nat.mod_succ, Vector.getElem_mk, List.getElem_toArray, List.getElem_cons_succ,
            List.getElem_cons_zero]
          rw [Eq.symm hcost]
          exact (table.within p hp).2)
    enforcement := enforcement
    label := .some s!"cost_demand_table_{cost.label}_{demand.label}"
  }

public def maxPointDemand (points : List Constraints.CostDemand.Point) :
    Constraints.CostDemand.Point :=
  match points with
  -- minimum time demanded is 0
  | .nil => ⟨0, 0⟩
  | .cons head next =>
    let nextMax := maxPointDemand next
    if head.timeDemanded > nextMax.timeDemanded then
      head
    else
      nextMax

@[expose] public def Table.fits (t : Table) (unit : Unit.Scale) : Prop :=
  let maxDemand := maxPointDemand t.points
  maxDemand.timeDemanded < unit.val

instance {t u} : Decidable (Table.fits t u) := by
  unfold Table.fits
  infer_instance

end CpsatScheduler.Constraints.CostDemand

namespace CpsatScheduler

public structure CostDemand where
  cost : CpsatSolver.IntVar
  demand : CpsatSolver.IntVar

public def Model.costDemandVars (m : Model α)
  (table : Constraints.CostDemand.Table)
  (enforcement : CpsatSolver.Constraint.Enforcement)
  (costLabel demandLabel : Option String := .none) : Model CostDemand :=
  let raw := m.raw.newIntVar table.demand demandLabel
  let demand := raw.result
  let raw := raw.newIntVar table.cost costLabel
  let cost := raw.result
  let raw := raw.addConstraint
    (table.constrain demand cost enforcement
      rfl rfl)
  { m with
    result := { cost, demand }
    raw := raw.withResult () }

end CpsatScheduler

