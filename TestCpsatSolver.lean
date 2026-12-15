import CpsatScheduler.Internal.CpsatSolver.Model

open CpsatSolver

def xDomain : NonemptyDomain :=
  NonemptyDomain.interval (Interval.of 0 10 ⟨by native_decide, by native_decide⟩ (by native_decide))

def yDomain : NonemptyDomain :=
  NonemptyDomain.interval (Interval.of 0 5 ⟨by native_decide, by native_decide⟩ (by native_decide))

def demo : Model (IntVar × IntVar) :=
  let m := Model.empty.newIntVar xDomain (some "x (not a python ident!)")
  let x := m.result
  let m := m.newIntVar yDomain (some "y")
  let y := m.result
  m.withResult (x, y)

def x : IntVar := demo.result.1
def y : IntVar := demo.result.2

example : x.id = 1 ∧ y.id = 2 ∧ demo.counter = 2 := by decide

def main : IO Unit := do
  IO.println s!"allocated ids x={x.id} y={y.id} next={demo.counter + 1}"
