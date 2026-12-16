module

public import CpsatScheduler.Constraints
public import CpsatScheduler.Internal.CpsatSolver.Solver
import Std.Data.TreeMap.Basic

public section

namespace CpsatScheduler.Build

open CpsatSolver

structure TaskSpec (P : TaskParams) where
  id : Nat
  label : Option String := none
  scale : P.units.elem
  startDomain : NonemptyDomain
  startInHorizon : P.horizon.contains_interval startDomain.hull
  costDomain : NonemptyDomain
  costDemand : Array Constraints.CostDemand.Point

structure Prerequisite where
  predecessor : Nat
  successor : Nat

structure Containment where
  child : Nat
  parent : Nat

structure Spec (P : TaskParams) where
  tasks : Array (TaskSpec P)
  prerequisites : Array Prerequisite := #[]
  containments : Array Containment := #[]
  blocked : Array Constraints.Cumulative.Alloc := #[]
  blockedUnit : P.units.elem

structure BuiltSchedule (P : TaskParams) where
  model : Model
  tasks : Array (Task P)

structure TaskAssignment where
  id : Nat
  label : Option String
  scale : Unit.Scale
  start : CpsatSolver.Int64
  demand : Int
  cost : Int

def assignments (built : BuiltSchedule P) (result : SolveResult) :
    Except String (Array TaskAssignment) :=
  built.tasks.mapM fun task => do
    let read (var : IntVar) (field : String) := match result.ints.get? var.id with
      | some value => .ok value
      | none => .error s!"missing {field} (variable {var.id}) for task {task.id}"
    let start ← read task.start.intVar "start"
    if h : CpsatSolver.Int64.Nonoverflow start then
      pure {
        id := task.id
        label := task.label
        scale := task.unit.val
        start := ⟨start, h⟩
        demand := ← read task.demand "demand"
        cost := ← read task.cost "cost"
      }
    else
      throw s!"start overflows Int64 for task {task.id}"

private def checked (raw : LinearExpr.Raw) (context : String) : Except String LinearExpr :=
  match h : raw.interval? with
  | some interval => .ok ⟨raw, interval, (raw.interval?_eq_some_iff interval).mp h⟩
  | none => .error s!"{context}: expression may overflow Int64"

private def addTask (model : Model.Raw α) (spec : TaskSpec P) :
    Except String (Model.Raw (Task P)) := do
  let start := model.newIntVar spec.startDomain (spec.label.map (· ++ "_start"))
  let demand := start.newIntVar (demandDomainFor spec.scale.val)
    (spec.label.map (· ++ "_demand"))
  let cost := demand.newIntVar spec.costDomain (spec.label.map (· ++ "_cost"))
  let task : Task P := {
    id := spec.id
    label := spec.label
    start := ⟨start.result, spec.scale⟩
    demand := demand.result
    cost := cost.result
    start_in_horizon := spec.startInHorizon
  }
  if h : spec.costDemand.size > 0 then
    match Constraints.CostDemand.Table.ofPoints? task.demand.domain task.cost.domain
        spec.costDemand h with
    | some table => pure ((cost.addConstraint (table.constrain task .always)).withResult task)
    | none => throw s!"cost-demand point outside its domain for task {spec.id}"
  else
    throw s!"empty cost-demand table for task {spec.id}"

private def precedes (pred succ : Task P) : Except String BoundedLinearExpr := do
  let context := s!"prerequisite {pred.id} → {succ.id}"
  let predEnd := LinearExpr.Raw.fromAdd (.fromVar pred.start.intVar) (.fromConst (int 1))
  if pred.unit = succ.unit then
    pure ⟨.gte, .var succ.start.intVar, ← checked predEnd context⟩
  else
    let left ← checked (.fromMulConst (.fromVar succ.start.intVar) succ.unit.val) context
    let right ← checked (.fromMulConst predEnd pred.unit.val) context
    pure ⟨.gte, left, right⟩

private def contained (child parent : Task P) :
    Except String (BoundedLinearExpr × BoundedLinearExpr) := do
  let context := s!"containment {child.id} in {parent.id}"
  if h : child.unit.val ≤ parent.unit.val then
    let divides := P.units.divisibility parent.unit.val parent.unit.property
      child.unit.val child.unit.property h
    let ratio := Unit.Scale.exactRatio parent.unit.val child.unit.val divides
    let base := LinearExpr.Raw.fromVar parent.start.intVar
    let end_ := LinearExpr.Raw.fromAdd base (.fromConst (int 1))
    let childEnd := LinearExpr.Raw.fromAdd (.fromVar child.start.intVar) (.fromConst (int 1))
    let lo ← checked (.fromMulConst base ratio) context
    let hi ← checked (.fromMulConst end_ ratio) context
    pure (⟨.gte, .var child.start.intVar, lo⟩, ⟨.lte, ← checked childEnd context, hi⟩)
  else
    throw s!"{context}: child scale exceeds parent scale"

def buildModel (spec : Spec P) : Except String (BuiltSchedule P) := do
  let mut model := Model.Raw.empty
  let mut tasks := #[]
  let mut byId : Std.TreeMap Nat (Task P) := {}
  for input in spec.tasks do
    if byId.contains input.id then
      throw s!"duplicate task ID {input.id}"
    let next ← addTask model input
    tasks := tasks.push next.result
    byId := byId.insert input.id next.result
    model := next.withResult ()
  let find (id : Nat) := match byId.get? id with
    | some task => .ok task
    | none => .error s!"unknown task ID {id} in relationship"
  for edge in spec.prerequisites do
    let expr ← precedes (← find edge.predecessor) (← find edge.successor)
    model := model.addConstraint ⟨none, .always, .bounded_linear expr⟩
  for edge in spec.containments do
    let (lo, hi) ← contained (← find edge.child) (← find edge.parent)
    model := model.addConstraint ⟨none, .always, .bounded_linear lo⟩
    model := model.addConstraint ⟨none, .always, .bounded_linear hi⟩
  model ← Constraints.pack model tasks spec.blocked spec.blockedUnit
  let objective := tasks.foldl (fun sum task => LinearExpr.Raw.fromAdd sum (.fromVar task.cost))
    (.fromConst (int 0))
  let objective ← checked objective "total cost"
  let finalized ← (model.setObjective (.minimize objective)).finalize?
  pure ⟨finalized, tasks⟩

end CpsatScheduler.Build
