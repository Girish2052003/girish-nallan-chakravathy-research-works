import Mixed

namespace Chord.Validation
variable {G : Type} [AddGroup G] [DecidableEq G] {qs : List ℕ}

theorem visit_once (n : ℕ) (qs : List ℕ) (y : G) :
    (visit n qs y).Sublist qs.reverse := by
  induction n generalizing qs y with
  | zero => simp [visit]
  | succ n ih =>
    rw [visit]
    split
    · simp
    split
    next small =>
      have : qs.reverse = qs := by
        cases qs with
        | nil => rfl
        | cons a t =>
          have : t = [] := List.eq_nil_of_length_eq_zero (by rw [List.length_cons] at small; omega)
          subst t; rfl
      rw [this]
    · let l := qs.take (qs.length/2)
      let r := qs.drop (qs.length/2)
      have eq : l ++ r = qs := List.take_append_drop _ _
      have h := (ih r (l.prod • y)).append (ih l (r.prod • y))
      rw [←List.reverse_append,eq] at h
      exact h

theorem one_step (nd : qs.Nodup) (s : ℕ → Bool) (x : G) :
    (covered qs s ++ walk qs s x).Perm (covered qs (record qs s x)) := by
  have nr : (missing qs s).Nodup := nd.filter _
  have nw : (walk qs s x).Nodup :=
    List.Nodup.sublist (visit_once _ _ _) (List.nodup_reverse.mpr nr)
  have both : (covered qs s ++ walk qs s x).Nodup := by
    refine List.nodup_append.mpr ⟨nd.filter _, nw, List.disjoint_left.mpr ?_⟩
    intro q h k
    have a := (List.mem_filter.mp h).2
    have b := ((walk_exact nd s x q).mp k).2.1
    exact Bool.noConfusion (a.symm.trans b)
  apply (List.perm_ext_iff_of_nodup both (nd.filter _)).mpr
  intro q
  simp only [covered,List.mem_append,List.mem_filter,record,Bool.or_eq_true,decide_eq_true_eq]
  have sub : q ∈ walk qs s x → q ∈ qs := fun h => ((walk_exact nd s x q).mp h).1
  tauto

def events (qs : List ℕ) (s : ℕ → Bool) : List G → List ℕ
  | [] => []
  | x :: xs => walk qs s x ++ events qs (record qs s x) xs

theorem events_perm (nd : qs.Nodup) (s : ℕ → Bool) (xs : List G) :
    (covered qs s ++ events qs s xs).Perm (covered qs (scan qs s xs)) := by
  induction xs generalizing s with
  | nil => simp [events,scan]
  | cons x xs ih =>
    rw [events,←List.append_assoc,scan]
    exact ((one_step nd s x).append_right _).trans (ih _)

theorem final_perm (nd : qs.Nodup) (xs : List G) :
    (events qs (fun _ => false) xs).Perm (covered qs (scan qs (fun _ => false) xs)) := by
  simpa [covered] using events_perm nd (fun _ => false) xs

#print axioms visit_once
#print axioms one_step
#print axioms events_perm
#print axioms final_perm
end Chord.Validation
