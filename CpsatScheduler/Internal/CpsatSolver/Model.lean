module

public import CpsatScheduler.Internal.CpsatSolver.RefVars

@[expose] public section

namespace CpsatSolver

structure Model.Raw (α : Type) where
  counter : Nat
  ints : Finset IntVar
  bools : Finset BoolVar
  intervals : Finset FixedSizeIntervalVar
  constraints : Finset Constraint
  objective : Objective
  result : α
deriving DecidableEq

def Model.Raw.empty : Model.Raw Unit := {
  counter := 0
  ints := {}
  bools := {}
  intervals := {}
  constraints := {},
  objective := .none
  result := ()
}

def Model.Raw.nextID (m : Model.Raw α) : Nat :=
  m.counter + 1

def Model.Raw.withResult (m : Model.Raw α) (result : β) : Model.Raw β :=
  { m with result }

def Model.Raw.newIntVar (m : Model.Raw α)
  (domain : NonemptyDomain)
  (label : Option String := none) :
    Model.Raw IntVar :=
  let v : IntVar := { id := m.nextID, domain, label }
  { m with
    counter := m.nextID
    ints := insert v m.ints
    result := v }

def Model.Raw.newBoolVar (m : Model.Raw α)
  (label : Option String := none) :
    Model.Raw BoolVar :=
  let v : BoolVar := { id := m.nextID, label }
  { m with
    counter := m.nextID
    bools := insert v m.bools,
    result := v }

def Model.Raw.newFixedSizeIntervalVar (m : Model.Raw α)
  (start : LinearExpr) (size : Int64)
  (size_nonneg : (0 : ℤ) ≤ size := by native_decide)
  (label : Option String := none) :
    Model.Raw FixedSizeIntervalVar :=
  let v : FixedSizeIntervalVar := { id := m.nextID, start, size, size_nonneg, label }
  { m with
    counter := m.nextID
    intervals := insert v m.intervals
    result := v }

def Model.Raw.addConstraint (m : Model.Raw α)
  (constraint : Constraint) : Model.Raw α :=
  { m with
    constraints := insert constraint m.constraints }

def Model.Raw.setObjective (m : Model.Raw α) (objective : Objective) : Model.Raw α :=
  { m with objective }



def AllRefsExist {α : Type} [RefVars α] [DecidableEq α]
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

structure Model where
  raw : Model.Raw Unit
  refs_exist :
    AllRefsExist raw.ints raw.bools raw.intervals raw.constraints ∧
    AllRefsExist raw.ints raw.bools raw.intervals {raw.objective}
deriving DecidableEq

def Model.Raw.finalize? (m : Model.Raw α) : Except String Model :=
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
