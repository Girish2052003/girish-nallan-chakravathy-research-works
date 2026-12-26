# Conditional security of Round 18

**Status.** The protocol has exact mathematical correctness. The following implication is conditional on [cycle prediction](PROBLEM.md) for the stated generated inputs and on ideal hashes. There is no numerical bound here on an observer's success in the prediction experiment. In particular none of the labels gives a demonstrated security level.

## Scope of the claim

Use a single honest recipient. A challenger samples a fresh key pair and encapsulation, then supplies the public key, challenge ciphertext and either the encapsulated key or an independent uniform 32-byte string with equal probabilities. Measure advantage as absolute guessing bias above $1/2$. For IND-CCA the observer can adaptively request classical decapsulations of any other byte string. For IND-CPA omit these requests. This is the game of Hövelmanns, Hülsing and Majenz (HHM), [Definition 3 and Figure 5](https://arxiv.org/pdf/2203.10182#page=8).

The ideal functions $G$ (coins) and $H$ (key) are independent random functions on $\mathbb F_p$ for the given profile and recipient. In the quantum random-oracle model (QROM) queries to them may be in superposition. Lengths and prefixes in the [specification](SPEC.md) distinguish their domains. For this single-key theorem one can fix the honest public key and use its two oracle slices. Independent unused slices contribute no information about either. The proof does not treat the real SHAKE256 function as a proven random oracle.

## Step 1. Randomized encryption and the prediction experiment

Define a public-key encryption scheme on the message space $\mathbb F_p$ using the same key generator. Its independent uniform coins are $n$ bytes of sender exponents and $4t$ bits of challenge. Encryption outputs $(V,r,D)$ with $D=m+P(r)\pmod p$. The receiver computes the same value of $P(r)$ by the [row and column identity](PROBLEM.md) and subtracts it. This works for **every** key output by key generation, every message and every coin tape, including repeated or identity ephemeral entries. Decoding the canonical serialization never changes an honest ciphertext. Consequently the failing-plaintext advantage for the derandomized scheme is zero, even when its coins are selected by $G$.

Let $\epsilon$ denote an upper bound on the **total success probability** of cycle prediction at the relevant resource budget. Under a uniform independent message the joint law of $(U,V,r,D)$ is exactly the law of a prediction instance extended by one independent uniform $D\in\mathbb F_p$. A message answer $m'$ is correct if and only if $D-m'$ is the target value. A target answer $T'$ is correct if and only if $D-T'$ is the message. These are inverse changes of output coordinates. Thus the randomized scheme's one-way chosen-plaintext (OW-CPA) success is bounded by $\epsilon$, charging for one field sample, encoding and subtraction. No decisional assumption, uniformity of $P(r)$ or additional hash for the field mask is required. This argument alone gives no IND-CPA theorem for the raw randomized encryption.

## Step 2. A per-key spread bound for encryption

An encryption scheme is $\gamma$-spread if the probability of any fixed ciphertext under uniform coins is at most $2^{-\gamma}$ for every public key and fixed message. The public $r$ alone gives $\gamma=4t$. For these profiles we can also count the low bits of the two sender vectors.

**Lemma.** Condition on the upper three bits of each nibble of one sender vector. Its $n$ independent low bits produce distinct *oriented* coefficients.

*Proof.* If two distinct patterns gave the same coefficient, freeness would imply that their ideal quotient class is principal. Cancel common ideal factors and represent each negative unit exponent by the conjugate prime ideal, since $\mathfrak l\overline{\mathfrak l}=(\ell)$. These are invertible split ideals of odd prime norm away from the conductor. The resulting integral principal ideal has norm $N$ equal to a nonempty squarefree product of distinct primes dividing $(p+1)/4$. Thus $1<N<p$. Its generator belongs to $\mathbb Z[\sqrt{-p}]$, so $N=x^2+py^2$ for integers $x,y$. The strict upper bound forces $y=0$, contradicting squarefreeness. $\square$

A sign class merges at most two oriented coefficients. The probability of any specified encoded coefficient is therefore at most $2^{1-n}$ after conditioning and hence unconditionally. The two vectors are independent and ordered. The header includes both encoded coefficients and the independent challenge verbatim. Each ciphertext fixes its header, so

$$
\gamma=4t+2(n-1).
$$

| Label | $n$ | Challenge bits | Proved spread exponent |
|---:|---:|---:|---:|
| 128 | 75 | 512 | 660 |
| 192 | 104 | 768 | 974 |
| 256 | 131 | 1024 | 1284 |

The same per-coordinate bound shows that the recipient rejects a sampled pair with probability at most $3\cdot 2^{1-n}$, by two zero events and one equality event. Recipient conditioning has no effect on the independent sender tape. Spread is a bound on ciphertext point masses. It is not a work factor.

## Step 3. Encapsulation

Apply HHM's explicit-rejection $FO_m^\perp$ transform with a uniform field message, $G(m)$ as the full encryption tape, $H(m)$ as the key and an exact re-encryption comparison. Both hash names refer to the profile and recipient slice above. The implementation first recomputes the *header*. When this matches, the body for the recovered message must also match, since the evaluation is a function of the two encoded pairs and $r$. If the header differs, the complete ciphertext necessarily differs. [The specification](SPEC.md) proves the optimization for every input, including a different tape that produces the same header.

Let $q_G,q_H$ count queries to the two ideal functions, let $q_D$ count classical decapsulation queries, and put $q=q_G+q_H$. Let $d,w$ be the combined hash query depth and width. Use the same query conventions as HHM. The statements below use the one-way branches of [Corollary 2, p. 14](https://arxiv.org/pdf/2203.10182#page=14) and [Corollary 8, pp. 37–38](https://arxiv.org/pdf/2203.10182#page=37) of *Failing Gracefully*.

**Classical random oracles.** An upper bound on KEM guessing bias is

$$
(q+q_D+1)\epsilon_{\rm cl}+2q_D\,2^{-\gamma}.
$$

**Quantum random oracles and classical decapsulation.** An upper bound on KEM guessing bias is

$$
8(d+q_D)\sqrt{w\,\epsilon_{\rm qu}}
+24q_D(q_G+4q_D)\,2^{-\gamma/2}.
$$

For a bound covering no oracle calls one may always pad a distinguisher with one ignored query. Bounds can be capped at $1/2$. In either formula, putting $q_D=0$ gives the corresponding IND-CPA implication. In particular the quantum claim does not allow coherent decapsulation.

*Justification.* Step 1 sets HHM's failure term to zero. Step 2 supplies their every-key spread hypothesis. The one-way success term is at most the cycle prediction success at the resources of the reduction by the exact distribution identity in Step 1. Substitution gives the two expressions. The values $\epsilon_{\rm cl}$ and $\epsilon_{\rm qu}$ are separate premises for the specified computational models. The theorem makes no claim that either is small for any of the three fixed profiles.

**Resource accounting matters.** Include all public encryption, simulation and memory costs in the predictor's budget. In the QROM this includes the extractable compressed-oracle simulation in HHM Corollary 8 with $q_G+q_H+q_D$ queries and its reversible evaluations of encryption. Encryption for fixed coins denotes the unique mathematical function. The [bounded circuit lemma](ARITHMETIC.md) gives an exact nonuniform evaluator with polynomial size in the stated parameters, using fixed public advice. Charge its full cost and allow nonuniform resources in the prediction premise when using this route. An exact uniform circuit can instead use exhaustive point selection at its full cost. No gate count or efficient uniform simulation is claimed. The classical and quantum statements are therefore implications at the resources of the cited reductions. They give no numerical security estimate for SHAKE256 or for the implementation.

## Scope left open

This work does not deduce cycle prediction from standard CSIDH assumptions. In particular, a theorem about hashing individual action outputs does not establish a theorem about a field polynomial of them. The protocol is a new candidate on an existing mathematical platform. It has no proof for multiple recipients, malicious key generation, timing observations, fault leakage, or for a deployed protocol. Do not protect real data with the code.
