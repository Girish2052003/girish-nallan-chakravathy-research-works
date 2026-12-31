import Stability

/-! Byte-store semantics for the stack-resident context. The same
layout combines fixed writes, spills, helper regions and the checked
variable-width windows. -/
namespace Chord.C90.Trace.Reads

def little (s : Store) (start : Nat) : Nat → Nat
  | 0 => 0
  | n+1 => s start % 256 + 256 * little s (start+1) n

theorem little_low (s : Store) (i n : Nat) :
    little s i (n+1) % 256 = s i % 256 := by
  rw [little,Nat.add_mul_mod_self_left,Nat.mod_mod]

theorem little_next (s : Store) (i n : Nat) :
    little s i (n+1) / 256 = little s (i+1) n := by
  rw [little,Nat.add_mul_div_left _ _ (by decide),Nat.div_eq_of_lt (by omega),Nat.zero_add]

theorem little_mod {n w : Nat} (fits : w ≤ n) (s : Store) (i : Nat) :
    little s i n % 256^w = little s i w := by
  induction w generalizing n i with
  | zero => simp [little,Nat.mod_one]
  | succ w ih =>
    cases n with
    | zero => omega
    | succ n =>
      rw [Nat.pow_succ,Nat.mul_comm _ 256,Nat.mod_mul,little_low,little_next,
          ih (by omega),little]

theorem little_div {n off : Nat} (fits : off ≤ n) (s : Store) (i : Nat) :
    little s i n / 256^off = little s (i+off) (n-off) := by
  induction off generalizing n i with
  | zero => simp
  | succ off ih =>
    cases n with
    | zero => omega
    | succ n =>
      rw [Nat.pow_succ,Nat.mul_comm _ 256,← Nat.div_div_eq_div_mul,little_next,
          ih (by omega),show i+1+off=i+off.succ by omega,Nat.succ_sub_succ_eq_sub]

theorem read_part {n off w : Nat} (fits : off+w ≤ n) (s : Store) (i : Nat) :
    extract (little s i n) off w = little s (i+off) w := by
  rw [extract,little_div (by omega : off ≤ n),little_mod (by omega)]

def applyStores (ws : List (Span × Store)) (s : Store) :=
  ws.foldl (fun x a => putRange a.1 a.2 x) s

theorem read_preserved {f : Layout} (pass : ProtectedLayout f)
    {c : Fixed} (slot : c ∈ f.cells) {stores : List (Span × Store)}
    (valid : ∀ a ∈ stores, allowedWrite f c a.1) (s : Store)
    {start n : Nat} (lo : c.slot.lo ≤ start) (hi : start+n ≤ c.slot.hi) :
    little (applyStores stores s) start n = little s start n := by
  induction n generalizing start with
  | zero => rfl
  | succ n ih =>
    have preserved : applyStores stores s start = s start :=
      pass c slot stores valid s start ⟨lo, by omega⟩
    simp only [little]
    rw [preserved,ih (start:=start+1) (by omega) (by omega)]

def matchesRead (base : Nat) (r : Fetch) (c : Cell) :=
  decide (r.first = base+c.start ∧ r.last = r.first ∧ r.width = c.width)

def links (f : Layout) (rows : List Fetch) (images : List Image) (d : Directory) :=
  match rows[d.index]? with
  | none => false
  | some r =>
    decide (r.pc = d.pc) &&
    images.all (fun a => (fields a.cfg).any (matchesRead f.zone.lo r))

def ReadsHeader (f : Layout) (rows : List Fetch) (images : List Image)
    (dir : List Directory) : Prop :=
  ∀ d ∈ dir, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ a ∈ images, ∃ c ∈ fields a.cfg, matchesRead f.zone.lo r c = true ∧
  ∀ s : Store, little s f.zone.lo 576 = a.header →
  ∀ ws : List (Span × Store),
    (∀ v ∈ ws, allowedWrite f ⟨f.zone,0⟩ v.1) →
    little (applyStores ws s) r.first r.width = c.value

/-- All named context loads yield the recorded fields over arbitrary
permitted stack-write sequences since successful initialization. -/
theorem header_reads {f : Layout} {rows : List Fetch}
    {images : List Image} {dir : List Directory}
    (pass : ProtectedLayout f) (data : PublicMetadata images)
    (zone : (⟨f.zone,0⟩ : Fixed) ∈ f.cells ∧ f.zone.lo+576 ≤ f.zone.hi)
    (pairs : dir.all (links f rows images) = true) :
    ReadsHeader f rows images dir := by
  intro d mem
  have ref := List.all_eq_true.mp pairs d mem
  unfold links at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true,List.any_eq_true] at ref
    refine ⟨r,rfl,ref.1,?_⟩
    intro a chosen
    obtain ⟨c,field,points⟩ := ref.2 a chosen
    refine ⟨c,field,points,?_⟩
    intro s initialized ws valid
    have length : c.start+c.width ≤ 576 := by
      simp only [fields,List.mem_cons,List.not_mem_nil,or_false] at field
      rcases field with rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl <;> simp
    have kept := read_preserved pass zone.1 valid s (Nat.le_refl f.zone.lo) zone.2
    have base := data.2 a chosen
    have cell := base.2.1 c field a.header (Nat.mod_eq_of_lt base.1)
    simp only [matchesRead,decide_eq_true_eq] at points
    rw [points.1,points.2.2,← read_part length,kept,initialized,cell]

#print axioms little_low
#print axioms little_next
#print axioms little_mod
#print axioms little_div
#print axioms read_part
#print axioms read_preserved
#print axioms header_reads
end Chord.C90.Trace.Reads
