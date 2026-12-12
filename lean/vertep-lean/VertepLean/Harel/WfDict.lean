import VertepLean.Harel.Bridge

/-!
# The bridge's flattening (task 2.2, layer 0)

The translation keeps the shape of the state tree, so hareL4's flattened node list of the
translated chart lists the translations of Vertep's `allStates`, in the same order.
-/

namespace Vertep.Bridge

open Harel.Core

variable {lang : String}

theorem state_id (s : Vertep.State) : (state (lang := lang) s).id = s.id := by cases s; rfl

mutual
theorem size_state : ∀ s : Vertep.State, (state (lang := lang) s).size = s.flatten.length
  | .mk _ _ _ _ _ cs .. => by
    simp only [state, Harel.Core.State.size, Vertep.State.flatten, List.length_cons,
      size_states cs]; omega
theorem size_states : ∀ cs : List Vertep.State,
    Harel.Core.State.sizeList (states (lang := lang) cs) = (Vertep.State.flattenList cs).length
  | [] => by simp [states, Harel.Core.State.sizeList, Vertep.State.flattenList]
  | c :: cs => by
    simp only [states, Harel.Core.State.sizeList, Vertep.State.flattenList, List.length_append,
      size_state c, size_states cs]
end

mutual
theorem preorder_state : ∀ s : Vertep.State,
    (state (lang := lang) s).preorder = s.flatten.map (state (lang := lang))
  | .mk _ _ _ _ _ cs .. => by
    simp only [state, Harel.Core.State.preorder, Vertep.State.flatten, List.map_cons,
      preorder_states cs]
theorem preorder_states : ∀ cs : List Vertep.State,
    Harel.Core.State.preorderList (states (lang := lang) cs) =
      (Vertep.State.flattenList cs).map (state (lang := lang))
  | [] => by simp [states, Harel.Core.State.preorderList, Vertep.State.flattenList]
  | c :: cs => by
    simp only [states, Harel.Core.State.preorderList, Vertep.State.flattenList, List.map_append,
      preorder_state c, preorder_states cs]
end

/-! ## The flattened nodes -/

end Vertep.Bridge

namespace Vertep.Chart

open Harel.Core Vertep.Bridge

/-- The flattened nodes of the translation without the root: one per state of `allStates`. -/
def nodesF (c : Vertep.Chart) : List (Node (Dm c)) :=
  flatList (some 0) 1 1 (Bridge.states (lang := c.datamodel) c.states)

theorem nodes_eq (c : Vertep.Chart) :
    c.toHarel.nodes = ⟨c.toHarel.root, none, 1 + State.sizeList (Bridge.states (lang := c.datamodel) c.states), 0⟩ ::
      c.nodesF := rfl

theorem nodes_tail (c : Vertep.Chart) : c.toHarel.nodes.tail = c.nodesF := rfl

theorem nodesF_states (c : Vertep.Chart) :
    c.nodesF.map Node.state = c.allStates.map (Bridge.state (lang := c.datamodel)) := by
  unfold nodesF Vertep.Chart.allStates
  rw [flatList_states, preorder_states]

theorem nodesF_length (c : Vertep.Chart) : c.nodesF.length = c.allStates.length := by
  have := congrArg List.length (nodesF_states c)
  simpa using this

theorem nodesF_ids (c : Vertep.Chart) : c.nodesF.map (·.state.id) = c.ids := by
  have := congrArg (List.map (fun s : Harel.Core.State (Dm c) => s.id)) (nodesF_states c)
  simp only [List.map_map] at this
  unfold Vertep.Chart.ids
  rw [← List.map_map] at *
  simpa [Function.comp_def, state_id] using this

end Vertep.Chart
