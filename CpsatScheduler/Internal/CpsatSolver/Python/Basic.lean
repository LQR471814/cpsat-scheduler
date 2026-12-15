module

public import CpsatScheduler.Internal.CpsatSolver.Defs
public import CpsatScheduler.Internal.Python.Basic

public section

namespace CpsatSolver

private theorem not_reserved_e_suffix (s : String) :
    ¬ ("e_" ++ s) ∈ Python.ReservedKeywords := by
  have hkw : ∀ kw ∈ Python.ReservedKeywords, '_' ∉ kw.toList := by
    decide
  intro hmem
  have : '_' ∈ ("e_" ++ s).toList := by
    simp [String.toList_append]
  exact (hkw _ hmem) this

private def varName (type : Python.ValidName) (id : ℕ) : Python.ValidName :=
  let suffix := type.val ++ "_" ++ id.repr
  let result := "e_" ++ suffix
  ⟨result, by
    refine ⟨not_reserved_e_suffix suffix, ?_⟩
    have hchars : result.toList =
        ['e', '_'] ++ type.val.toList ++ ['_'] ++ id.repr.toList := by
      simp [result, suffix, String.toList_append, List.append_assoc]
    have hne : result.toList ≠ [] := by simp [hchars]
    refine ⟨hne, Or.inr ?_, ?_⟩
    · simp [hchars]
    · intro i
      let c := result.toList[i]
      change c = '_' ∨ c.isAlpha = true ∨ c.isDigit = true
      have hmem : c ∈ result.toList := List.get_mem _ i
      simp only [hchars, List.mem_append, List.mem_cons, List.not_mem_nil, or_false]
        at hmem
      rcases hmem with (((he | hu) | ht) | hu) | hd
      · rw [he]
        exact Or.inr (Or.inl (by decide))
      · exact Or.inl hu
      · obtain ⟨j, hj⟩ := List.mem_iff_get.mp ht
        obtain ⟨_, _, htype⟩ := type.proof.2
        rw [← hj]
        exact htype j
      · exact Or.inl hu
      · refine Or.inr (Or.inr ?_)
        rw [Nat.repr_eq_ofList_toDigits, String.toList_ofList] at hd
        exact Nat.isDigit_of_mem_toDigits (by decide) (by decide) hd⟩

def Python.boolVarName (id : Nat) : Python.ValidName :=
  varName (Python.ValidName.of "bool") id

def Python.intVarName (id : Nat) : Python.ValidName :=
  varName (Python.ValidName.of "int") id

def BoolVar.name (v : BoolVar) : Python.ValidName :=
  Python.boolVarName v.id

def IntVar.name (v : IntVar) : Python.ValidName :=
  Python.intVarName v.id

def FixedSizeIntervalVar.name (v : FixedSizeIntervalVar) : Python.ValidName :=
  varName (Python.ValidName.of "fixedInterval") v.id

def BoolLit.toPythonExpr (b : BoolLit) : Python.Expr :=
  match b with
  | .var v => .id v.name
  | .neg v => .bitwiseNot (.id v.name)

def IntVar.toPythonExpr (var : IntVar) : Python.Expr :=
  .id var.name

def FixedSizeIntervalVar.toPythonExpr (var : FixedSizeIntervalVar) : Python.Expr :=
  .id var.name

def LinearExpr.Raw.toPythonExpr : LinearExpr.Raw → Python.Expr
  | .fromVar value => value.toPythonExpr
  | .fromConst value => .lit (.int value.val)
  | .fromNeg a => .neg a.toPythonExpr
  | .fromMulConst a value =>
    .mul (.lit (.int value.val)) a.toPythonExpr
  | .fromAdd a b => .add a.toPythonExpr b.toPythonExpr
  | .fromSub a b => .sub a.toPythonExpr b.toPythonExpr

def LinearExpr.toPythonExpr (e : LinearExpr) : Python.Expr :=
  e.raw.toPythonExpr

def BoundedLinearExpr.toPythonExpr (expr : BoundedLinearExpr) : Python.Expr :=
  let left := expr.left.raw.toPythonExpr
  let right := expr.right.raw.toPythonExpr
  match expr.rel with
    | .eq => .eq left right
    | .neq => .neq left right
    | .gt => .gt left right
    | .gte => .gte left right
    | .lt => .lt left right
    | .lte => .lte left right

end CpsatSolver
