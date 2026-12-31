import Std

/-! Functional control model of the bounded C90 build, independent of Mathlib.
    Results concern return codes and caller-visible output bytes. See README.md
    for the interface contracts and the gap to the operational semantics of C. -/
namespace Chord.C90.Control

abbrev Octet := BitVec 8
abbrev Bytes (n : Nat) := Fin n → Octet
abbrev Reply (α : Type) := Int × α

def ok : Int := 0
def invalid : Int := -1
def random : Int := -2
def reject : Int := -3
def internal : Int := -4
def retry : Int := -5

def bit (b : Bool) : Int := if b then 1 else 0
def mask (b : Bool) : Octet := 0#8 - (if b then 1#8 else 0#8)

theorem lowByte (b : Bool) :
    (0#32 - ((if b then 1#32 else 0#32) &&& 1#32)).setWidth 8 = mask b ∧
    (0#64 - ((if b then 1#64 else 0#64) &&& 1#64)).setWidth 8 = mask b := by
  cases b <;> decide +kernel

variable {n p s m c : Nat}

def zero (n : Nat) : Bytes n := fun _ => 0#8

def pick (dst src : Bytes n) (b : Bool) : Bytes n :=
  fun i => dst i ^^^ ((dst i ^^^ src i) &&& mask b)

def keep (dst : Bytes n) (b : Bool) : Bytes n :=
  fun i => dst i &&& mask b

@[simp] theorem pick_eq (dst src : Bytes n) (b : Bool) :
    pick dst src b = if b then src else dst := by
  funext i
  cases b
  · simp [pick,show mask false = 0#8 from rfl]
  · simp only [pick,show mask true = BitVec.allOnes 8 from rfl,BitVec.and_allOnes,← BitVec.xor_assoc, BitVec.xor_self, BitVec.zero_xor, if_true]

@[simp] theorem keep_eq (dst : Bytes n) (b : Bool) :
    keep dst b = if b then dst else zero n := by
  funext i
  cases b
  · simp [keep,zero,show mask false = 0#8 from rfl]
  · simp only [keep,show mask true = BitVec.allOnes 8 from rfl,BitVec.and_allOnes, if_true]

/-- `diff` stores the OR of byte XORs. The higher bits of each XOR are zero. -/
def scan (a b : Bytes n) (is : List (Fin n)) (d : Octet) : Octet :=
  is.foldl (fun w i => w ||| (a i ^^^ b i)) d

theorem scan_zero (a b : Bytes n) (is : List (Fin n)) (d : Octet) :
    scan a b is d = 0#8 ↔ d = 0#8 ∧ ∀ i ∈ is, a i = b i := by
  induction is generalizing d with
  | nil => simp [scan]
  | cons i is ih =>
    change scan a b is (d ||| (a i ^^^ b i)) = _ ↔ _
    rw [ih, BitVec.or_eq_zero_iff, BitVec.xor_eq_zero_iff]
    simp [and_assoc]

def cmpBytes (a b : Bytes n) := decide (scan a b (List.finRange n) 0#8 = 0#8)

theorem matches_iff (a b : Bytes n) : cmpBytes a b = true ↔ a = b := by
  rw [cmpBytes, decide_eq_true_eq, scan_zero, funext_iff]
  simp [List.finRange, List.mem_ofFn]

/-- A wrong-size or absent output is represented only by an unchanged token.
    There is no read through the corresponding C pointer. -/
structure Port (n : Nat) where
  present : Bool
  len : Nat
  old : Bytes n

def valid (v : Port n) := v.present && (v.len == n)
def output (v : Port n) := if valid v then zero n else v.old

theorem output_rules (v : Port n) :
    (valid v = true → output v = zero n) ∧ (valid v = false → output v = v.old) := by
  constructor <;> intro e <;> simp [output,e]

/-- ch_keygen and ch_encaps both declare two caller outputs. -/
def dispatch (init extra : Bool) (x : Port n) (y : Port m)
    (body : Reply (Bytes n × Bytes m)) :=
  if !init then (invalid,x.old,y.old)
  else if !(valid x && valid y && extra) then (invalid,output x,output y)
  else body

theorem dispatch_rules (init extra : Bool) (x : Port n) (y : Port m)
    (body : Reply (Bytes n × Bytes m)) :
    dispatch init extra x y body =
      if init then
        if valid x && valid y && extra then body
        else (invalid,output x,output y)
      else (invalid,x.old,y.old) := by
  cases init <;> cases h : valid x && valid y && extra <;> simp [dispatch,h]

/-- The mask on the most significant byte of an odd-count secret. -/
def canonical (odd : Bool) (raw : Bytes s) : Bytes s :=
  fun i => if odd && (i.val == 0) then raw i &&& 15#8 else raw i

theorem canonical_nibble (raw : Bytes (s+1)) :
    (canonical true raw 0 &&& 240#8) = 0#8 := by
  have t : ∀ b : Octet, (b &&& 15#8 &&& 240#8) = 0#8 := by decide +kernel
  exact t (raw 0)


/-- Each observation includes the result of base_action on the masked tape. -/
structure Tape (p s : Nat) where
  raw : Bytes s
  pk : Bytes p
  computed : Bool
  isZero : Bool

structure Choice (p s : Nat) where
  found : Bool
  complete : Bool
  pk : Bytes p
  sk : Bytes s

def initial (p s : Nat) : Choice p s := ⟨false,true,zero p,zero s⟩

def step (odd : Bool) (x : Choice p s) (a : Tape p s) : Choice p s :=
  let complete := x.complete && (x.found || a.computed)
  let take := !x.found && a.computed && !a.isZero
  ⟨x.found || take, complete, pick x.pk a.pk take,
    pick x.sk (canonical odd a.raw) take⟩

def endKeys (x : Choice p s) : Reply (Bytes p × Bytes s) :=
  let code := internal * (1 - bit x.complete) + retry * bit (x.complete && !x.found)
  (code, keep x.pk (x.complete && x.found), keep x.sk (x.complete && x.found))

/-- The second rng call is mandatory even after a successful first tape. -/
def keyBody (odd : Bool) (a b : Option (Tape p s)) : Reply (Bytes p × Bytes s) :=
  match a with
  | none => (random,zero p,zero s)
  | some tape =>
    let x := step odd (initial p s) tape
    match b with
    | none => (random,zero p,zero s)
    | some tape' => endKeys (step odd x tape')

def keySpec (odd : Bool) (a b : Option (Tape p s)) : Reply (Bytes p × Bytes s) :=
  match a, b with
  | some x, some y =>
    if !x.computed then (internal,zero p,zero s)
    else if !x.isZero then (ok,x.pk,canonical odd x.raw)
    else if !y.computed then (internal,zero p,zero s)
    else if !y.isZero then (ok,y.pk,canonical odd y.raw)
    else (retry,zero p,zero s)
  | _, _ => (random,zero p,zero s)

theorem key_exact (odd : Bool) (a b : Option (Tape p s)) :
    keyBody odd a b = keySpec odd a b := by
  cases a with
  | none => rfl
  | some x =>
    cases b with
    | none => rfl
    | some y =>
      cases hx : x.computed <;> cases zx : x.isZero <;>
        cases hy : y.computed <;> cases zy : y.isZero <;>
        simp [keyBody,keySpec,initial,step,endKeys,hx,zx,hy,zy,bit,ok,retry,internal]

theorem key_failure (odd : Bool) (a b : Option (Tape p s))
    (h : (keyBody odd a b).1 ≠ ok) :
    (keyBody odd a b).2 = (zero p,zero s) := by
  rw [key_exact] at h ⊢
  cases a <;> cases b <;> simp only [keySpec] at h ⊢
  all_goals repeat' first | rfl | contradiction | split at *
  all_goals simp_all

def keygen (init rng odd : Bool) (pk : Port p) (sk : Port s) (a b : Option (Tape p s)) :=
  dispatch init rng pk sk (keyBody odd a b)

theorem keygen_exact (init rng odd : Bool) (pk : Port p) (sk : Port s) (a b : Option (Tape p s)) :
    keygen init rng odd pk sk a b =
    if init then
      if valid pk && valid sk && rng then keySpec odd a b
      else (invalid,output pk,output sk)
    else (invalid,pk.old,sk.old) := by
  rw [keygen,dispatch_rules,key_exact]


/-- A candidate and its below-bound result after masking the first byte. -/
structure Draw (m : Nat) where
  bytes : Bytes m
  below : Bool

abbrev Draws (m : Nat) := List (Option (Draw m))

def draws : Draws m → Bool → Bytes m → Option (Bool × Bytes m)
  | [], found, chosen => some (found,chosen)
  | none :: _, _, _ => none
  | some a :: rest, found, chosen =>
    draws rest (found || a.below) (pick chosen a.bytes (a.below && !found))

def firstEligible : Draws m → Option (Bytes m)
  | [] => none
  | none :: rest => firstEligible rest
  | some a :: rest => if a.below then some a.bytes else firstEligible rest

def selected (found : Bool) (chosen : Bytes m) (later : Option (Bytes m)) :=
  if found then (true,chosen)
  else match later with
    | none => (false,chosen)
    | some a => (true,a)

theorem draws_exact (xs : Draws m) (found : Bool) (chosen : Bytes m) :
    draws xs found chosen =
    if xs.any Option.isNone then none
    else some (selected found chosen (firstEligible xs)) := by
  induction xs generalizing found chosen with
  | nil => cases found <;> rfl
  | cons a rest ih =>
    cases a with
    | none => rfl
    | some d =>
      cases h : d.below <;> cases found <;>
        simp [draws,ih,firstEligible,selected,h] <;> rfl

abbrev Tapes (m : Nat) := Fin 256 → Option (Draw m)
theorem tape_count (ts : Tapes m) : (List.ofFn ts).length = 256 := List.length_ofFn

structure Encryption (c : Nat) where
  computed : Bool
  ct : Bytes c
  key : Bytes 32

abbrev Outputs (c : Nat) := Bytes c × Bytes 32

def encFinish (found : Bool) (e : Encryption c) : Reply (Outputs c) :=
  let code := retry * (1 - bit found) + internal * bit found * (1 - bit e.computed)
  (code, keep e.ct (e.computed && found), keep e.key (e.computed && found))

def encBody (publicValid : Bool) (ts : Tapes m) (enc : Bytes m → Encryption c) :
    Reply (Outputs c) :=
  if !publicValid then (invalid,zero c,zero 32)
  else match draws (List.ofFn ts) false (zero m) with
    | none => (random,zero c,zero 32)
    | some (found,v) => encFinish found (enc v)

def encSpec (publicValid : Bool) (ts : Tapes m) (enc : Bytes m → Encryption c) :
    Reply (Outputs c) :=
  let xs := List.ofFn ts
  if !publicValid then (invalid,zero c,zero 32)
  else if xs.any Option.isNone then (random,zero c,zero 32)
  else match firstEligible xs with
    | none => (retry,zero c,zero 32)
    | some v => if (enc v).computed then (ok,(enc v).ct,(enc v).key)
      else (internal,zero c,zero 32)

theorem enc_exact (publicValid : Bool) (ts : Tapes m) (enc : Bytes m → Encryption c) :
    encBody publicValid ts enc = encSpec publicValid ts enc := by
  cases publicValid with
  | false => rfl
  | true =>
    unfold encBody encSpec
    generalize List.ofFn ts = xs
    rw [draws_exact]
    cases e : xs.any Option.isNone with
    | true => simp [e]
    | false =>
      cases f : firstEligible xs with
      | none => simp [selected,e,f,encFinish,bit]
      | some v =>
        cases h : (enc v).computed <;>
          simp [selected,e,f,encFinish,h,bit,ok]

theorem enc_failure (publicValid : Bool) (ts : Tapes m) (enc : Bytes m → Encryption c)
    (h : (encBody publicValid ts enc).1 ≠ ok) :
    (encBody publicValid ts enc).2 = (zero c,zero 32) := by
  rw [enc_exact] at h ⊢
  unfold encSpec at h ⊢
  generalize List.ofFn ts = xs at h ⊢
  cases publicValid with
  | false => rfl
  | true =>
    cases e : xs.any Option.isNone with
    | true => simp [e]
    | false =>
      cases f : firstEligible xs with
      | none => simp [e,f]
      | some v =>
        cases g : (enc v).computed <;> simp [e,f,g] at h ⊢

def encaps (init pkPresent rng pkSizeOK publicValid : Bool)
    (ct : Port c) (key : Port 32) (ts : Tapes m) (enc : Bytes m → Encryption c) :=
  dispatch init (pkPresent && rng && pkSizeOK) ct key (encBody publicValid ts enc)

theorem encaps_exact (init pkPresent rng pkSizeOK publicValid : Bool)
    (ct : Port c) (key : Port 32) (ts : Tapes m) (enc : Bytes m → Encryption c) :
    encaps init pkPresent rng pkSizeOK publicValid ct key ts enc =
    if init then
      if valid ct && valid key && (pkPresent && rng && pkSizeOK)
      then encSpec publicValid ts enc
      else (invalid,output ct,output key)
    else (invalid,ct.old,key.old) := by
  rw [encaps,dispatch_rules,enc_exact]


/-- Terminal arithmetic in ch_decaps, including its masked output. -/
def decFinish (bad computed eq : Bool) (key : Bytes 32) : Reply (Bytes 32) :=
  let code := invalid * bit bad + (1 - bit bad) *
    (internal * (1 - bit computed) + reject * bit (computed && !eq))
  (code, keep key (!bad && computed && eq))

theorem dec_finish_exact (bad computed eq : Bool) (key : Bytes 32) :
    decFinish bad computed eq key =
      if bad then (invalid,zero 32)
      else if !computed then (internal,zero 32)
      else if eq then (ok,key)
      else (reject,zero 32) := by
  cases bad <;> cases computed <;> cases eq <;>
    simp [decFinish,bit,ok]

structure Recovery (c : Nat) where
  baseOK : Bool
  isZero : Bool
  padOK : Bool
  reencrypted : Encryption c

def badSecret (odd : Bool) (sk : Bytes (s+1)) (v : Recovery c) :=
  (odd && ((sk 0 &&& 240#8) != 0#8)) || (v.baseOK && v.isZero)

def computedAll (v : Recovery c) := v.baseOK && v.padOK && v.reencrypted.computed

def decBody (odd : Bool) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c) :=
  decFinish (badSecret odd sk v) (computedAll v) (cmpBytes ct v.reencrypted.ct)
    v.reencrypted.key

def decSpec (odd : Bool) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c) :
    Reply (Bytes 32) :=
  letI : Decidable (ct = v.reencrypted.ct) := decidable_of_iff _ (matches_iff ct v.reencrypted.ct)
  if badSecret odd sk v then (invalid,zero 32)
  else if !computedAll v then (internal,zero 32)
  else if ct = v.reencrypted.ct then (ok,v.reencrypted.key)
  else (reject,zero 32)

theorem dec_exact (odd : Bool) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c) :
    decBody odd sk ct v = decSpec odd sk ct v := by
  rw [decBody,dec_finish_exact]
  by_cases q : ct = v.reencrypted.ct
  · have eq := (matches_iff ct v.reencrypted.ct).mpr q
    rw [eq]
    simp [decSpec,q]
  · have ne := mt (matches_iff ct v.reencrypted.ct).mp q
    simp [decSpec,ne,q]

theorem dec_accepted (odd : Bool) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c) :
    (decBody odd sk ct v).1 = ok ↔
      badSecret odd sk v = false ∧ computedAll v = true ∧ ct = v.reencrypted.ct := by
  rw [dec_exact]
  cases h : badSecret odd sk v <;> cases e : computedAll v <;>
    by_cases q : ct = v.reencrypted.ct <;> simp [decSpec,h,e,q,ok,invalid,internal,reject]

theorem dec_failure (odd : Bool) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c)
    (h : (decBody odd sk ct v).1 ≠ ok) :
    (decBody odd sk ct v).2 = zero 32 := by
  rw [dec_exact] at h ⊢
  cases i : badSecret odd sk v <;> cases e : computedAll v <;>
    by_cases q : ct = v.reencrypted.ct <;> simp [decSpec,i,e,q] at h ⊢

/-- Input presence and actual lengths are public. The value families for
    absent or incorrectly sized inputs are never used on those branches. -/
def decaps (init ctPresent skPresent unpacked odd : Bool) (key : Port 32)
    (ctLen skLen : Nat) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c) :
    Reply (Bytes 32) :=
  if !init then (invalid,key.old)
  else if !(valid key && ctPresent && skPresent && (skLen == s+1)) then (invalid,output key)
  else if !(ctLen == c && unpacked) then (reject,output key)
  else decBody odd sk ct v

theorem decaps_exact (init ctPresent skPresent unpacked odd : Bool) (key : Port 32)
    (ctLen skLen : Nat) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c) :
    decaps init ctPresent skPresent unpacked odd key ctLen skLen sk ct v =
      if init then
        if valid key && ctPresent && skPresent && (skLen == s+1) then
          if ctLen == c && unpacked then decSpec odd sk ct v else (reject,zero 32)
        else (invalid,output key)
      else (invalid,key.old) := by
  rw [decaps,dec_exact]
  cases init <;> cases h : valid key <;> simp [output,h]
  cases ctPresent <;> cases skPresent <;> cases g : skLen == (s+1) <;>
        cases j : ctLen == c <;> cases unpacked <;> simp [g,j]


/-- Body failure erases every correctly sized output of an initialized call,
    including an individually valid port paired with a bad one. -/
theorem dispatch_failure (extra : Bool) (x : Port n) (y : Port m)
    (body : Reply (Bytes n × Bytes m))
    (erased : body.1 ≠ ok → body.2 = (zero n,zero m))
    (failed : (dispatch true extra x y body).1 ≠ ok) :
    (dispatch true extra x y body).2 = (output x,output y) := by
  rw [dispatch_rules] at failed ⊢
  cases i : valid x <;> cases j : valid y <;> cases extra <;>
    simp [i,j,output] at failed ⊢
  exact erased failed

theorem keygen_failure (rng odd : Bool) (pk : Port p) (sk : Port s) (a b : Option (Tape p s))
    (failed : (keygen true rng odd pk sk a b).1 ≠ ok) :
    (keygen true rng odd pk sk a b).2 = (output pk,output sk) :=
  dispatch_failure rng pk sk _ (key_failure odd a b) failed

theorem encaps_failure (pkPresent rng pkSizeOK publicValid : Bool)
    (ct : Port c) (key : Port 32) (ts : Tapes m) (enc : Bytes m → Encryption c)
    (failed : (encaps true pkPresent rng pkSizeOK publicValid ct key ts enc).1 ≠ ok) :
    (encaps true pkPresent rng pkSizeOK publicValid ct key ts enc).2 =
    (output ct,output key) :=
  dispatch_failure (pkPresent && rng && pkSizeOK) ct key _
    (enc_failure publicValid ts enc) failed

theorem decaps_failure (ctPresent skPresent unpacked odd : Bool) (key : Port 32)
    (ctLen skLen : Nat) (sk : Bytes (s+1)) (ct : Bytes c) (v : Recovery c)
    (failed : (decaps true ctPresent skPresent unpacked odd key ctLen skLen sk ct v).1 ≠ ok) :
    (decaps true ctPresent skPresent unpacked odd key ctLen skLen sk ct v).2 = output key := by
  unfold decaps at failed ⊢
  cases h : valid key && ctPresent && skPresent && (skLen == s+1) <;>
    cases e : ctLen == c && unpacked <;>
      simp only [h,e,Bool.not_false,Bool.not_true,if_true,Bool.false_eq_true,if_false] at failed ⊢
  simp only [Bool.and_eq_true] at h
  rw [(output_rules key).1 h.1.1.1, dec_failure odd sk ct v failed]


#print axioms lowByte
#print axioms pick_eq
#print axioms keep_eq
#print axioms matches_iff
#print axioms output_rules
#print axioms canonical_nibble
#print axioms draws_exact
#print axioms tape_count
#print axioms keygen_exact
#print axioms encaps_exact
#print axioms decaps_exact
#print axioms dec_accepted
#print axioms keygen_failure
#print axioms encaps_failure
#print axioms decaps_failure
end Chord.C90.Control
