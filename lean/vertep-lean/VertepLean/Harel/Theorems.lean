import VertepLean.Harel.WfMain
import Harel.Core
import Harel.Tape

/-!
# The step theorems through hareL4

Vertep's step determinism, transition selection and declared-location theorems, restated for
the chart's hareL4 translation (change `hareL4-rebase`, task 3.1b, design R1). A well-formed
chart with the R8 rules has a translation (`toWFChart_ok`); its steps are hareL4's, so the
theorems are hareL4's, stated on the translated chart `w` (any `w` with `c.toWFChart = .ok w`).
-/

namespace Vertep.Bridge

open Harel.Core

variable {c : Vertep.Chart} {w : WFChart (Dm c)}

/-- **Step determinism.** A macrostep of the translated chart from a snapshot and an event
reaches at most one snapshot and effect list. -/
-- @tg: implements:: [[openspec:formal-model#Step Determinism Theorem]]
theorem step_deterministic (_hw : c.toWFChart = .ok w) (s : Snapshot (Dm c) w.n)
    (e : Event (Dm c).Val) (s₁ s₂ : Snapshot (Dm c) w.n) (f₁ f₂ : List (Effect (Dm c).Val))
    (h₁ : Spec.Macrostep variant w s e s₁ f₁) (h₂ : Spec.Macrostep variant w s e s₂ f₂) :
    s₁ = s₂ ∧ f₁ = f₂ :=
  Spec.macrostep_deterministic variant w s e s₁ s₂ f₁ f₂ h₁ h₂

/-- **Start determinism.** -/
-- @tg: implements:: [[openspec:formal-model#Step Determinism Theorem]]
theorem start_deterministic (_hw : c.toWFChart = .ok w) (s₁ s₂ : Snapshot (Dm c) w.n)
    (f₁ f₂ : List (Effect (Dm c).Val)) (h₁ : Spec.Start variant w s₁ f₁)
    (h₂ : Spec.Start variant w s₂ f₂) : s₁ = s₂ ∧ f₁ = f₂ :=
  Spec.start_deterministic variant w s₁ s₂ f₁ f₂ h₁ h₂

/-- **Transition selection.** The transitions a microstep selects are enabled (each matches the
event and belongs to the chain of an active atomic state), have pairwise disjoint exit sets, and
form the optimal set for the variant's priority. -/
-- @tg: implements:: [[openspec:formal-model#Transition Selection Theorem]]
theorem transition_selection (_hw : c.toWFChart = .ok w) (m : Mach (Dm c) w.n)
    (ev : Option String) (cands : List (TId w.n)) (S : TId w.n → Bool) (m' : Mach (Dm c) w.n)
    (h : Interp.select variant w m ev = (cands, S, m')) :
    (∀ t, S t = true → t ∈ cands ∧ ∃ a, m.snap.config.mem a = true ∧ w.isAtomic a = true ∧
      ∃ tr, (t, tr) ∈ w.chain a ∧ tr.matches ev = true) ∧
    (∀ t u, S t = true → S u = true → t ≠ u → ∀ s : Fin w.n,
      ¬ ((w.exitSet m.snap.config m.snap.history t).mem s = true ∧
        (w.exitSet m.snap.config m.snap.history u).mem s = true)) ∧
    Spec.Optimal variant w m.snap.config m.snap.history cands S :=
  ⟨fun t ht => Interp.select_enabled variant w m ev cands S m' h t ht,
   fun t u ht hu hne s => Interp.select_conflictFree variant w m ev cands S m' h t u ht hu hne s,
   Interp.select_optimal variant w m ev cands S m' h⟩

/-- **Declared locations.** The `<data>` declarations a start or a microstep issues name the
chart's `<data>` items. -/
-- @tg: implements:: [[openspec:formal-model#Type Soundness Statement]]
theorem requests_declared (_hw : c.toWFChart = .ok w) :
    (∀ cfg d, Instr.declare cfg d ∈ startInstrs w →
      ∃ s, ∃ d' ∈ (w.state s).data, d'.id = d.id) ∧
    (∀ (m₁ : Mach (Dm c) w.n) cfg d, Instr.declare cfg d ∈ startEntryInstrs variant w m₁ →
      w.1.binding = .late ∧ ∃ s, m₁.snap.entered.mem s = false ∧ d ∈ (w.state s).data) ∧
    (∀ (s : Snapshot (Dm c) w.n) cands S cfg d,
      Instr.declare cfg d ∈ (mkPlan variant w s cands S).instrs →
      w.1.binding = .late ∧ ∃ st, s.entered.mem st = false ∧ d ∈ (w.state st).data) :=
  Spec.requests_declared variant w

end Vertep.Bridge
