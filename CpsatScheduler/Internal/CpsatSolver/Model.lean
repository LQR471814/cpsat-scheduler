module

public import CpsatScheduler.Internal.CpsatSolver.RefVars
public import CpsatScheduler.Internal.CpsatSolver.Encodability

@[expose] public section
namespace CpsatSolver

def AllRefsExist {α : Type} [RefVars α] [DecidableEq α]
    (ints : Finset IntVar) (bools : Finset BoolVar)
    (intervals : Finset FixedSizeIntervalVar) (set : Finset α) : Prop :=
  ∀ a ∈ set,
    (∀ v ∈ RefVars.ints a, v ∈ ints) ∧
    (∀ v ∈ RefVars.bools a, v ∈ bools) ∧
    (∀ v ∈ RefVars.fixedSizeIntervals a, v ∈ intervals)

structure CheckedModel where
  ints : Finset IntVar
  bools : Finset BoolVar
  intervals : Finset FixedSizeIntervalVar
  constraints : Finset Constraint
  objective : Objective
  refs_exist :
    AllRefsExist ints bools intervals constraints ∧
    AllRefsExist ints bools intervals {objective}
deriving DecidableEq

structure Model (α : Type) where
  counter : Nat
  ints : Finset IntVar
  bools : Finset BoolVar
  intervals : Finset FixedSizeIntervalVar
  constraints : Finset Constraint
  objective : Objective
  result : α
deriving DecidableEq

def Model.empty : Model Unit := {
  counter := 0
  ints := {}
  bools := {}
  intervals := {}
  constraints := {},
  objective := .none
  result := ()
}

def Model.nextID (m : Model α) : Nat :=
  m.counter + 1

def Model.withResult (m : Model α) (result : β) : Model β :=
  { m with result }

def Model.newIntVar (m : Model α)
  (domain : NonemptyDomain)
  (label : Option String := none) :
    Model IntVar :=
  let v : IntVar := { id := m.nextID, domain, label }
  { m with
    counter := m.nextID
    ints := insert v m.ints
    result := v }

def Model.newBoolVar (m : Model α)
  (label : Option String := none) :
    Model BoolVar :=
  let v : BoolVar := { id := m.nextID, label }
  { m with
    counter := m.nextID
    bools := insert v m.bools,
    result := v }

def Model.newFixedSizeIntervalVar (m : Model α)
  (start : LinearExpr) (size : Int64)
  (size_nonneg : (0 : ℤ) ≤ size := by native_decide)
  (label : Option String := none) :
    Model FixedSizeIntervalVar :=
  let v : FixedSizeIntervalVar := { id := m.nextID, start, size, size_nonneg, label }
  { m with
    counter := m.nextID
    intervals := insert v m.intervals
    result := v }

def Model.addConstraint (m : Model α)
  (constraint : Constraint) : Model α :=
  { m with
    constraints := insert constraint m.constraints }

def Model.setObjective (m : Model α) (objective : Objective) : Model α :=
  { m with objective }

noncomputable def Model.finalize? (m : Model α) : Except String CheckedModel := by
  classical
  exact if h : AllRefsExist m.ints m.bools m.intervals m.constraints then
    if ho : AllRefsExist m.ints m.bools m.intervals {m.objective} then
      let checked : CheckedModel := {
        ints := m.ints
        bools := m.bools
        intervals := m.intervals
        constraints := m.constraints
        objective := m.objective
        refs_exist := ⟨h, ho⟩
      }
      .ok checked
    else .error "objective references an undeclared variable"
  else .error "constraint references an undeclared variable"

abbrev RawModel := Model Unit
abbrev SolverModel := CheckedModel
end CpsatSolver
