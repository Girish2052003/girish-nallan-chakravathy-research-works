# Arithmetic and implementation checks

The reference action follows Castryck, Lange, Martindale, Panny and Renes, [CSIDH](https://joostrenes.nl/publications/csidh.pdf), in particular Theorem 7, Proposition 8 and Algorithms 1–3. The code works with smooth supersingular Montgomery models $E_A:y^2=x^3+Ax^2+x$ over the [specified prime fields](SPEC.md). All have $p\equiv3\pmod8$.

## An integer certificate for each field

The same trace witness $a=6$ works for all three parameter lists. The verifier `certify` in [action.py](action.py) first checks that the listed small factors are distinct odd primes by trial division. Write $N=4\prod\ell_i-1$ before its primality has been established. Let $V_k$ be the trace of the $k$th power of a determinant-one matrix of trace $a$, taken modulo $N$. The recurrence starts with $V_0=2,V_1=a$ and uses

$$
V_{2k}=V_k^2-2,\qquad V_{2k+1}=V_kV_{k+1}-a.
$$

Check $\gcd(a^2-4,N)=1$ and $V_{N+1}=2$. Accumulate the product $M$ of distinct listed primes satisfying

$$
\gcd(V_{(N+1)/\ell_i}-2,N)=1.
$$

Stop successfully only when $M>\lfloor\sqrt N\rfloor+1$.

**Why this proves primality.** For any prime divisor $s$ of $N$, the two distinct eigenvalues modulo $s$ are $\lambda,\lambda^{-1}$ in $\mathbb F_{s^2}$. The trace equals 2 exactly when $\lambda^k=1$, since $x+x^{-1}=2$ implies $(x-1)^2=0$. The order of $\lambda$ divides $N+1$ and is divisible by every counted $\ell_i$. Frobenius fixes $\lambda$ or sends it to its inverse, so its order divides $s-1$ or $s+1$. Thus $M\le s+1$ for every prime divisor $s$. A composite $N$ would have some $s\le\lfloor\sqrt N\rfloor$, a contradiction. This certificate uses only public integer arithmetic.

## A second witness using pairs of integers

[check_primes.py](check_primes.py) reconstructs the specified prime lists with a sieve. It uses no project imports. It works in the ring of pairs $x+iy$ modulo $N$ with $i^2=-1$ and checks a different witness

$$
g=(3+4i)/5,\qquad g\bar g=1.
$$

Here $5$ is invertible modulo each candidate. The checker verifies $g^{N+1}=1$ as a pair. It then evaluates $g^{(N+1)/q}=x_q+iy_q$ for every listed odd prime $q$. The root of the computation holds $g^4$. At each split of a list into halves, raise the parent value to the product of primes in the opposite half. The value for a sublist $S$ therefore has exponent $(N+1)/\prod_{q\in S} q$. At each leaf count the prime $q$ only when

$$
\gcd\big((x_q-1)^2+y_q^2,N\big)=1.
$$

**Proof.** Suppose $s$ is any prime divisor of $N$. It is odd. Choose a square root of $-1$ in $\mathbb F_{s^2}$ and use it to interpret the pairs in that field. Frobenius fixes this root or negates it, so it sends $g$ to itself or its inverse. Thus the order divides $s-1$ or $s+1$. The pair identity shows the order also divides $N+1$. Each counted norm is nonzero modulo $s$, so the corresponding power cannot be one. This forces every counted $q$ to divide the order. The primes are distinct. Their product exceeding $\lfloor\sqrt N\rfloor+1$ proves primality by the same divisor bound as above. Failing to reach that threshold is inconclusive.

For any power $x+iy$ of this norm-one element, the trace is $2x$ and $(x-1)^2+y^2=2-2x$ modulo $N$. The [cross-check](test_primes.py) evaluates every leaf again by the original trace recurrence using the new trace $6/5\bmod N$. This comparison is separate from the standalone proof. The two certificates use the same order criterion with different witnesses and arithmetic implementations.

## Which curves are accepted

For canonical $A$, require $A^2-4$ to be a nonsquare. This excludes singular curves and leaves $(0,0)$ as the only rational point of order two. For $p\equiv3\bmod 8$, the CSIDH orbit has this property. The same holds for the twist. For each tested nonzero abscissa $x$, there is a point on one of these two curves. The ladder checks that multiplication by $p+1$ kills that point.

For an odd prime $\ell$ in the list, a nonzero $[(p+1)/\ell]P$ then proves that $\ell$ divides the order of the curve or of its twist. Either implies divisibility for both, since their orders sum to $2(p+1)$. The recursive routine collects distinct such primes. Its input has cofactor $4$ times the product of primes already counted at the start of this traversal. At a leaf, all other odd factors have been applied. Once the accumulated divisor $D$ exceeds $2\sqrt p$, Hasse's bound confines the curve order to an interval whose only multiple of $D$ is its center $p+1$. This centered-interval argument explains the threshold used here.

For honest inputs the odd factors occur with multiplicity one in the group order. An order-$\ell$ point exists for each. Scanning $x=2,\ldots,p-1$ suffices, since $x=0$ has order two and points above $x=1$ double to $(0,0)$. Thus the verifier is complete. Its exhaustive fallback is a mathematical termination argument, with no promise of a short worst-case runtime.

## Action and the two arithmetic checks

For each odd $\ell_i$ the positive ideal is $(\ell_i,\pi-1)$ with Frobenius $\pi$ and $\pi^2=-p$. Its conjugate represents the negative direction. Select a point on the curve for a positive step or a point in the opposite Frobenius eigenspace for a negative step. For each batch the auxiliary point order divides a squarefree product of the selected primes. Multiplying by the product excluding $\ell$ isolates its $\ell$-part. If that part vanishes, skip this prime for this batch. Otherwise use it for the degree-$\ell$ quotient, transport the auxiliary point and decrement the magnitude of the exponent. The skipped or removed prime no longer occurs in that point's order. Every nonzero generator in the indicated eigenspace defines the same kernel. Random choices affect timing and ordering, while the result is fixed by the class action.

The twist of $E_A$ is represented by $E_{-A}$ since $-1$ is a nonsquare. Twisting interchanges the two Frobenius directions and fixes the base coefficient zero. Thus $A(-g)=-A(g)$, including at the base. See [Sanso, Lemma 2.1](https://eprint.iacr.org/2022/847.pdf#page=2).

* [action.py](action.py) uses the Edwards ratio $d=(A-2)/(A+2)$. With one projective abscissa $(X_i:Z_i)$ per opposite pair in the nonzero kernel, its image is $d^\ell(\prod_i (X_i-Z_i)/(X_i+Z_i))^8$. See [How to Construct CSIDH on Edwards Curves](https://eprint.iacr.org/2019/843.pdf).
* [check_vectors.py](check_vectors.py) uses the Montgomery expression $\tau(A-3\sigma)$ from [CSIDH, p. 26](https://joostrenes.nl/publications/csidh.pdf#page=26), deterministic rational kernels, and twisting for negative exponents. It starts at the base with known sums and differences of the **published test vectors**. Its own projective ladder starts with infinity and the input point. It uses the direct coefficient $A$ for doubling and the coordinate products for differential addition, as detailed below.
* [test_small_action.py](test_small_action.py) uses neither ladder nor ratio. It enumerates affine points, evaluates Vélu sums on both signs and fits the quotient equation on the images. These tests are confined to $p=419$.

### Point arithmetic in the standalone checker

For $P=(X:Z)$ in projective abscissas, the checker doubles using

$$
x(2P)=\big((X^2-Z^2)^2 : 4XZ(X^2+AXZ+Z^2)\big).
$$

For $Q=(U:V)$ and a known finite, nonzero difference abscissa $x(P-Q)=(D:E)$, it computes

$$
x(P+Q)=\big(E(XU-ZV)^2 : D(XV-ZU)^2\big).
$$

These are the Montgomery doubling and differential addition identities written without the reference code's intermediate sums and differences. The first follows by substituting the tangent slope in the affine group law. The second follows from multiplying the abscissas obtained with the two signs of the chord slope and clearing denominators. The ladder retains consecutive multiples of the input point. A zero bit sends their indices $(j,j+1)$ to $(2j,2j+1)$ and a one bit to $(2j+1,2j+2)$. Infinity and the point of order two are handled before the loop. The [small-field comparison](test_counting.py) checks this computation against repeated affine addition with non-unit projective scales.

## A bounded circuit for the public encryption function

The QROM proof requires an exact function of the given coins. Random auxiliary searches in a reference program do not themselves give a bounded reversible circuit. Here is an existence argument for a **nonuniform** circuit, meaning one with fixed, public, field-dependent advice.

For a fixed valid coefficient, a fixed sign and a fixed listed $\ell$, a uniform field abscissa is useful if it has this sign and its point survives multiplication by $(p+1)/\ell$. In the group of order $p+1$ the fraction of points with nonzero $\ell$-part is $1-1/\ell$. None is fixed by negation. Pairing each with its negative gives exactly $(p+1)(1-1/\ell)/2$ useful abscissas. This holds for either sign. The success probability is at least $1/3$.

There are at most $2np$ triples of coefficient, sign and prime. A list of $k$ independent abscissas misses at least one triple with probability at most $2np(2/3)^k$. For

$$
k=2(\operatorname{bitlen}(p)+\operatorname{bitlen}(2n)+s)
$$

this is below $2^{-s}$ because $(2/3)^2<1/2$. Taking $s=0$ proves the existence of a single list covering **every** triple. Fix one such list as advice. For each prime reserve eight steps, including inactive steps, scan the list to select the first useful kernel, and apply the quotient when required. An encryption uses ten actions and at most $80n$ reserved steps. The scan and point operations take polynomially many bit operations in $n,\log p,\max\ell_i$ and $k$. A reversible circuit can retain intermediate values, copy out the result and uncompute. The honest recipient key is fixed, so the encryption circuit need not validate arbitrary recipient keys.

This proves a size bound with advice independent of the key. It gives no practical circuit cost, efficient deterministic algorithm for finding universal advice or constant-time guarantee. The [conditional theorem](SECURITY.md) must charge the circuit cost and allow nonuniform resources if this implementation is used. Alternatively exhaustive coefficient-specific point selection gives a finite uniform evaluator at its full cost. The Python program uses neither circuit.

### Exact lengths for the advice list

For existence alone, the union bound above only needs to be strictly below one. Let $k_0$ be the first nonnegative integer for which

$$
2np\,2^{k_0}<3^{k_0}.
$$

The ratio of successive bounds is $2/3$. Thus it suffices to check this inequality at $k_0$ and its failure at $k_0-1$. The [integer tests](test_advice.py) do both without rounding. The resulting lengths improve the sufficient values from the bit-length formula at $s=0$. Shorter covering lists may exist.

| Label | Bit-length formula | $k_0$ | Reserved quotient slots | Candidate inspections |
|---:|---:|---:|---:|---:|
| 128 | 1,056 | 901 | 6,000 | 5,406,000 |
| 192 | 1,570 | 1,341 | 8,320 | 11,157,120 |
| 256 | 2,078 | 1,774 | 10,480 | 18,591,520 |

The two actions for the sender pair and two per cell for four cells give ten actions. Each has $n$ coordinates and each exponent has magnitude at most eight. This gives $80n$ slots. Scanning the same $k_0$ entries once per slot gives the last column. These are counts for this mathematical schedule before uncomputation. They exclude validation of the fixed recipient key. No full-size advice list, gate count or timing estimate is supplied.

**Making inactive slots well defined.** For exponent $e$ choose the negative direction if $e<0$ and the positive direction otherwise. At each slot scan all entries, keeping the first with the required sign and a nonzero cofactor multiple. Here nonzero means a point other than infinity. Abscissa zero can be discarded since it gives a point of order two. A covering list guarantees a valid kernel even for $e=0$. Compute the quotient from that selected kernel, then keep the new coefficient exactly when the slot index starting at zero is less than $|e|$. Both possible coefficients are valid. Induction over the eight slots gives precisely the required number of signed steps. The same argument applies successively to every prime because coverage holds for every intermediate coefficient.

**Finite witness.** At $p=419$ the ordered list $2,3,\ldots,13$ covers all 27 valid coefficients, both signs and all three primes. For $(A,\mathrm{sign},\ell)=(9,+1,7)$ and $(40,-1,3)$ the first useful entry is 13. This shows why dropping the final entry of this particular list would fail. The [finite check](test_advice.py) compares selection and quotient results with independent affine calculations and models slot decisions for every possible nibble. It exercises a finite classical computation only.
