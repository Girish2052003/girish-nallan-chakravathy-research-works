# Conditional security statement

For the precise mathematical definitions, use [Chord proofs, sections 1 and 4–6](../research-isogenies/round18/CHORD_PROOFS.md). The following summarizes what must be established before applying that statement to the C90 program.

## Ideal single-recipient experiment

1. Fix a profile. Draw the recipient vector with independent uniform signed coordinates in `[-8,7]`, conditioned on a nonidentity public coefficient. The prediction premise concerns the exact generated input law. The ephemeral vector is independently sampled without that restriction.
2. Use independent ideal functions G and H for the fixed recipient and profile. G supplies the sender tape and salt. H supplies a 256-bit key. Their byte encodings bind the domain, profile, purpose, public key and message. The [framing proof](assurance/standalone/Transcript.lean) establishes separation of the two names.
3. Draw an independent uniform message in the square of folded digits. Generate the canonical challenge ciphertext and real key, and sample an independent uniform 32-byte string. A fair bit selects which key accompanies the challenge. Advantage is absolute guessing bias over one half.
4. In the chosen-ciphertext experiment classical decapsulation is available on strings other than the challenge. For chosen plaintext there are no decapsulation queries. In the quantum random-oracle model the named hash oracles may be queried in superposition. Coherent decapsulation, multiple recipients and a combined oracle spanning profiles are outside this model.

## Machine-checked classical game

[The EasyCrypt model](assurance/easycrypt/README.md) checks explicit rejection, the direct-H-query event and an exception bound. In the ideal game let `hit` be the event that the observer directly queries H at the challenge message. For any adaptive classical observer satisfying the termination conditions, the checked result is

$$
\operatorname{bias} \leq \tfrac12\Pr_{\rm independent}[\mathrm{hit}].
$$

It gives exactly zero bias when H is inaccessible. The observer may query G and request decapsulation of other ciphertexts. The proof uses the full re-encryption comparison. It does not need H outputs at different messages to be distinct.

For an implementation experiment, suppose the real-key and independent-key observations each admit a coupling to their ideal counterparts. Let the respective exceptional probabilities be $e_R$ and $e_I$. If the output bits agree outside those events, EasyCrypt bounds the increase in bias by $(e_R+e_I)/2$. The new result states what the implementation experiment must supply. The two couplings, the failure estimates and a numerical upper bound on the direct-query event remain obligations.

## Conditional implications in the written argument

The [reduction](../research-isogenies/round18/CHORD_PROOFS.md#6-conditional-ind-cca-and-ind-cpa-statement) invokes Hövelmanns, Hülsing and Majenz, [Corollaries 2 and 8](https://arxiv.org/abs/2203.10182). The premises include exact correctness, the specified randomized-encryption one-way bound `η` and the per-key spread argument. The latter uses the low-bit distinctness lemma, independent salt and canonical encoding. With `n` degrees and `s` salt bits, `n − 1 + s = 4t`. The parameter `t` labels the profile.

For positive `q_H` the written classical upper bound is

$$ (q_G + q_H + q_D + 1)\,\eta_{\rm cl} + 2 q_D\, 2^{-4t}. $$

The written quantum random-oracle upper bound is

$$ 8(d+q_D)\sqrt{w\,\eta_{\rm qu}} + 24 q_D(q_G+4q_D)\,2^{-2t}. $$

Here `q_G` and `q_H` count oracle calls, `q_D` counts classical decapsulations, and `d` and `w` denote combined hash-query depth and width. The chosen-plaintext specialization sets `q_D = 0`. The no-H-query argument is separate in the linked source. Costs include simulation, public computations, reversible evaluation, memory and uncomputation, as applicable. A bound for the underlying prediction premise must be stated at the enlarged budget for the corresponding computational model.

The external FO theorem, compressed quantum oracle and computational premise remain outside the checked classical game. The direct-query bound alone does not give the displayed numerical estimates.

## Lean checks of the conditional bounds

[Finite probability and HHM calculations](assurance/distributions/README.md) formalize the numeric substitutions, conditional spread, the zero-failure statement for total honest operations, and monotonicity under explicit bounds. They check the two formulas above, including the square-root exponent and the position of the optional factor four, given the corresponding external inequalities and the hypothesized one-way bound. The QROM calculation does not implement a quantum oracle or reprove Corollary 8.

The same package checks a finite version of EasyCrypt’s table initialization. The pairing is mathematical. The checkers run independently. Both models distinguish arbitrary deterministic SHAKE output from an independent ideal table.

## Queries before and after the challenge

The [on-demand EasyCrypt experiment](assurance/easycrypt/TwoStage.ec) also allows adaptive calls before the reveal. Let $D$ denote a direct H query at the challenge message at either stage and $E$ a pre-reveal decapsulation query at the future challenge ciphertext. The latter is impossible in CPA mode. Under the game and coupling assumptions [listed here](assurance/easycrypt/README.md), the bounded-game bias is at most

$$
(\Pr_{\rm independent}[D]+\Pr_{\rm independent}[E]+\epsilon_{\rm real}+\epsilon_{\rm independent})/2.
$$

This is a classical bound on explicit events. It does not evaluate these probabilities, supply the two implementation couplings or justify quantum oracle access.

## Single attempt with a private setup decision

The [third EasyCrypt program](assurance/easycrypt/Failure.ec) admits an arbitrary joint law of world and challenge message. Unsuccessful setup gives a fixed response before the observer starts. Each receiver decision uses deterministic recovery, an optional failure gate and the same full re-encryption comparison, independently of H. In this experiment let $E'$ be a pre-reveal CCA request that would return H of the challenge message. Write $S$ for successful setup. The [checked result](assurance/easycrypt/README.md#one-attempt-with-local-failures) is

$$
\operatorname{bias} \leq \tfrac12\Pr_{\rm independent}[D\cup E'] \leq \tfrac12\Pr[S].
$$

Here $E'$ implies $E$. In CPA mode $E'$ is empty. This bound applies directly to the modeled failure policy. A different experiment, including one that reveals several failure reasons or starts the observer before setup succeeds, requires another justification. The value of the event probability remains open. This statement gives no estimate of practical security.

### Evidence for H-independent decisions

[The Lean and C results](c90/verification/decision/README.md) address the requirement that the recovery and acceptance decision not depend on the H output. In the functional model a checked reply is the H value of the accepted candidate or a single rejection. After reveal, a change to H at the selected message cannot change a permitted reply. This uses full ciphertext equality. The C harnesses check paired executions with arbitrary H results while holding the other helper outcomes and inputs fixed. They do not prove that the entire environment, including the implementation of each helper and the observable timing, meets this condition.

## The exact sampler-only error

Write $z$ for the probability of an identity recipient in one ideal raw draw. For the message, let $L$ be the size of the masked raw space and $M$ the cardinality of the message set. Define $r=((L-M)/L)^{256}$. Under the profile and low-bit hypotheses, with independent uniform bytes, total arithmetic, an explicit abort outcome and both pools as specified, the [joint sampler proof](assurance/distributions/Experiment.lean) gives

$$
\operatorname{TV}=1-(1-z^2)(1-r).
$$

The abort event attains this difference. The bound $2^{-2n}+2^{-256}$ uses [conditional low-bit injectivity](assurance/spread-certificate/README.md) for the recipient count and the masked message width bound. This is a sampling statement. It supplies no bound on computational prediction or on action failures. A common fixed reply on abort scales guessing bias by the joint success probability only in the [restricted observation model](assurance/distributions/Initialization.lean).

## Why this build needs additional justification

The ideal transform assumes total honest encryption and exact decapsulation. The C program has two recipient draws, a 256-candidate message pool, 56 action rounds, and explicit local failure codes. Even if each successful test transcript matches exactly, the distribution conditioned on passing all these gates need not equal the ideal distribution. A transfer argument must model the failure events, any retries and any observable differences. The [counting proof](assurance/sampling/README.md) and [distribution proofs](assurance/distributions/README.md) isolate uniform sampling and show how an additional exception probability would enter under a specified coupling. No concrete SHAKE256 ideality theorem, deployment claim, external certification or numerical prediction guarantee is supplied.

## From independent bytes to a classical two-stage bound

The [additional EasyCrypt development](assurance/game-lift/README.md) starts at independent finite byte buffers. Equal-width slicing has the distribution of independent draws. The model checks the recipient's two trials and the full 256-row message scan. A callback failure during a later trial can cancel an earlier choice. Selection of a successful recipient conditions the raw distribution on eligibility, which includes completion of the required action.

Let $P$ denote the probability that the two pools produce eligible rows. Let $M$ be the number of messages and $q_D$ the allowed number of pre-reveal decapsulation requests in the defined game. Write $Q_H$ for the event that the observer directly queries H at the selected message in the independent lazy experiment. For the setup and oracle interfaces in [Entropy.ec](assurance/game-lift/Entropy.ec), `byte_two_stage` establishes

$$
\frac12\left|\Pr[\mathrm{response}=1\mid b=1]-
\Pr[\mathrm{response}=1\mid b=0]\right|
\le \frac{P}{2}\left(\Pr_{\mathrm{independent}}[Q_H]+\frac{q_D}{M}\right).
$$

The pre-reveal term uses uniform conditional message atoms under the byte law and the specified injective decoder. The direct-query term still needs a bound. The result requires the separated kernel, losslessness and positive-probability hypotheses in the [game proof](assurance/game-lift/README.md). It fixes an explicit-rejection observation channel and a setup policy. A failed private setup ends the experiment before the observer starts.

If the raw masked row has $L$ equally likely values, $M \le L \le 2M$ and every read succeeds, the message pool exhausts with probability $(1-M/L)^{256}\le 2^{-256}$. This calculation concerns only the sampling step. It supplies no bound on action completion, total decapsulation failure, adversarial advantage or concrete bit strength. The C source checks and typed provider proofs constrain the implementation of this experiment. Transferring its conclusion to a complete executable, an actual entropy source, SHAKE256 or a quantum oracle remains conditional.
