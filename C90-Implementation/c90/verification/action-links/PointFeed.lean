import PointWrite
import PadBridge
import Sponge

/-! Instantiate the arbitrary digest source with the C-style sponge.
    Then reconstruct every plan independently, using only coefficients,
    natural-number fields, the 64-bit sponge and projective operations. -/
namespace Chord.ActionLinks.Framing
open Chord.Abscissa.Array Chord.C90.ZWords Chord.C90.Schedule
open Chord.C90.Keccak (shakeC shake64 Octet)
open ChordWire (encode)
variable {h bits : ℕ} {c : FieldCtx h} {qs : List ℕ}
variable {xs : Digits} {a : R h} {Γ : Type} [AddCommGroup Γ]
variable {st : State Γ qs.length}

def label : ChordWire.Bytes :=
  [67,104,111,114,100,47,112,97,105,114,47,118,49,0]

def wire (c : FieldCtx h) (bits profile i : ℕ) (xs : Digits) :=
  label ++ halfword profile ++ emit (width c/8) (normal c xs) ((bits+7)/8) 0 ++ halfword i

def specification (bits profile i : ℕ) (a : R h) :=
  label ++ encode 2 profile ++ encode ((bits+7)/8) a.val ++ encode 2 i

theorem wire_exact (shape : Shape c bits) (profile i : ℕ) (ra : Represents c xs a) :
    wire c bits profile i xs = specification bits profile i a := by
  simp only [wire,specification,halfword_exact,write_exact (normal_exact ra) shape]

theorem wire_length (shape : Shape c bits) (profile i : ℕ) (ra : Represents c xs a) :
    (wire c bits profile i xs).length = 18+(bits+7)/8 := by
  rw [wire_exact shape profile i ra]
  simp only [specification,List.length_append,ChordWire.length_encode,
    show label.length = 14 by rfl]
  omega

theorem frame_capacity (shape : Shape c bits) (limit : bits ≤ 1030)
    (profile i : ℕ) (ra : Represents c xs a) :
    (bits+7)/8 ≤ 129 ∧ (wire c bits profile i xs).length ≤ 147 := by
  rw [wire_length shape profile i ra]
  omega

theorem profile_exact (profile : Fin 65536) :
    ChordWire.decode (halfword profile.val) = profile.val := by
  rw [halfword_exact]
  exact ChordWire.decode_encode _ _ profile.isLt

theorem coefficient_exact (shape : Shape c bits) (ra : Represents c xs a) :
    ChordWire.decode (emit (width c/8) (normal c xs) ((bits+7)/8) 0) = a.val := by
  rw [write_exact (normal_exact ra) shape]
  apply ChordWire.decode_encode
  obtain ⟨j,e,_,bound⟩ := shape.1
  rw [Bytes.grouped]
  exact lt_of_lt_of_le ((ZMod.val_lt a).trans bound)
    (Nat.pow_le_pow_right (by decide : 0<2) (by omega))

theorem step_exact (n i : ℕ) (bound : i < (schedule n).length) :
    ChordWire.decode (halfword i) = i := by
  rw [halfword_exact,ChordWire.decode_encode]
  have limit := step_bound n
  omega

def digest (bits : ℕ) (out : List Octet) (length : out.length = (bits+7)/8) :
    Digest bits :=
  ⟨out.map BitVec.toNat,by rw [List.length_map,length],by
    intro b mem
    obtain ⟨v,_,rfl⟩ := List.mem_map.mp mem
    exact v.isLt⟩

def bytes (c : FieldCtx h) (profile bits : ℕ) : Feed bits :=
  fun i xs =>
    let bs := C90.Keccak.input (wire c bits profile i xs)
    digest bits (shakeC bs ((bits+7)/8)) (C90.Keccak.shake_length _ _)

def reference (bits profile i : ℕ) (a : R h) : Digest bits :=
  let bs := C90.Keccak.input (specification bits profile i a)
  digest bits (shake64 bs ((bits+7)/8)) (by
    rw [← C90.Keccak.all_messages,C90.Keccak.shake_length])

theorem feed_exact (shape : Shape c bits) (profile i : ℕ) (ra : Represents c xs a) :
    bytes c profile bits i xs = reference bits profile i a := by
  unfold bytes reference
  simp only [wire_exact shape profile i ra,C90.Keccak.all_messages]

theorem ch_param_exact (ctx : Context c qs bits) (profile i : ℕ) (ra : Represents c xs a) :
    Represents c (parameter c qs (bytes c profile bits i xs).bytes)
      (Carriers.param (2*h+1) bits (reference bits profile i a).raw) := by
  rw [feed_exact ctx.shape profile i ra]
  exact param_exact ctx.ulong ctx.fac ctx.shape ctx.profile _

def pureBits (h : ℕ) :=
  let v := 2*h+1-2
  Abscissa.Words.descending (Abscissa.Words.digit v) (Abscissa.Words.wordBits v)

theorem inverse_exact (c : FieldCtx h) : invBits c = pureBits h := by
  let xs := isub c (C90.Limbs.padded c.cap c.ps) (scalar c 2)
  have w := width_exact c
  have ps := words_pad (c:=c) c.hp c.len c.pm
  have small := scalar_exact (c:=c) (lt_trans (by decide : 2<4) c.width.word)
  have wx : Words c xs (2*h+1-2) := words_sub ps small c.spec.prime.1
  have ok := wx.limbs
  have eq := wx.val
  rw [w.2] at ok eq
  have get : Abscissa.Words.get (width c) xs = Abscissa.Words.digit (2*h+1-2) := by
    rw [← eq]
    exact funext (Abscissa.Words.get_exact w.1 ok)
  change exponentBits c xs = _
  rw [exponentBits,get,Abscissa.Words.count_exact ok,eq]
  rfl

variable [Fact (2*h+1).Prime]

def replay (qs : List ℕ) (degree : Fin qs.length → Γ) (profile bits : ℕ)
    (powBits : List Bool) : Order qs.length → ℕ → R h → State Γ qs.length →
      List (Projective.Plan qs.length)
  | [], _, _, _ => []
  | is::more, i, a, st =>
    let p := plan h qs (reference bits profile i a) a is
    let r := eventRun degree bits p a st
    p :: replay qs degree profile bits powBits more (i+1)
      (Projective.normalize r.frame.f powBits) r.state

theorem plans_exact (ctx : Context c qs bits) (degree : Fin qs.length → Γ) (profile : ℕ)
    (ord : Order qs.length) (bounded : ∀ is ∈ ord, InBounds is)
    (i : ℕ) (ra : Represents c xs a) (rng : InRange st) :
    plans c qs (bytes c profile bits) ord i xs st.2 =
      replay qs degree profile bits (invBits c) ord i a st := by
  induction ord generalizing i xs a st with
  | nil => rfl
  | cons is more ih =>
    let digest := reference bits profile i a
    have work := batch_exact ctx degree (bounded is List.mem_cons_self) digest ra rng
    rw [plans,replay]
    simp only [feed_exact ctx.shape profile i ra,decode_unique ra]
    have stable := batch_invariant degree bits (plan h qs digest a is) a rng
    have rest := ih (fun j hj => bounded j (List.mem_cons_of_mem _ hj)) (i+1) work.1 stable.2
    rw [← work.2.1] at rest
    exact congrArg (List.cons _) rest

theorem fixed_sponge_action (ctx : Context c qs bits) (degree : Fin qs.length → Γ)
    (profile : Fin 65536) {v : ℕ} (w : Words c xs v) (small : v < 2*h+1)
    (rng : InRange st) :
    let feed := bytes c profile.val bits
    let b := actual c qs feed (xs.take c.n) st.2
    let ps := replay qs degree profile.val bits (pureBits h)
      (schedule qs.length) 0 (decode c v) st
    ∃ out, action c qs feed xs st.2 = some out ∧
      Verified c degree st b (Projective.run degree bits (pureBits h) ps (decode c v) st) out := by
  have ra := (canonical_input w small).2
  have same := plans_exact ctx degree profile.val (schedule qs.length)
    (fun _ h => schedule_bounds h) 0 ra rng
  dsimp only
  rw [← inverse_exact c,← same]
  exact ch_act_exact ctx degree _ w small rng

def serialize (c : FieldCtx h) (bits : ℕ) (out : Returned) :=
  emit (width c/8) (normal c (out.out.take c.n)) ((bits+7)/8) 0

def fromField (c : FieldCtx h) (a : R h) := C90.Limbs.padded c.cap (encodedArray c a)

def model (qs : List ℕ) (degree : Fin qs.length → Γ) (bits profile : ℕ)
    (a : R h) (st : State Γ qs.length) :=
  let ps := replay qs degree profile bits (pureBits h) (schedule qs.length) 0 a st
  Projective.run degree bits (pureBits h) ps a st

theorem encoded_action (ctx : Context c qs bits) (degree : Fin qs.length → Γ)
    (profile : Fin 65536) (a : R h) (rng : InRange st) :
    let feed := bytes c profile.val bits
    let b := actual c qs feed (encodedArray c a) st.2
    ∃ out, action c qs feed (fromField c a) st.2 = some out ∧
      Verified c degree st b (model qs degree bits profile.val a st) out := by
  have ra := encoded_witness c a
  have w := words_pad (c:=c) ra.1.limbs ra.1.size rfl
  have result := fixed_sponge_action ctx degree profile w ra.1.small rng
  simp only [Orbit.take_active ra,decode_unique ra] at result
  exact result

omit [Fact (2*h+1).Prime] in
theorem output_bytes (shape : Shape c bits) {out : Returned}
    (result : out.out =
      C90.Limbs.padded c.cap (if out.ok then encodedArray c a else cleared c)) :
    serialize c bits out = encode ((bits+7)/8) (if out.ok then a.val else 0) := by
  rw [serialize,result]
  cases out.ok
  · have zero := cleared_exact c
    simp only [Bool.false_eq_true,if_false,Orbit.take_active zero]
    rw [write_exact (normal_exact zero) shape,ZMod.val_zero]
  · have ra := encoded_witness c a
    simp only [if_true,Orbit.take_active ra]
    exact write_exact (normal_exact ra) shape

/-- Two layouts of the same field on the same initial value, signed
    vector and profile label. The compared bytes are the ordinary
    coefficient including the zero result on failure. -/
theorem layout_agreement {d : FieldCtx h} (left : Context c qs bits) (right : Context d qs bits)
    (degree : Fin qs.length → Γ) (profile : Fin 65536) (a : R h) (rng : InRange st) :
    let f := bytes c profile.val bits
    let g := bytes d profile.val bits
    let l := actual c qs f (encodedArray c a) st.2
    let r := actual d qs g (encodedArray d a) st.2
    ∃ u v, action c qs f (fromField c a) st.2 = some u ∧
      action d qs g (fromField d a) st.2 = some v ∧
      l.trace = r.trace ∧ l.rem = r.rem ∧ u.ok = v.ok ∧
      serialize c bits u = serialize d bits v := by
  obtain ⟨u,first,link,_,_,_,_,_,pass,arr⟩ := encoded_action left degree profile a rng
  obtain ⟨v,second,other,_,_,_,_,_,pass',arr'⟩ := encoded_action right degree profile a rng
  have status (x y : Bool) (eq : x = true ↔ y = true) : x = y := by
    cases x <;> cases y <;> simp at eq ⊢
  have ok := status u.ok v.ok (pass.trans pass'.symm)
  refine ⟨u,v,first,second,link.2.2.1.trans other.2.2.1.symm,
    link.2.1.trans other.2.1.symm,ok,?_⟩
  rw [output_bytes left.shape arr,output_bytes right.shape arr',ok]

/-- Conditions can be stated on the field-and-sponge path without
    referring to any particular digit layout. -/
structure Conditions (X : Action h Γ) (degree : Fin qs.length → Γ) (bits profile : ℕ)
    (e : Fin qs.length → ℤ) (g : Γ) : Prop where
  enough : ∀ i, (e i).natAbs ≤ ready i (model qs degree bits profile (X.A g) (g,e)).trace
  selected : Orbit.Path X degree bits (pureBits h)
    (replay qs degree profile bits (pureBits h) (schedule qs.length) 0 (X.A g) (g,e)) (X.A g) (g,e)

structure Both (X : Action h Γ) (degree : Fin qs.length → Γ) (bits profile : ℕ)
    (e : Fin qs.length → ℤ) (peer : Γ) : Prop where
  range : ∀ i, -8 ≤ e i ∧ e i ≤ 7
  direct : Conditions X degree bits profile e (Orbit.orientation X peer)
  twisted : Conditions X degree bits profile e (-Orbit.orientation X peer)

variable {X : Action h Γ} {degree : Fin qs.length → Γ} {profile : Fin 65536}
variable {e f : Fin qs.length → ℤ} {g : Γ}

theorem conditions_call (ctx : Context c qs bits) (rng : ∀ i, -8 ≤ e i ∧ e i ≤ 7)
    (cond : Conditions X degree bits profile.val e g) :
    Orbit.Call X degree c (bytes c profile.val bits) e g := by
  have good : InRange (g,e) := rng
  obtain ⟨_,_,linked,_⟩ := encoded_action ctx degree profile (X.A g) good
  have history_eq := plans_exact ctx degree profile.val (schedule qs.length)
    (fun _ h => schedule_bounds h) 0 (encoded_witness c (X.A g)) good
  constructor
  · intro i
    exact linked.2.2.1.symm ▸ cond.enough i
  · change Orbit.Path X degree bits (invBits c)
      (plans c qs _ (schedule qs.length) 0 (encodedArray c (X.A g)) e) _ _
    rw [history_eq,inverse_exact]
    exact cond.selected

theorem conditions_both (ctx : Context c qs bits)
    (cond : Both X degree bits profile.val e g) :
    Orbit.PairCalls X degree c (bytes c profile.val bits) e g :=
  ⟨cond.range,
   conditions_call (profile:=profile) ctx cond.range cond.direct,
   conditions_call (profile:=profile) ctx cond.range cond.twisted⟩

/-- Mathematical change of radix for the two ordinary digit arrays.
    Packet framing and parsing are outside this conversion. -/
def recode (c d : FieldCtx h) (buf : Buffers) :=
  (C90.ZWords.unpack d.B d.cap (C90.Montgomery.number c.B buf.1),
   C90.ZWords.unpack d.B d.cap (C90.Montgomery.number c.B buf.2))

omit [Fact (2*h+1).Prime] in
theorem recode_exact {buf : Buffers} {m : Msg h} (d : FieldCtx h) (body : Message c buf m) :
    recode c d buf = messageArray d m := by
  rw [recode,body.1.val,body.2.val]
  rfl

/-- Each side uses its own digit layout and parameter frame. Assume
    the readiness and signed-degree conditions on the common field
    reference. The message comparison uses ordinary radix conversion. -/
theorem mixed_exchange {d : FieldCtx h} (left : Context c qs bits) (right : Context d qs bits)
    (send : Both X degree bits profile.val f (Orbit.exponent degree e))
    (receive : Both X degree bits profile.val e (Orbit.exponent degree f)) (m : Msg h) :
    let a := Orbit.exponent degree e
    let b := Orbit.exponent degree f
    let s := derivePad c (constantsOf c) true (digitArray c (public X a))
      (Orbit.arrayCall c qs (bytes c profile.val bits) f)
    let r := derivePad d (constantsOf d) false (digitArray d (public X b))
      (Orbit.arrayCall d qs (bytes d profile.val bits) e)
    let body := translatePair c (constantsOf c).modulus (messageArray c m) s
    recode c d s = r ∧ Message c body (m + target X a b) ∧
      restorePair d (constantsOf d).modulus (recode c d body) r = messageArray d m := by
  have sent := sender_array (constantsOf c) (plain_witness c _)
    (Orbit.action_at X degree left (conditions_both (profile:=profile) left send))
  have received := receiver_array (constantsOf d) (plain_witness d _)
    (Orbit.action_at X degree right (conditions_both (profile:=profile) right receive))
  have body := translation (constantsOf c).halfOrder (message_witness c m) sent
  refine ⟨(recode_exact d sent).trans (message_unique (message_witness d _) received),body,?_⟩
  rw [recode_exact d body]
  have decoded := restoration (constantsOf d).halfOrder
    (message_witness d (m + target X (Orbit.exponent degree e) (Orbit.exponent degree f))) received
  rw [add_sub_cancel_right] at decoded
  exact message_unique decoded (message_witness d m)

/-- A case with no local degree or availability assumptions. Even
    arbitrary digests and non-group coefficients are allowed. -/
theorem idle_visits {n : ℕ} (d : Fin n → Γ) (vs : List (Fin n × Projective.Visit))
    (s : Projective.Frame (R h)) (x : State Γ n) (idle : ∀ i, x.2 i = 0) :
    let r := Projective.execute d vs s x
    r.frame.f = s.f ∧ r.state = x := by
  induction vs generalizing s with
  | nil => exact ⟨rfl,rfl⟩
  | cons iv vs ih =>
    obtain ⟨i,v⟩ := iv
    let k := {v with e := x.2 i}
    have eq : advance d x (i,Projective.readyBit s k) = x := by
      simp only [advance,delta,idle,ne_eq,not_true_eq_false,false_and,if_false,zero_smul,add_zero]
      exact Prod.ext rfl (funext fun j => by simp [idle])
    have same : (Projective.takeStep s k).f = s.f := by
      rw [Orbit.commit_value,if_neg (fun h => h.1 (idle i))]
    dsimp only [Projective.execute]
    rw [eq]
    obtain ⟨frame,state⟩ := ih (Projective.takeStep s k)
    exact ⟨frame.trans same,state⟩

theorem idle_run (ctx : Context c qs bits) (d : Fin qs.length → Γ)
    (ps : List (Projective.Plan qs.length)) (a : R h) (idle : ∀ i, st.2 i = 0) :
    (Projective.run d bits (invBits c) ps a st).final = a := by
  induction ps generalizing a with
  | nil => rfl
  | cons p ps ih =>
    obtain ⟨frame,state⟩ := idle_visits d p.visits (prepareFrame bits a p) st idle
    have start : Projective.ratio a (Extracted.start_curve a).1 (Extracted.start_curve a).2 :=
      ⟨one_ne_zero,Extracted.start_value a⟩
    rw [run_cons]
    dsimp only [continued,eventRun]
    rw [state,frame,ih]
    exact Orbit.normalized_ratio ctx start

theorem zero_action (ctx : Context c qs bits) (feed : Feed bits) (a : R h) :
    action c qs feed (fromField c a) (fun _ => 0) = some ⟨fromField c a,true⟩ := by
  let st : State ℤ qs.length := (0,fun _ => 0)
  let d : Fin qs.length → ℤ := fun _ => 0
  have rng : InRange st := fun _ => (show -8 ≤ (0:ℤ) ∧ (0:ℤ) ≤ 7 by decide)
  have ra := encoded_witness c a
  have w := words_pad (c:=c) ra.1.limbs ra.1.size rfl
  obtain ⟨out,hit,proof⟩ := ch_act_exact ctx d feed w ra.1.small rng
  obtain ⟨_,_,_,_,_,pass,_,arr⟩ := proof
  have yes := pass.mpr (fun _ => Nat.zero_le _)
  rw [yes,if_pos rfl,idle_run ctx d _ _ (fun _ => rfl),decode_unique ra] at arr
  change action c qs feed (fromField c a) st.2 = _
  rw [fromField,hit]
  cases out
  simp only at arr yes
  rw [arr,yes]

#print axioms idle_visits
#print axioms idle_run
#print axioms zero_action
#print axioms conditions_call
#print axioms conditions_both
#print axioms recode_exact
#print axioms mixed_exchange
#print axioms encoded_action
#print axioms output_bytes
#print axioms layout_agreement
#print axioms wire_exact
#print axioms wire_length
#print axioms frame_capacity
#print axioms profile_exact
#print axioms coefficient_exact
#print axioms step_exact
#print axioms feed_exact
#print axioms ch_param_exact
#print axioms inverse_exact
#print axioms plans_exact
#print axioms fixed_sponge_action
end Chord.ActionLinks.Framing
