(* Agreement of extracted decisions with the row-level oracle controls. *)
require import AllCore List StdOrder KeyPool Pool MessagePool MessageLaw Source.
import IntOrder.

op core_status (s:status) =
  if s = Success then 0 else
  if s = Retry then -5 else
  if s = Random then -2 else -4.

op draw_status (s:status) =
  if s = Success then 1 else if s = Retry then 0 else -2.

lemma src_key_result x y :
  src_keys x y =
    (core_status (statusK x y),selectedK x y,selectedK x y,if rngK x then 2 else 1).
proof.
rewrite /src_keys /src_key_init /src_key_failed /src_key_next /selectedK
        /statusK /core_status /eligible /identityK /faultK /b2i.
by case: (rngK x); case: (rngK y); case: (actionK x); case: (nonzeroK x);
   case: (actionK y); case: (nonzeroK y).
qed.

lemma key_source_agree a b :
  hoare [Keys.select : x = a /\ y = b ==>
     src_keys a b = (core_status res.`1,res.`2,res.`2,res.`3)].
proof.
by have h := src_key_result a b; conseq (key_model a b) => />; smt().
qed.

lemma src_checked_iff result :
  src_checked result = 1 <=> result = 0.
proof. by rewrite /src_checked /b2i; smt(). qed.

lemma src_key_gate x y :
  src_checked (src_keys x y).`1 = 1 <=> statusK x y = Success.
proof.
by rewrite src_key_result /= src_checked_iff /core_status; smt().
qed.

lemma src_step u found xs i :
  xs <> [] => found = (u <> None) =>
  let t = src_message found u (head witness xs) in
  (t.`1 => t.`2 = (t.`3 <> None)) /\
  finish t.`1 t.`3 (behead xs) (i+1) = finish true u xs i.
proof.
move=> ne ->.
have h := finish_step u xs i ne.
rewrite /src_message.
move: h; case: (rngM (head witness xs)) => /=.
+ by smt().
by rewrite /finish /=; smt().
qed.

lemma src_end live found u xs i :
  (!live \/ xs = []) => (live => found = (u <> None)) =>
  let result = finish live u xs i in
  (src_message_return live found, if live then u else None, i) =
    (draw_status result.`1,result.`2,result.`3).
proof.
rewrite /src_message_return /finish /draw_status /choose /b2i.
case: live => /=; last by trivial.
by move=> _ ->; case: u => //=; smt(select_nil).
qed.

module FromC = {
  proc scan(xs:tapeM list) : int * tapeM option * int = {
    var i, live, found, picked, t;
    i <- 0;
    found <- src_initial;
    live <- true;
    picked <- None;
    while (i < src_count /\ live) {
      t <- src_message found picked (head witness xs);
      live <- t.`1;
      found <- t.`2;
      picked <- t.`3;
      xs <- behead xs;
      i <- i+1;
    }
    return (src_message_return live found,if live then picked else None,i);
  }
}.

lemma scan_ll : islossless FromC.scan.
proof.
proc; while true (src_count - i).
+ by auto => /> /#.
by auto => /> /#.
qed.

lemma scan_source_agree (t:tapeM list) :
  size t = 256 =>
  hoare [FromC.scan : xs = t ==>
    res = (draw_status (statusM t), selectedM t, reads t)].
proof.
move=> len; proc.
while (size xs+i = src_count /\ (live => found = (picked <> None)) /\
       finish live picked xs i = (statusM t, selectedM t, reads t)).
+ wp; skip => &hr [[sz [chosen eq]] [lt yes]].
  have ne : xs{hr} <> [] by smt(size_eq0).
  have [a b] := src_step picked{hr} found{hr} xs{hr} i{hr} ne (chosen yes).
  move: eq; rewrite yes => eq.
  split; first by smt(size_behead size_eq0 size_ge0).
  split; first by apply a.
  by rewrite b eq.
wp; skip => &hr ->; split.
+ by rewrite /src_initial /src_count len finish_initial.
move=> f i l u xs guard [sz [foundok final]].
have stop : !l \/ xs = [] by smt(size_ge0 size_eq0).
have h := src_end l f u xs i stop foundok.
by rewrite final in h.
qed.

lemma sender_exit s ok :
  s <> Internal =>
  src_sender (draw_status s) ok =
   (core_status (if s = Success /\ !ok then Internal else s),
    s = Success /\ ok,s = Success /\ ok).
proof.
by rewrite /core_status /src_sender /draw_status /b2i; case: s; case: ok.
qed.

lemma sender_gate xs ok :
  src_checked (src_sender (draw_status (statusM xs)) ok).`1 = 1 <=>
  statusM xs = Success /\ ok.
proof.
have clean : statusM xs <> Internal by smt(message_status).
by rewrite sender_exit //= src_checked_iff /core_status; smt().
qed.
