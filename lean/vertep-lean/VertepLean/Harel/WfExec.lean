import VertepLean.Harel.Bridge

/-!
# Executable content (task 2.2)

hareL4's `Action.okList` of the translation of a block, from Vertep's `BlockOk` and the rules
hareL4 adds (R8): no empty event in `<raise>`, a non-empty `<if>`, and extensions that are
foreign and well formed.
-/

namespace Vertep

open Harel.Core

/-- An extension whose translation hareL4 accepts (change `hareL4-rebase`, R8). -/
def ExtOk (x : Extension) : Prop := (Bridge.extension x).wf = true

mutual
/-- The rules of one executable content element that hareL4 adds. -/
def ExecR8 : Exec → Prop
  | .mk k xs => ExecKindR8 k xs
/-- The rules of one kind of executable content element that hareL4 adds. -/
def ExecKindR8 : ExecKind → List Extension → Prop
  | .raise e, _ => e ≠ ""
  | .send _, xs => ∀ x ∈ xs, ExtOk x
  | .if_ bs, _ => bs ≠ [] ∧ BranchesR8 bs
  | .foreach _ _ _ body, _ => BlockR8 body
  | .extension x, _ => ExtOk x
  | .cancel _ _, _ => True
  | .log _ _, _ => True
  | .assign _ _ _, _ => True
  | .script _, _ => True
/-- The rules of a block that hareL4 adds. -/
def BlockR8 : List Exec → Prop
  | [] => True
  | e :: es => ExecR8 e ∧ BlockR8 es
/-- The rules of the branches of an `<if>` that hareL4 adds. -/
def BranchesR8 : List (Option Expr × List Exec) → Prop
  | [] => True
  | (_, b) :: bs => BlockR8 b ∧ BranchesR8 bs
end

namespace Bridge

variable {lang : String}

theorem elseLast_branches : ∀ bs : List (Option Expr × List Exec),
    (∀ b ∈ bs.dropLast, b.1.isSome) → Clause.elseLast (branches (lang := lang) bs) = true
  | [], _ => by simp [branches, Clause.elseLast]
  | [_], _ => by simp [branches, Clause.elseLast]
  | (g, b) :: (g', b') :: rest, h => by
    have h1 : g.isSome := h (g, b) (by simp [List.dropLast])
    have ih := elseLast_branches ((g', b') :: rest) (fun x hx => h x (by
      simp only [List.dropLast, List.mem_cons]; exact Or.inr hx))
    simp only [branches] at ih ⊢
    simp only [Clause.elseLast, Bool.and_eq_true]
    exact ⟨h1, ih⟩

mutual
theorem exec_ok : ∀ e : Exec, ExecOk e → ExecR8 e → Action.ok (exec (lang := lang) e) = true
  | .mk k xs, h1, h2 => by
    simp only [ExecOk] at h1
    simp only [ExecR8] at h2
    cases k with
    | raise e => simp_all [exec, execKind, Action.ok, ExecKindR8]
    | send s =>
      simp only [ExecKindR8] at h2
      simp only [exec, execKind, Action.ok, send]
      simp only [Bool.and_eq_true, List.all_map, List.all_eq_true]
      exact ⟨fun x hx => h2 x hx, fun p _ => rfl⟩
    | cancel a b => simp [exec, execKind, Action.ok]
    | log l e => simp [exec, execKind, Action.ok]
    | assign l e c => simp [exec, execKind, Action.ok]
    | script s => simp [exec, execKind, Action.ok]
    | if_ bs =>
      simp only [ExecKindOk, ExecKindR8] at h1 h2
      obtain ⟨hd, hh, hb⟩ := h1
      obtain ⟨hne, hr⟩ := h2
      have hcl := branches_ok bs hb hr
      have hel := elseLast_branches (lang := lang) bs hd
      simp only [exec, execKind, Action.ok, Bool.and_eq_true]
      refine ⟨⟨hcl, hel⟩, ?_⟩
      cases bs with
      | nil => exact absurd rfl hne
      | cons b rest =>
        obtain ⟨g, bd⟩ := b
        simp only [branches]
        exact hh (g, bd) rfl
    | foreach a item idx body =>
      simp only [ExecKindOk, ExecKindR8] at h1 h2
      simp only [exec, execKind, Action.ok]
      exact block_ok body h1.2 h2
    | extension x =>
      simp only [ExecKindR8] at h2
      simpa [exec, execKind, Action.ok, ExtOk] using h2
theorem block_ok : ∀ b : List Exec, BlockOk b → BlockR8 b →
    Action.okList (block (lang := lang) b) = true
  | [], _, _ => by simp [block, Action.okList]
  | e :: es, h1, h2 => by
    simp only [BlockOk] at h1
    simp only [BlockR8] at h2
    have ih := block_ok es h1.2 h2.2
    have he := exec_ok e h1.1 h2.1
    cases e with
    | mk k xs =>
      cases k with
      | script s =>
        obtain ⟨src, body⟩ := s
        cases body with
        | none => simpa [block] using ih
        | some b => simp [block, Action.okList, he, ih]
      | _ => simp [block, Action.okList, he, ih]
theorem branches_ok : ∀ bs : List (Option Expr × List Exec), BranchesOk bs → BranchesR8 bs →
    Clause.okList (branches (lang := lang) bs) = true
  | [], _, _ => by simp [branches, Clause.okList]
  | (g, b) :: bs, h1, h2 => by
    simp only [BranchesOk] at h1
    simp only [BranchesR8] at h2
    simp [branches, Clause.okList, block_ok b h1.1 h2.1, branches_ok bs h1.2 h2.2]
end

end Bridge

end Vertep
