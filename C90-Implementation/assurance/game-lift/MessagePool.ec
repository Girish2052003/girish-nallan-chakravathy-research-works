(* Control model of draw_message before decoding a selected candidate. *)
require import AllCore Distr DList List Real StdOrder StdRing Pool KeyPool Callback.
import RealOrder RField.

type tapeM.
op rngM : tapeM -> bool.
op validM : tapeM -> bool.

op statusM (xs:tapeM list) =
  if !all rngM xs then Random else
  if select_first validM xs = None then Retry else Success.

op selectedM (xs:tapeM list) =
  if all rngM xs then select_first validM xs else None.

op reads (xs:tapeM list) =
  with xs = [] => 0
  with xs = x::ys => if rngM x then 1 + reads ys else 1.

op choose (u v:tapeM option) = if u = None then v else u.

op finish (live:bool) (u:tapeM option) (xs:tapeM list) (i:int) =
  let ok = live /\ all rngM xs in
  let value = choose u (select_first validM xs) in
  (if !ok then Random else if value = None then Retry else Success,
   if ok then value else None, if live then i+reads xs else i).

lemma finish_initial xs :
  finish true None xs 0 = (statusM xs, selectedM xs, reads xs).
proof. by rewrite /finish /choose /statusM /selectedM. qed.

lemma finish_step u xs i :
  xs <> [] =>
  let x = head witness xs in
  let next = if rngM x /\ validM x /\ u = None then Some x else u in
  finish (rngM x) next (behead xs) (i+1) = finish true u xs i.
proof.
case: xs => //= x xs.
by rewrite /finish /choose select_cons /=; case: (rngM x); case: (validM x); case: u => //= *; ring.
qed.


module Messages = {
  proc select(xs:tapeM list) : status * tapeM option * int = {
    var i, raw, found, picked, live, ret, valid;
    i <- 0;
    found <- false;
    live <- true;
    picked <- None;
    while (xs <> [] /\ live) {
      raw <- head witness xs;
      xs <- behead xs;
      i <- i + 1;
      live <- rngM raw;
      if (live) {
        valid <- validM raw;
        picked <- if valid /\ !found then Some raw else picked;
        found <- found \/ valid;
      }
    }
    ret <- if !live then Random else if found then Success else Retry;
    picked <- if live then picked else None;
    return (ret, picked, i);
  }
}.

lemma message_model (t:tapeM list) :
  hoare [Messages.select : xs = t ==> res = (statusM t, selectedM t, reads t)].
proof.
proc; wp.
while (found = (picked <> None) /\
       finish live picked xs i = (statusM t, selectedM t, reads t)).
+ by auto => />; smt(finish_step).
auto => /> i live u xs e.
case: live e => /=.
+ move=> ->; case: u => //=; rewrite /choose select_nil /=; smt().
by smt().
qed.

lemma message_ll : islossless Messages.select.
proof.
proc; wp; while true (size xs).
+ by auto => />; smt(size_behead size_eq0 size_ge0).
by auto => />; smt(size_ge0 size_eq0).
qed.
