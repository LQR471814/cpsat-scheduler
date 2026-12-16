module

public import CpsatScheduler.Internal.CpsatSolver.RefVars

namespace CpsatSolver

public structure Model.Raw (α : Type) where
  lastID : ℕ
  ints : Finset IntVar
  bools : Finset BoolVar
  intervals : Finset FixedSizeIntervalVar
  constraints : Finset Constraint
  objective : Objective
  result : α
deriving DecidableEq

@[expose] public def Model.Raw.empty : Model.Raw Unit := {
  lastID := 0
  ints := {}
  bools := {}
  intervals := {}
  constraints := {},
  objective := .none
  result := ()
}

def Model.Raw.nextID (m : Model.Raw α) : Nat :=
  m.lastID + 1

@[expose] public def Model.Raw.withResult (m : Model.Raw α) (result : β) : Model.Raw β :=
  { m with result }

public def Model.Raw.newIntVar (m : Model.Raw α)
  (domain : NonemptyDomain)
  (label : Option String := none) :
    Model.Raw IntVar :=
  let v : IntVar := { id := m.nextID, domain, label }
  { m with
    lastID := m.nextID
    ints := insert v m.ints
    result := v }

public def Model.Raw.newBoolVar (m : Model.Raw α)
  (label : Option String := none) :
    Model.Raw BoolVar :=
  let v : BoolVar := { id := m.nextID, label }
  { m with
    lastID := m.nextID
    bools := insert v m.bools,
    result := v }

public def Model.Raw.newFixedSizeIntervalVar (m : Model.Raw α)
  (start : LinearExpr) (size : Int64)
  (size_nonneg : (0 : ℤ) ≤ size := by native_decide)
  (label : Option String := none) :
    Model.Raw FixedSizeIntervalVar :=
  let v : FixedSizeIntervalVar := { id := m.nextID, start, size, size_nonneg, label }
  { m with
    lastID := m.nextID
    intervals := insert v m.intervals
    result := v }

public def Model.Raw.addConstraint (m : Model.Raw α)
  (constraint : Constraint) : Model.Raw α :=
  { m with
    constraints := insert constraint m.constraints }

public def Model.Raw.setObjective (m : Model.Raw α) (objective : Objective) : Model.Raw α :=
  { m with objective }



@[expose] public def AllRefsExist {α : Type} [RefVars α] [DecidableEq α]
    (ints : Finset IntVar) (bools : Finset BoolVar)
    (intervals : Finset FixedSizeIntervalVar) (set : Finset α) : Prop :=
  ∀ a ∈ set,
    (∀ v ∈ RefVars.ints a, v ∈ ints) ∧
    (∀ v ∈ RefVars.bools a, v ∈ bools) ∧
    (∀ v ∈ RefVars.fixedSizeIntervals a, v ∈ intervals)

instance {α : Type} [RefVars α] [DecidableEq α]
    (ints : Finset IntVar) (bools : Finset BoolVar)
    (intervals : Finset FixedSizeIntervalVar) (set : Finset α) :
    Decidable (AllRefsExist ints bools intervals set) := by
  unfold AllRefsExist
  infer_instance

public structure Model where
  raw : Model.Raw Unit
  refs_exist :
    AllRefsExist raw.ints raw.bools raw.intervals raw.constraints ∧
    AllRefsExist raw.ints raw.bools raw.intervals {raw.objective}
deriving DecidableEq

public def Model.Raw.finalize? (m : Model.Raw α) : Except String Model :=
  if h : AllRefsExist m.ints m.bools m.intervals m.constraints then
    if ho : AllRefsExist m.ints m.bools m.intervals {m.objective} then
      let checked : Model := {
        raw := m.withResult ()
        refs_exist := ⟨h, ho⟩
      }
      .ok checked
    else .error "objective references an undeclared variable"
  else .error "constraint references an undeclared variable"

end CpsatSolver
