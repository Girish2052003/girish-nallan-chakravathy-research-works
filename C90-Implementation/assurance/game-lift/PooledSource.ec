(* Exact selection law through the extracted control expressions.
   This isolates the sampler and assumes the later encrypt call succeeds. *)
require import AllCore Distr DList List StdOrder KeyPool MessagePool MessageLaw.
require import Joint Source Bridge.
import RealOrder.

module Sampled = {
  proc select(u:raw) : selected option = {
    var key, msg, sender, result;
    result <- None;
    key <- src_keys u.`1.`1 u.`1.`2;
    if (src_checked key.`1 = 1) {
      msg <@ FromC.scan(u.`2);
      sender <- src_sender msg.`1 true;
      if (src_checked sender.`1 = 1)
        result <- Some (oget key.`3, oget msg.`2);
    }
    return result;
  }

  proc game(k:tapeK distr,m:tapeM distr) : selected option = {
    var u,z;
    u <$ raw_law k m;
    z <@ select(u);
    return z;
  }
}.

lemma select_total : islossless Sampled.select.
proof. by proc; sp; if; [wp; call scan_ll; auto | auto]. qed.

lemma select_model (x:raw) :
  size x.`2 = 256 =>
  hoare [Sampled.select : u = x ==> res = (if success x then Some (chosen x) else None)].
proof.
move=> len; proc; sp; if.
+ wp; call (scan_source_agree _ len).
  auto => />.
  rewrite /success /Callback.both /key_result /message_result.
  rewrite src_key_gate sender_gate /= /chosen /take_key /take_message.
  by rewrite src_key_result; smt().
by auto => />; rewrite /success /Callback.both /key_result src_key_gate; smt().
qed.

lemma selected_contract (x:raw) :
  hoare [Sampled.select : u = x /\ size x.`2 = 256 ==>
    res = (if success x then Some (chosen x) else None)].
proof.
case: (size x.`2 = 256) => h.
+ by conseq (select_model x h) => /#.
by exfalso; smt().
qed.

module ByLaw = {
  proc game(k:tapeK distr,m:tapeM distr) : selected option = {
    var u;
    u <$ raw_law k m;
    return if success u then Some (chosen u) else None;
  }
}.

lemma input_size k m x :
  x \in raw_law k m => size x.`2 = 256.
proof.
rewrite /raw_law supp_dprod => -[_ h].
by apply (supp_dlist_size _ _ _ _ h).
qed.

lemma source_equivalent :
  equiv [Sampled.game ~ ByLaw.game : ={k,m} ==> ={res}].
proof.
proc; seq 1 1 : (={u} /\ size u{1}.`2 = 256).
+ by auto => />; smt(input_size).
exlim u{1} => x.
call{1} (_: u = x /\ size x.`2 = 256 ==> res = (if success x then Some (chosen x) else None)).
+ by conseq select_total (selected_contract x).
by auto => /> /#.
qed.

lemma source_pool_mass k m &r :
  0%r < mu m rngM => Pr[Sampled.game(k,m) @ &r : res <> None] = mass k m.
proof.
move=> p.
have -> : Pr[Sampled.game(k,m) @ &r : res <> None] = Pr[ByLaw.game(k,m) @ &r : res <> None].
+ by byequiv source_equivalent.
rewrite -(success_mass_pair k m p).
byphoare (_: arg = (k,m) ==> res <> None) => //.
by proc; rnd success; skip => />; smt().
qed.

lemma source_selected k m (test:selected -> bool) &r :
  0%r < mu m rngM => 0%r < mass k m =>
  Pr[Sampled.game(k,m) @ &r : res <> None /\ test (oget res)] =
    mass k m * mu (filtered k m) test.
proof.
move=> p pos.
have -> : Pr[Sampled.game(k,m) @ &r : res <> None /\ test (oget res)] =
          Pr[ByLaw.game(k,m) @ &r : res <> None /\ test (oget res)].
+ by byequiv source_equivalent.
have ok : 0%r < mu (raw_law k m) success by rewrite success_mass_pair.
rewrite -(success_mass_pair k m p) -(conditional_inputs k m p ok) dmapE dcondE.
have rule : forall (a b:real), 0%r < a => a * (b/a) = b by move=> a b gt; field; smt().
rewrite rule //.
have E : predI success (test \o chosen) =
    (fun u => let z = (if success u then Some (chosen u) else None) in z <> None /\ test (oget z)).
+ by apply fun_ext => u; rewrite /predI /(\o); case: (success u).
rewrite E.
byphoare (_: arg = (k,m) ==> res <> None /\ test (oget res)) => //.
by proc; rnd; skip => />.
qed.
