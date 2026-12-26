# Predicting a polynomial from two pairs of sign classes

## The question

Suppose two people each publish two curve coefficients. A coefficient and its negative have the same public encoding. Each person keeps the two actions used to produce their own coefficients. Can they compute a common field element despite the four missing signs?

The construction below gives an exact yes. It also poses a separate computational question. **Given just the two public pairs and a fresh evaluation point, predict that field element.** This is the assumption left open by the [KEM proof](SECURITY.md). The experiment contains no encryption, decryption, hashes or message.

## Objects and distribution

Fix a [profile](SPEC.md) with label $t$, field prime $p$, and $n$ small primes. Write the abelian ideal class group of $\mathbb Z[\sqrt{-p}]$ additively. Let $A(g)$ denote the unique Montgomery coefficient of the class action of $g$ on the base curve with coefficient zero. We use the CSIDH facts that the action is free and that $A(-g)=-A(g)$ in $\mathbb F_p$. Section [Arithmetic](ARITHMETIC.md) specifies the choices.

Write $L(g)=\min(A(g),p-A(g))$ using least nonnegative integer representatives. The quadratic twist interchanges the two lifts. In particular $L(0)=0$. Define $f(g)=A(g)^2$ in the field. Thus $f(-g)=f(g)$.

1. Draw two independent recipient vectors $a_0,a_1$ with every coordinate independent and uniform in $\{-8,\ldots,7\}$. A vector denotes the class represented by its small-prime ideal product. Resample the pair until both $L(a_i)$ are nonzero and distinct. Let $U=(L(a_0),L(a_1))$.
2. Draw independent sender vectors $b_0,b_1$ with the same coordinate law and **no conditioning**. Set $V=(L(b_0),L(b_1))$.
3. Draw $r$ uniformly from the integers $0\le r<2^{4t}<p$, independently of the vectors. Give the profile, $U,V,r$ to the predictor.

The two entries in a pair are ordered. No part of the proof replaces the small exponent distribution by uniform classes.

## The target

Index a rectangle in row-major order by $e=2i+j$, with $i,j\in\{0,1\}$. Each cell contains two squared coefficients

$$
u_e=f(a_i+b_j),\qquad v_e=f(a_i-b_j).
$$

Write $s_e=u_e+v_e$, $q_e=u_ev_e$ and $d_e=u_e-v_e$. The four cells together determine

$$
C=\prod_{e=0}^{3}d_e,\qquad
P(X)=C+\sum_{e=0}^3\left(s_e X^{2e+1}+q_e X^{2e+2}\right).
$$

The requested answer is exactly $T=P(r)\in\mathbb F_p$. The success event is equality, with no partial credit. Call the experiment **cycle prediction**. Its input distribution and output are the subject of this proposal. Its mathematical building blocks have [prior work](RELATED.md).

## Why a private action suffices

Applying $b_j$ to the two curves with coefficients $U_i$ and $-U_i$ and squaring their outputs gives the two cell values. If the recipient's lift is reversed, their order swaps across the whole row. Similarly the recipient applies $a_i$ to the curves with coefficients $V_j$ and $-V_j$. A reversed sender lift swaps a whole column. The sign of $a_i-b_j$ versus $b_j-a_i$ disappears upon squaring.

A swap leaves $s_e$ and $q_e$ unchanged and negates $d_e$. Each row or column flip changes two signs. Their product $C$ survives all flips. This holds even with zero differences or repeated public entries. Freeness and unique representation ensure that any two underlying actions giving the same encoded public coordinate differ at most by inversion as group elements. Thus $P$ is a well-defined function of the published pairs. Both private evaluation routes compute it with eight actions.

The recipient's private vectors enable decryption by subtracting $T$ from a masked message. This is a private evaluation method. There is no claim of a trapdoor permutation, unique exponent vector or established public one-wayness.

## What the cycle contributes

Four unordered pairs alone forget the relative order around the rectangle. As a numerical example over $\mathbb F_{419}$ take the four formal cells $(1,4),(9,16),(25,36),(49,64)$. Swapping just the first cell preserves every sum and product but changes the sign of a nonzero $C$. The two polynomials therefore differ at **every** evaluation point. The example is about the algebra of the cells. It makes no claim that both arrays occur under the sampler.

**Proposition 1.** Over any field of odd characteristic the nine coefficients of $P$ distinguish exactly the orbits of ordered four-cell arrays under row and column swaps of the two values in each affected cell.

*Proof.* The sum and product determine an unordered pair as the roots with multiplicities of $Y^2-s_eY+q_e$. The allowed patterns of swap bits are $h_{ij}=\alpha_i+\beta_j$ modulo two. They are exactly the even-parity patterns. Indeed take $\alpha_0=0$, $\beta_j=h_{0j}$ and $\alpha_1=h_{10}+\beta_0$. Parity forces the last bit. If no pair is repeated, equality of $C$ forces even parity since $C\ne -C$. Otherwise changing the swap bit at any equal pair corrects the parity without changing the array. Invariance gives the converse. $\square$

**Proposition 2.** For formal cell variables over this field the invariant polynomial ring has the presentation

$$
\mathbb F[s_0,q_0,\ldots,s_3,q_3,C]\Big/
\left(C^2-\prod_{e=0}^3(s_e^2-4q_e)\right).
$$

*Proof.* The change from $(u_e,v_e)$ to $(s_e,d_e)$ is invertible. A monomial in the differences is invariant precisely when the exponent parity is constant on all four edges. This follows by testing every two-edge sign flip, and the action is diagonal on monomials. Even monomials lie in the polynomial algebra on $s_e,d_e^2$. Odd ones are $C$ times even monomials. These two types have disjoint support, so after using the displayed relation to reduce the degree in $C$ to at most one, no further relation remains. Substitute $d_e^2=s_e^2-4q_e$. $\square$

The same argument on a bipartite graph says the edges with odd exponents must have even degree at every vertex. They decompose into cycles. A tree has no such nonempty edge set. The rectangle is the smallest simple bipartite graph that supports a term of this type. This explains the choice of two coordinates on each side.

**Proposition 3.** For two *fixed*, inequivalent formal arrays chosen independently of $r$, the probability of equal evaluations is at most $8/2^{4t}$. The difference polynomial is nonzero by Proposition 1 and has degree at most eight. There are $2^{4t}$ distinct challenges in the field. $\square$

These propositions distinguish formal data and prove agreement. They give no bound on predicting $T$ from $U,V,r$. A single evaluation need not preserve the whole orbit, and no entropy or independence assumption about the nine coefficients follows from this analysis.

## Counting the orbits and checking the formulas

For a field of odd size $Q$, let $k$ count the cells whose two entries differ. There are $Q$ choices for an equal pair and $D=\binom{Q}{2}$ choices for an unordered unequal pair. The number of orbits in each stratum is

$$
N_k=\binom{4}{k} Q^{4-k}D^k
\begin{cases}
1 & 0\le k<4,\\
2 & k=4.
\end{cases}
$$

To see this, fix the positions of the $k$ unequal cells and all four unordered pairs. If any cell has equal entries, a swap there leaves the array unchanged. It can therefore restore even swap parity for any desired orientation of the unequal cells. All $2^k$ orientations lie in one orbit. When all four cells have unequal entries, the 16 orientations split into two orbits of size eight by parity. This uses the row and column generators alone. It does not depend on the polynomial coefficients.

Thus every orbit at index $k$ has size $2^{\min(k,3)}$. Summing the $N_k$ gives $(Q^8+6Q^6+Q^4)/8$. This also follows by averaging the fixed-array counts of the identity, the six two-cell swaps and the four-cell swap. The [orbit tests](test_orbits.py) independently traverse connected components using only the two row and two column flips. They then check that the coefficient tuple labels each component uniquely.

### Finite grids over the three profile fields

There is a way to check the polynomial identities over each large field without enumerating every formal array. For two polynomials with individual variable degrees bounded by $d_1,\ldots,d_n$, equality on a Cartesian grid of $d_i+1$ distinct values per variable implies equality everywhere. Indeed, fix all but one variable at grid points. The difference vanishes identically in the remaining variable by the univariate root bound. Extend one coordinate at a time until the entire domain is covered.

* Each of the eight cell entries has degree at most one in the displayed $P(r)$ and in the reference implementation's product, sums and Horner evaluation. The challenge has degree at most eight. Compare the direct sum of powers to the implementation on $\{0,1\}^8\times\{0,\ldots,8\}$, giving 2,304 evaluations per field.
* In the relation $C^2=\prod_e(s_e^2-4q_e)$ each entry has degree at most two on each side. Check it on $\{0,1,-1\}^8$, giving 6,561 evaluations per field.

These degree statements follow by inspection of [the current arithmetic](cycle_kem.py). The grid argument relies on those degree bounds and field arithmetic. A future implementation with data-dependent branches or different formulas would require reviewing them again. These tests cover the formal polynomial identities only. They do not prove the distributional security assumption or verify the entire implementation.

## Small worked example

Take $p=419$ with the primes $3,5,7$. All arithmetic below is modulo 419. The recipient uses $(1,0,0)$ and $(0,1,0)$. The sender uses $(0,0,1)$ and $(1,-1,1)$. Their raw coefficients are $(158,199)$ and $(75,275)$. Only the last changes under sign encoding, because $419-275=144$. The two public pairs are therefore $(158,199)$ and $(75,144)$.

| Cell | Sender computes | Recipient computes |
|---|---|---|
| Row 0, column 0 | $(205,225)$ | $(205,225)$ |
| Row 0, column 1 | $(178,28)$ | $(28,178)$ |
| Row 1, column 0 | $(343,28)$ | $(343,28)$ |
| Row 1, column 1 | $(205,36)$ | $(36,205)$ |

Column 1 has reversed order. In the first cell the sum is $430\bmod419=11$ and the product is $46125\bmod419=35$. The product of all four differences is $202$ on both sides. Reading coefficients from degree zero to eight gives

$$
(202,11,35,206,375,371,386,241,257).
$$

At $r=37$ both sides get $P(37)=10$. For the randomized encryption step only, take $m=414$. The transmitted body is $(414+10)\bmod419=5$. The receiver computes $(5-10)\bmod419=414$. This example chooses the sender tape directly to explain the mathematics. Actual encapsulation derives that tape and the challenge from $G(m)$.

### The same message with the KEM hash inputs

Keep the recipient and $m=414$. For this small test only, use label zero, a three-byte tape, a one-byte challenge and two bytes each for an ordered pair or a field element. Use the [specified hash inputs](SPEC.md#functions). The public key is `8263` in hex and the message encodes as `019e`. The four bytes of $G(m)$ are `1b2751c2`. Thus the sender uses $(-7,-6,-3)$ and $(3,-1,-7)$ with $r=194$.

The sender pair is $(29,40)$, encoded as $210\cdot29+40=6130$, or `17f2`. The mask is now $321$. This gives $D=(414+321)\bmod419=316$ and the ciphertext `17f2c2013c`. The receiver recovers $414$ by subtracting $321$ modulo $419$. The [agreement test](test_agreement.py) checks this computation and every other message for this recipient. Label zero is reserved here for the finite example and is unavailable through the public constructor.
