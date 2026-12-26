// Rebuild the public Chord examples at the action boundary. No curve code.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';

const load = name => JSON.parse(readFileSync(new URL(name, import.meta.url), 'utf8'));
const table = load('chord_endpoints.json');
const profiles = [
  // label, last consecutive prime, appended prime, count, salt bits, byte widths
  [128, 379, 701, 75, 438, [65, 38, 130, 93, 250]],
  [192, 569, 607, 104, 665, [97, 52, 194, 136, 374]],
  [256, 739, 911, 131, 894, [129, 66, 258, 178, 498]],
];

function width(limit) {
  let bytes = 0;
  for (let capacity = 1n; capacity < limit; capacity *= 256n) ++bytes;
  return bytes;
}

function encode(x, limit) {
  assert(x >= 0n && x < limit);
  return x.toString(16).padStart(2 * width(limit), '0');
}

function read(hex, limit) {
  assert.equal(typeof hex, 'string');
  assert.match(hex, /^[0-9a-f]+$/);
  const x = BigInt('0x' + hex);
  assert.equal(encode(x, limit), hex);
  return x;
}

function shake(length, ...parts) {
  const hash = createHash('shake256', { outputLength: length });
  for (const part of parts) hash.update(part);
  return hash.digest();
}

// Use bit strings so that a tape can start and end inside different bytes.
function bits(data) {
  return Array.from(data, x => x.toString(2).padStart(8, '0')).join('');
}

function signedTape(binary, n) {
  assert.equal(binary.length, 4 * n);
  const result = Buffer.alloc(n);
  for (let i = 0; i < n; ++i) {
    result.writeInt8(parseInt(binary.slice(4*i, 4*i+4), 2) - 8, i);
  }
  return result.toString('hex');
}

function verify([t, end, extra, n, s, widths]) {
  const saved = load('chord_' + t + '.json');
  const points = table[t];
  const primes = [];
  for (let k = 3; k <= end; k += 2) {
    if (primes.every(q => k % q !== 0)) primes.push(k);
  }
  primes.push(extra);
  assert.equal(primes.length, n);
  assert.equal(s, 4*t + 1 - n);
  const B = primes.reduce((v, q) => v * BigInt(q), 2n);
  const p = 2n*B - 1n;
  const tapes = 16n ** BigInt(n);
  const salts = 2n ** BigInt(s);
  const messages = B**2n;
  const ciphertexts = salts * B**3n;
  assert.deepEqual([B, tapes, messages, tapes*salts, ciphertexts].map(width), widths);

  const label = Buffer.alloc(2);
  label.writeUInt16BE(t);
  const domain = Buffer.concat([Buffer.from('SG-DIFRA/R18/Chord/v1\0', 'ascii'), label]);
  const seed = shake(width(tapes) + width(messages), 'public-test-only/', domain);
  const a = bits(seed.subarray(0, width(tapes))).slice(-4*n);
  assert.equal(signedTape(a, n), points.a);
  const sk = encode(BigInt('0b' + a), tapes);
  const m = BigInt('0x' + seed.subarray(width(tapes)).toString('hex')) % messages;
  const message = encode(m, messages);

  const fold = x => x < B ? x : p - x;
  const U = fold(read(points.recipient, p));
  assert(U > 0n);
  const pk = encode(U, B);
  const suffix = Buffer.from(pk + message, 'hex');
  const raw = shake(width(tapes*salts), domain, 'G', suffix);
  const coins = bits(raw).slice(-(4*n+s));
  assert.equal(signedTape(coins.slice(0, 4*n), n), points.b);
  const salt = BigInt('0b' + coins.slice(4*n));
  const key = shake(32, domain, 'H', suffix).toString('hex');

  const V = fold(read(points.sender, p));
  const u = read(points.sum, p);
  const v = read(points.difference, p);
  // One of z and p-z is even. Its ordinary half is already folded.
  function foldedHalf(x) {
    const z = (x + p) % p;
    return (z % 2n === 0n ? z : p - z) / 2n;
  }
  const hi = foldedHalf(u + v);
  const lo = foldedHalf(u - v);
  const d0 = (m/B + hi) % B;
  const d1 = (m%B + lo) % B;
  const ct = encode(salt*B**3n + V*B**2n + d0*B + d1, ciphertexts);
  assert.deepEqual(saved, { label: t, sk, pk, m: message, ct, key });

  // Decode the stored bytes one digit at a time without byte-aligned cuts.
  let code = read(saved.ct, ciphertexts);
  function popDigit() {
    const digit = code % B;
    code /= B;
    return digit;
  }
  const y = popDigit();
  const x = popDigit();
  assert.equal(popDigit(), V);
  assert.equal(code, salt);
  const recovered = ((x + B - hi) % B)*B + (y + B - lo) % B;
  assert.equal(encode(recovered, messages), saved.m);
  console.log(t, 'Chord public vector OK, pk/sk/ct/key bytes',
              ...[pk, sk, ct, key].map(hex => hex.length / 2));
}

assert.deepEqual(Object.keys(table), profiles.map(([t]) => String(t)));
for (const profile of profiles) verify(profile);
