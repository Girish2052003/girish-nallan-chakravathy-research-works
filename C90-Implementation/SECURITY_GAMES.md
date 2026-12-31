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

## Why this build needs additional justification

The ideal transform assumes total honest encryption and exact decapsulation. The C program has two recipient draws, a 256-candidate message pool, 56 action rounds, and explicit local failure codes. Even if each successful test transcript matches exactly, the distribution conditioned on passing all these gates need not equal the ideal distribution. A transfer argument must model the failure events, any retries and any observable differences. The [sampling proof](assurance/sampling/README.md) isolates only the uniform-pool portion. No concrete SHAKE256 ideality theorem, deployment claim, external certification or numerical prediction guarantee is supplied.
