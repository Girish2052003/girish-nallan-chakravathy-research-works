(* Combine both pool laws without assuming success leaves every input uniform. *)
require import AllCore Distr DList List Real StdOrder StdRing.
require import Pool KeyPool MessagePool MessageLaw Callback.
import RealOrder RField.

type raw = (tapeK * tapeK) * tapeM list.
type selected = tapeK * tapeM.
op raw_law (k:tapeK distr) (m:tapeM distr) = (k `*` k) `*` dlist m 256.
op success = both (key_result Success) (message_result Success).
op take_key (p:tapeK * tapeK) = oget (selectedK p.`1 p.`2).
op take_message (xs:tapeM list) = oget (selectedM xs).
op chosen (u:raw) = (take_key u.`1, take_message u.`2).
op filtered (k:tapeK distr) (m:tapeM distr) =
  dcond k eligible `*` valid_law m.
op mass (k:tapeK distr) (m:tapeM distr) =
  ((mu k rngK + mu k identityK) * mu k eligible) *
  ((mu m rngM)^256 * chance (dcond m rngM) validM 256).

lemma raw_ll (k:tapeK distr) (m:tapeM distr) :
  is_lossless k => is_lossless m => is_lossless (raw_law k m).
proof. by move=> lk lm; rewrite /raw_law !dprod_ll (dlist_ll m 256 lm) lk. qed.

lemma success_product (k:tapeK distr) (m:tapeM distr) :
  mu (raw_law k m) success =
    mu (k `*` k) (key_result Success) * mu (dlist m 256) (message_result Success).
proof. by apply (dprodE (key_result Success) (message_result Success) _ _). qed.

lemma success_mass_pair (k:tapeK distr) (m:tapeM distr) :
  0%r < mu m rngM => mu (raw_law k m) success = mass k m.
proof. by move=> p; rewrite success_product key_mass message_mass // /mass. qed.

lemma conditional_key (k:tapeK distr) :
  0%r < mu (k `*` k) (key_result Success) =>
  dmap (dcond (k `*` k) (key_result Success)) take_key = dcond k eligible.
proof.
move=> p; apply eq_distr => x.
rewrite dmap1E dcondE (@mu_eq _ _ (key_win (pred1 x))); first by move=> [a b].
by rewrite key_law; field; smt().
qed.

lemma conditional_message (m:tapeM distr) :
  0%r < mu m rngM => 0%r < mu (dlist m 256) (message_result Success) =>
  dmap (dcond (dlist m 256) (message_result Success)) take_message = valid_law m.
proof.
move=> q p; apply eq_distr => x.
rewrite dmap1E dcondE (@mu_eq _ _ (message_win (pred1 x))); first by move=> xs.
by rewrite message_law //; field; smt().
qed.

lemma conditional_inputs (k:tapeK distr) (m:tapeM distr) :
  0%r < mu m rngM => 0%r < mu (raw_law k m) success =>
  dmap (dcond (raw_law k m) success) chosen = filtered k m.
proof.
move=> q; rewrite success_product => pos.
have pk : 0%r < mu (k `*` k) (key_result Success).
+ by have := ge0_mu (k `*` k) (key_result Success); smt().
have pm : 0%r < mu (dlist m 256) (message_result Success).
+ by have := ge0_mu (dlist m 256) (message_result Success); smt().
rewrite /raw_law /success condition_pair /filtered.
by rewrite -(conditional_key k pk) -(conditional_message m q pm) dmap_dprod.
qed.
