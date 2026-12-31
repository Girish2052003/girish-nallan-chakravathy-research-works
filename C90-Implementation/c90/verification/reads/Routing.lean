import Header

/-! Context propagation along direct internal calls. Frame addresses
are entry-relative as in the header checks. An entry edge uses a
stack coordinate and a helper edge uses its first argument. -/
namespace Chord.C90.Trace.Reads

structure Send where
  src : Nat
  pc : Nat
  dst : Nat
  stack : Bool
  position : Nat

abbrev Roots := Nat → Option Nat

def sendsContext (roots : Roots) (e : Send) : Bool :=
  decide (roots e.dst = none ∧
    (if e.stack then roots e.src = some e.position
     else roots e.src = none ∧ e.position = 0))

/-- The modeled address in a callee is computed from what its caller
actually passes. Self-recursion and tail transfers use the same rule. -/
inductive Arrives (edges : List Send) (entry start : Nat) : Nat → Nat → Prop where
  | begin : Arrives edges entry start entry start
  | next {e : Send} {pos : Nat} (pre : Arrives edges entry start e.src pos)
      (step : e ∈ edges) :
      Arrives edges entry start e.dst (if e.stack then e.position else pos+e.position)

def Routed (roots : Roots) (edges : List Send) :=
  ∀ entry start, roots entry = some start →
  ∀ fn pos, Arrives edges entry start fn pos →
    pos = start ∧ (fn = entry ∨ roots fn = none)

theorem propagate {roots : Roots} {edges : List Send}
    (pass : edges.all (sendsContext roots) = true) : Routed roots edges := by
  intro entry start top fn pos run
  induction run with
  | begin => exact ⟨rfl, Or.inl rfl⟩
  | @next e pos pre step ih =>
    have h := List.all_eq_true.mp pass e step
    simp only [sendsContext,decide_eq_true_eq] at h
    refine ⟨?_,Or.inr h.1⟩
    have arg := h.2
    split
    next stk =>
      rw [if_pos stk] at arg
      rcases ih.2 with he | unknown
      · rw [he,top] at arg
        exact (Option.some.inj arg).symm
      · rw [unknown] at arg
        contradiction
    next stk =>
      rw [if_neg stk] at arg
      rw [arg.2,ih.1,Nat.add_zero]

structure Consumer where
  id : Nat
  rows : List Fetch
  dir : List Directory

def checkedItem (images : List Image) (body : Consumer) (d : Directory) :=
  match body.rows[d.index]? with
  | none => false
  | some r =>
    decide (r.pc = d.pc ∧ r.region.lo = 0) &&
    match d.source with
    | .metadata => images.all (fun a => (fields a.cfg).any (matchesRead 0 r))
    | .degree => decide (r.width = 4 ∧ 4 ≤ r.first ∧ r.last + r.width ≤ 528)
    | .rotation => false

def checkedBody (images : List Image) (b : Consumer) :=
  b.dir.all (checkedItem images b)

/-- A degree-table offset must correspond to an active element of
this profile, in addition to belonging to the recorded byte span. -/
def issued (d : Directory) (r : Fetch) (a : Image) (off : Nat) : Prop :=
  r.first ≤ off ∧ off ≤ r.last ∧
  (d.source = .degree → ∃ j, j < a.cfg.factors.length ∧ off = 4 + 4*j)

def expected (a : Image) (src : Origin) (c : Cell) :=
  match src with
  | .metadata => c ∈ fields a.cfg
  | .degree => c ∈ words 4 a.cfg.factors
  | .rotation => False

def Resolved (images : List Image) (body : Consumer) :=
  ∀ d ∈ body.dir, ∃ r, body.rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ a ∈ images, ∀ off, issued d r a off →
    ∃ c, expected a d.source c ∧ c.start = off ∧ c.width = r.width ∧
      c.start+c.width ≤ 576 ∧ extract a.header c.start c.width = c.value

theorem resolve {images : List Image} {body : Consumer} (pub : PublicMetadata images)
    (pass : checkedBody images body = true) : Resolved images body := by
  intro d mem
  have ref := List.all_eq_true.mp pass d mem
  unfold checkedItem at ref
  cases h : body.rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,Bool.and_eq_true,decide_eq_true_eq] at ref
    refine ⟨r,rfl,ref.1.1,?_⟩
    intro a chosen off useAt
    have base := pub.2 a chosen
    have size := Nat.mod_eq_of_lt base.1
    have claim := ref.2
    cases t : d.source with
    | rotation => simp [t] at claim
    | metadata =>
      simp only [t,List.all_eq_true,List.any_eq_true] at claim
      obtain ⟨c,field,points⟩ := claim a chosen
      simp only [matchesRead,decide_eq_true_eq,Nat.zero_add] at points
      have fits : c.start+c.width ≤ 576 := by
        simp only [fields,List.mem_cons,List.not_mem_nil,or_false] at field
        rcases field with rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl <;> simp
      obtain ⟨lo,hi,_⟩ := useAt
      exact ⟨c,field,by omega,points.2.2.symm,fits,base.2.1 c field a.header size⟩
    | degree =>
      simp only [t,decide_eq_true_eq] at claim
      obtain ⟨j,bound,eq⟩ := useAt.2.2 t
      have last := useAt.2.1
      refine ⟨_,word_member 4 j bound,eq.symm,claim.1.symm,?_,base.2.2 _ size j bound⟩
      simp only
      omega

def ConsumersChecked (images : List Image) (bodies : List Consumer) :=
  ∀ b ∈ bodies, Resolved images b

theorem check_consumers {images : List Image} {bodies : List Consumer}
    (pub : PublicMetadata images) (pass : bodies.all (checkedBody images) = true) :
    ConsumersChecked images bodies :=
  fun _ mem => resolve pub (List.all_eq_true.mp pass _ mem)

def ViaCalls (edges : List Send) (entry : Nat) (f : Layout)
    (images : List Image) (bodies : List Consumer) :=
  ∀ b ∈ bodies, ∀ pos, Arrives edges entry f.zone.lo b.id pos →
  ∀ d ∈ b.dir, ∃ r, b.rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ a ∈ images, ∀ off, issued d r a off →
    ∃ c, expected a d.source c ∧ c.start = off ∧ c.width = r.width ∧
      ∀ s : Store, little s f.zone.lo 576 = a.header →
      ∀ ws : List (Span × Store), (∀ v ∈ ws, allowedWrite f ⟨f.zone,0⟩ v.1) →
        little (applyStores ws s) (pos+off) r.width = c.value

/-- All recorded argument paths from a given public entry point.
The byte memory may change on any number of permitted writes. -/
theorem forwarded {edges : List Send} {entry : Nat} {f : Layout}
    {images : List Image} {bodies : List Consumer} {roots : Roots}
    (routing : Routed roots edges)
    (root : roots entry = some f.zone.lo)
    (pass : ProtectedLayout f)
    (zone : (⟨f.zone,0⟩ : Fixed) ∈ f.cells ∧ f.zone.lo+576 ≤ f.zone.hi)
    (data : ConsumersChecked images bodies) :
    ViaCalls edges entry f images bodies := by
  intro b mem pos reach d hd
  have location := (routing entry _ root _ _ reach).1
  obtain ⟨r,row,pc,get⟩ := data b mem d hd
  refine ⟨r,row,pc,?_⟩
  intro a chosen off inRange
  obtain ⟨c,correct,start,width,hfits,decode⟩ := get a chosen off inRange
  refine ⟨c,correct,start,width,?_⟩
  intro s init ws valid
  have kept := read_preserved pass zone.1 valid s (Nat.le_refl f.zone.lo) zone.2
  rw [location,← start,← width,← read_part hfits,kept,init,decode]

#print axioms propagate
#print axioms resolve
#print axioms check_consumers
#print axioms forwarded

end Chord.C90.Trace.Reads
