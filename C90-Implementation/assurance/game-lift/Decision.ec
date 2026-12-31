(* Re-encryption decisions after successful public input checks and parsing. *)
require import AllCore Chord TwoStage Failure LazyKey Source Bridge.

op decoded (oddN:bool) (high:int) (base zeroPK pad encok:bool) =
  !(oddN /\ high <> 0) /\ base /\ !zeroPK /\ pad /\ encok.

lemma receiver_status oddN high base zeroPK pad encok difference :
  let bad = (oddN /\ high <> 0) \/ (base /\ zeroPK) in
  let complete = base /\ pad /\ encok in
  src_receiver oddN high base zeroPK pad encok difference =
   (if bad then -1 else if !complete then -4 else if difference <> 0 then -3 else 0,
    !bad /\ complete /\ difference = 0).
proof.
by rewrite /src_receiver /b2i; smt().
qed.

lemma receiver_retains oddN high base zeroPK pad encok difference :
  let r = src_receiver oddN high base zeroPK pad encok difference in
  (r.`2 <=> src_checked r.`1 = 1) /\
  (r.`2 <=> decoded oddN high base zeroPK pad encok /\ difference = 0).
proof.
by rewrite /src_receiver /src_checked /b2i /decoded; smt().
qed.

lemma receiver_binds s c m oddN high base zeroPK pad encok difference :
  receive_ok s c = decoded oddN high base zeroPK pad encok =>
  recover s c = Some m =>
  (difference = 0 <=> code s m = c) =>
  (src_checked (src_receiver oddN high base zeroPK pad encok difference).`1 = 1 <=>
   accepted s c = Some m).
proof.
move=> gate recov diff.
have h := receiver_retains oddN high base zeroPK pad encok difference.
by rewrite received_iff gate recov; smt().
qed.

lemma before_disclosure cca post s x c oddN high base zeroPK pad encok difference :
  receive_ok s c = decoded oddN high base zeroPK pad encok =>
  recover s c = Some x =>
  (difference = 0 <=> code s x = c) =>
  (request cca post s x c = Some x <=>
     cca /\ !post /\ src_checked (src_receiver oddN high base zeroPK pad encok difference).`1 = 1).
proof.
move=> gate recov diff.
by rewrite disclosed_iff /earlier (receiver_binds s c x _ _ _ _ _ _ _ gate recov diff).
qed.
