import Header

/-! Reverse preservation for initialization reads. If all later
writes up to the final snapshot preserve a field, earlier reads
select the corresponding bytes of that field's final value. -/
namespace Chord.C90.Trace.Reads

structure Selection where
  index : Nat
  pc : Nat

def inZone (f : Layout) (rows : List Fetch) (d : Selection) :=
  match rows[d.index]? with
  | none => false
  | some r =>
    decide (r.pc = d.pc ∧ f.zone.lo ≤ r.first ∧
            r.last + r.width ≤ f.zone.hi ∧ 0 < r.width)

def Settled (f : Layout) (rows : List Fetch) (dir : List Selection)
    (images : List Image) (value : Image → Nat) :=
  ∀ d ∈ dir, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ a ∈ images, ∀ off, r.first ≤ off → off ≤ r.last →
  ∀ s : Store, ∀ ws : List (Span × Store),
    (∀ v ∈ ws, allowedWrite f ⟨f.zone,0⟩ v.1) →
    little (applyStores ws s) f.zone.lo (f.zone.hi - f.zone.lo) = value a →
    little s off r.width = extract (value a) (off-f.zone.lo) r.width

theorem settled {f : Layout} {rows : List Fetch} {dir : List Selection}
    (pass : ProtectedLayout f)
    (zone : (⟨f.zone,0⟩ : Fixed) ∈ f.cells)
    (bound : dir.all (inZone f rows) = true)
    (images : List Image) (value : Image → Nat) :
    Settled f rows dir images value := by
  intro d mem
  have ref := List.all_eq_true.mp bound d mem
  unfold inZone at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,decide_eq_true_eq] at ref
    refine ⟨r,rfl,ref.1,?_⟩
    intro a chosen off lo hi s ws ok post
    have fits : off-f.zone.lo + r.width ≤ f.zone.hi - f.zone.lo := by omega
    have kept := read_preserved pass zone ok s (Nat.le_refl f.zone.lo)
      (n:=f.zone.hi-f.zone.lo) (by change f.zone.lo + (f.zone.hi-f.zone.lo) ≤ f.zone.hi; omega)
    rw [kept] at post
    rw [← post,read_part fits,show f.zone.lo+(off-f.zone.lo)=off by omega]

#print axioms settled
end Chord.C90.Trace.Reads
