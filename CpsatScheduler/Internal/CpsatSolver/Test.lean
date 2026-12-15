module

public import CpsatScheduler.Internal.CpsatSolver.Model

public section
namespace CpsatSolver

def testDomain : NonemptyDomain :=
  NonemptyDomain.interval
    (Interval.of 0 10 ⟨by native_decide, by native_decide⟩ (by native_decide))

def allocateMany : Nat → Model.Raw α → Model.Raw α
  | 0, m => m
  | n + 1, m =>
    let next := m.newIntVar testDomain
    allocateMany n (next.withResult m.result)

def constructionTest : Model.Raw (IntVar × IntVar) :=
  let m := Model.Raw.empty.newIntVar testDomain (some "same")
  let first := m.result
  let m := allocateMany 3 m
  let m := m.newIntVar testDomain (some "same")
  let second := m.result
  m.withResult (first, second)

example : constructionTest.counter = 5 := by decide
example : constructionTest.result.1.id = 1 := by decide
example : constructionTest.result.2.id = 5 := by decide

end CpsatSolver
