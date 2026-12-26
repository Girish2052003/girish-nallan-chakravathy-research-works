# The folded chord problem and conditional KEM bounds

This note separates an algebraic identity, an exact agreement theorem and a conditional security theorem. See [Chord v1](CHORD.md) for the byte specification and [prior work](CHORD.md#origin-and-scope) for the boundary of the proposal.

## 1. Generated prediction experiment

Use the [Round 18 arithmetic](ARITHMETIC.md). The group is written additively. A vector denotes its class in the abelian ideal class group of $\mathbb Z[\sqrt{-p}]$. Write $A(g)$ for its Montgomery coefficient at base zero. The facts used here are freeness, unique coefficients for oriented classes, $g\star A(h)=A(g+h)$ and $A(-g)=-A(g)$. These come from the CSIDH action and its twist, as detailed in the [action notes](ARITHMETIC.md#action-and-the-two-arithmetic-checks).

1. Sample $a$ with $n$ independent coordinates uniform in $\{-8,\ldots,7\}$. Repeat until $A(a)\ne0$.
2. Draw an independent $b$ with the same coordinate law, with no rejection. Give the profile and the ordered integers $U=F(A(a)), V=F(A(b))$ to the predictor. Here $F(x)$ is the smaller of the two integer representatives of $x$ and $-x$ in the prime field.
3. Put $u=A(a+b)$ and $v=A(a-b)$. The exact target is the ordered pair

$$
T=C(u,v)=\left(F\left(\frac{u+v}{2}\right),
                 F\left(\frac{u-v}{2}\right)\right).
$$

Success means both coordinates equal the target. There are no messages, salts, hash functions or encryption oracles in this problem. Neither vector is replaced by a uniform group element. In particular, the vector sampler need not be symmetric under negation.

## 2. What the coordinates retain

**Orbit theorem.** For any odd prime $p$, the map $C$ induces a bijection from formal pairs in $\mathbb F_p^2$ modulo swap and simultaneous negation to the square $\{0,\ldots,B-1\}^2$, where $B=(p+1)/2$.

**Proof.** Write $x=(u+v)/2$ and $y=(u-v)/2$. The inverse is $(u,v)=(x+y,x-y)$. Swapping $u,v$ negates $y$ alone. Negating both negates $x,y$ together. Their composition negates $x$ alone. Thus the original four transformations become exactly the independent sign choices on $x,y$. Each coordinate has a unique folded representative, and any pair of representatives gives an original pair by the inverse linear map. This proves both directions, including zeros. A target with $j$ nonzero coordinates has $2^j$ formal preimages. $\square$

The $B^2$ possible formal labels are therefore necessary and sufficient for an encoding distinguishing every such orbit. This is a count for arbitrary field pairs. It says nothing about the frequency of labels induced by generated curves.

**Why the order matters.** Negating only $v$ exchanges the two output coordinates. For example $C(1,1)=(1,0)$ and $C(1,-1)=(0,1)$. Folding each endpoint before combining would identify these pairs. The two public roles are ordered. Exchanging $a,b$ negates $v$, so both sides must keep the recipient's convention.

**Linear classification.** Suppose an invertible linear change of two field coordinates followed by separate folding gives an ordered output invariant under swapping the inputs. Up to output order and nonzero row scalings, its rows must be $(1,1)$ and $(1,-1)$.

**Proof.** For a row $(c,d)$, invariance at $(1,0)$ forces $F(c)=F(d)$, hence $d=c$ or $d=-c$. Invertibility forces one nonzero row of each kind. Conversely, swap fixes the first type of row and negates the second. Folding removes both sign choices. There are exactly $2(p-1)^2$ such matrices. The classification is limited to this linear form of preprocessing. $\square$

## 3. Agreement and the private inverse

The sender computes $b\star U$ and the negative of $b\star(-U)$. The recipient computes $a\star V$ and $a\star(-V)$. The table lists the possible ordered inputs to $C$.

| Evaluation | Positive representative | Negative representative |
|---|---|---|
| Sender, using $U=\pm A(a)$ | $(u,v)$ | $(-v,-u)$ |
| Recipient, using $V=\pm A(b)$ | $(u,v)$ | $(v,u)$ |

For instance $b\star(-A(a))=A(b-a)=-v$. Negating this result gives the sender's second coordinate when $U=A(a)$. The other cases follow by the same action law. All four entries lie in one orbit from Section 2. If a peer coefficient is zero the two sign choices coincide, so no additional case is required. Any other vector representing the same folded public value gives the same class up to inversion by freeness. The target is therefore a function of the two public values even if the private representations are nonunique.

**Agreement.** Let $M=(\mathbb Z/B\mathbb Z)^2$. Randomized encryption uses a uniform sender tape and independent $s$-bit salt $r$, and returns the canonical packing of $(r,V,D)$ with $D=m+T$ in $M$. The private operation computes $T$ and subtracts it. This recovers $m$ for every generated key, every message and every choice of coins. No primality of $B$ is needed.

**Trapdoor injection.** Fix the public key and any coin function $G$ on $M$. The public map $E_G$ sends a message to its canonical ciphertext using $G(m)$. The private operation above is a left inverse, so $E_G$ is injective. Re-encryption checks membership in its image. This is the precise trapdoor functionality. It is an injection into a larger space. The left inverse alone does not establish one-wayness.

The [symbolic agreement checks](CHORD_VERIFICATION.md#symbolic-agreement-checks) cover the orbit equivalence and surjectivity in Section 2 and the algebra of Section 3 given the action table and canonical decoding. The model states its assumptions separately from the security premises below.

## 4. Security premises and distribution identities

Write $\epsilon_C$ for a bound on total success in Section 1 at the resources of the reduction. One may use an alternative premise $\epsilon_A$ bounding success in the **generated oriented action** experiment. This second experiment uses exactly the same sampling, provides $A(a),A(b)$ with signs intact, and asks for $A(a+b)$. The nonzero recipient condition is part of both definitions. These are separate classical or quantum premises as appropriate. No numerical value is claimed for either.

**Randomized one-way encryption.** Under independent uniform $m\in M$, translating by any fixed $T$ makes $D$ uniform. Thus even conditional on the two underlying vectors, $D$ is uniform and independent of $r$. A prediction instance extended by fresh uniform $r,D$ has exactly the public distribution of the one-way encryption game. A proposed message $m'$ is correct exactly when $D-m'=T$. Conversely a proposed pair $T'$ is correct exactly when $D-T'=m$. This preserves one-way success in either direction, charging the cost of the public samples, packing and coordinate arithmetic. The statement concerns randomized encryption before substituting $G$.

**Alternative premise.** Folding the two oriented public values gives precisely the inputs of Section 1. For a correct answer $(x,y)$, the four signed sums $\pm x\pm y$ contain $u=A(a+b)$ by the inverse map in Section 2. Choosing the two signs independently and uniformly gives the desired coefficient with conditional probability at least $1/4$, even with repeated values. This uses classical inputs and outputs, so it applies to either computational model. Consequently one can take the randomized OW-CPA bound $\eta$ to be $\epsilon_C$ or $4\epsilon_A$ at the corresponding enlarged resource budgets. No assumption on uniform ideal classes or on independence of the two hidden endpoints enters the reduction. There is no claim of equivalence to a uniform-input group problem.

## 5. Spread for every generated key

For one exponent vector fix the high three bits of each digit. Its $n$ remaining low bits give $2^n$ distinct oriented coefficients by the [low-bit lemma](SECURITY.md#step-2-a-per-key-spread-bound-for-encryption). Briefly, a nontrivial equality would give a principal integral ideal whose norm is a nonempty squarefree product of distinct listed primes. This norm is less than $p$, whereas a principal norm $x^2+py^2$ below $p$ must be a square. The same argument applies because the fields, ideal directions and per-coordinate law are unchanged.

Thus the chance of rejecting a recipient draw at zero is at most $2^{-n}$. The sender has no conditioning. Each particular $V$ has probability at most $2^{1-n}$ after folding, first conditional on the high bits and then on average. A fixed ciphertext determines both $V$ and the independent salt, even though their encodings need not be byte-aligned. For every generated public key and fixed message, the probability of any given randomized ciphertext is bounded by

$$
2^{1-n}2^{-s}=2^{-\gamma},\qquad \gamma=n-1+s=4t.
$$

This explains the salt length. It is a bound on the point mass of randomized encryption. It is neither a security rating nor a claim about a fixed derandomized encryption function. The salt enters the full re-encryption comparison.

## 6. Conditional IND-CCA and IND-CPA statement

Use the [single-recipient game and conventions](SECURITY.md#scope-of-the-claim) with Chord's message set $M$, coin space of $4n+s$ bits and 256-bit key space. The ideal functions $G$ and $H$ have independent tables indexed by the message at that recipient and profile. The [encoding](CHORD.md#hash-inputs) separates the names and binds the recipient. Dropping unused high bits of an independent uniform output gives exactly uniform coins. Public input and answer strings in the game use canonical encodings. Decapsulation is classical and excludes the challenge ciphertext. Measure KEM advantage as absolute guessing bias above $1/2$.

Apply the one-way alternatives of Hövelmanns, Hülsing and Majenz, [Corollary 2, p. 14](https://arxiv.org/pdf/2203.10182#page=14) and [Corollary 8, pp. 37–38](https://arxiv.org/pdf/2203.10182#page=37). The [source comparison](SECURITY.md#checking-the-reduction-against-the-source) explains the conventions. Section 3 gives zero failing-plaintext probability for every possible coin string. Section 4 supplies the randomized one-way bound. Section 5 establishes spread. Chord implements the full explicit-rejection transform with no abbreviated comparison.

Let $q_G,q_H$ be the two oracle query counts and $q_D$ the classical decapsulation count. Let $d,w$ be combined hash query depth and width. For positive $q_H$, the resulting classical random-oracle bound is

$$
\operatorname{Adv}_{\rm CCA}\le
(q_G+q_H+q_D+1)\eta_{\rm cl}+2q_D\,2^{-4t}.
$$

In the quantum random-oracle model with classical decapsulation the bound is

$$
\operatorname{Adv}_{\rm CCA}\le
8(d+q_D)\sqrt{w\,\eta_{\rm qu}}
+24q_D(q_G+4q_D)\,2^{-2t}.
$$

Use $\eta_{\rm cl}$ and $\eta_{\rm qu}$ from the respective models. In particular, if using the oriented premise, the factor four goes **inside** the square root in the second bound. Set $q_D=0$ for the IND-CPA KEM implications. With $q_H=0$ the ideal-game bias is zero because Section 3 gives the unique accepted ciphertext for the challenge message and the game excludes that ciphertext. The [coupling argument](SECURITY.md#no-direct-queries-to-the-key-oracle) applies directly.

**Resources.** Include all public computations, simulation costs and memory of the cited reductions. This includes the extractable compressed-oracle simulation for $q_G+q_H+q_D$ calls and reversible encryption in the quantum case. The [bounded evaluator argument](ARITHMETIC.md#a-bounded-circuit-for-the-public-encryption-function) uses the same fields here. With the recipient fixed, Chord encryption needs one action for $V$ and two for the mask, hence $24n$ reserved quotient slots with that schedule. Folding, translation and packing have bounded integer circuits. Charge all costs, including uncomputation, and allow nonuniform resources if using field-dependent advice. Exhaustive point selection is a uniform alternative at its full cost. The Python timing data give no quantum gate estimate.

**Limits.** The bounds are conditional and apply to the stated games only. They do not prove IND security for the untransformed encryption, a concrete SHAKE256 instantiation, multiple recipients, side channels, active faults or coherent decapsulation. The reference code is variable-time. Neither a proof of the computational premise nor independent external review is supplied.
