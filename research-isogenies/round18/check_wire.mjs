// Optional independent wire and SHAKE transcript check for public examples.
// This checks field ranges and bytes only. No curve operations or key generation.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';

const load = name => JSON.parse(readFileSync(new URL(name, import.meta.url), 'utf8'));
const digests = load('wire_digests.json');
const profiles = [
  // label, endpoint, appended prime, tape width, pair width, challenge width, field width
  [128, 379, 701, 75, 130, 64, 65],
  [192, 569, 607, 104, 194, 96, 98],
  [256, 739, 911, 131, 258, 128, 129],
];

function bytes(hex, width) {
  // Buffer.from alone accepts a partial hex string.
  assert.equal(typeof hex, 'string');
  assert.equal(hex.length, 2 * width);
  assert.match(hex, /^[0-9a-f]+$/);
  const out = Buffer.from(hex, 'hex');
  assert.equal(out.toString('hex'), hex);
  return out;
}

function readUint(data) {
  let result = 0n;
  for (const byte of data) result = (result << 8n) + BigInt(byte);
  return result;
}

function encode(value, width) {
  assert(value >= 0n && value < 256n ** BigInt(width));
  return bytes(value.toString(16).padStart(2 * width, '0'), width);
}

function decodePair(data, base, recipient) {
  const num = readUint(data);
  assert(num < base * base);
  const x = num / base;
  const y = num % base;
  if (recipient) assert(x !== 0n && y !== 0n && x !== y);
  assert.deepEqual(encode(base * x + y, data.length), data);
  return [x, y];
}

function shake(length, ...parts) {
  const hash = createHash('shake256', { outputLength: length });
  for (const part of parts) hash.update(part);
  return hash.digest();
}

function split(tape) {
  const high = Buffer.alloc(tape.length);
  const low = Buffer.alloc(tape.length);
  for (const [i, byte] of tape.entries()) {
    high.writeInt8(Math.floor(byte / 16) - 8, i);
    low.writeInt8(byte % 16 - 8, i);
  }
  return [high, low];
}

for (const [t, end, extra, n, b, h, w] of profiles) {
  const fixture = load('vector_' + t + '.json');
  assert.equal(fixture.label, t);
  const primes = [];
  for (let k = 3; k <= end; k += 2) {
    if (primes.every(q => k % q !== 0)) primes.push(k);
  }
  primes.push(extra);
  assert.equal(primes.length, n);
  const p = primes.reduce((v, q) => v * BigInt(q), 4n) - 1n;
  const base = (p + 1n) / 2n;
  assert.equal(Math.ceil(p.toString(2).length / 8), w);
  assert.equal(Math.ceil((base * base - 1n).toString(2).length / 8), b);
  assert.equal(t, 2 * h);

  const label = encode(BigInt(t), 2);
  const domain = Buffer.from('SG-DIFRA/R18/Cycle/v1\0', 'ascii');
  const raw = shake(n + w, 'public-test-only/', domain, label);
  const sk = bytes(fixture.sk, n);
  assert.deepEqual(sk, raw.subarray(0, n));
  const m = readUint(raw.subarray(n)) % p;
  assert.equal(fixture.m, '0x' + m.toString(16));
  const message = encode(m, w);
  const pk = bytes(fixture.pk, b);
  const ct = bytes(fixture.ct, b + h + w);
  const U = decodePair(pk, base, true);
  const V = decodePair(ct.subarray(0, b), base, false);
  const challenge = ct.subarray(b, b + h);
  const body = readUint(ct.subarray(b + h));
  assert(body < p);
  const coins = shake(n + h, domain, label, 'G', pk, message);
  assert.deepEqual(coins.subarray(n), challenge);
  const key = shake(32, domain, label, 'H', pk, message);
  assert.deepEqual(key, bytes(fixture.key, 32));

  const parts = [label, ...[p, ...U, ...V].map(x => encode(x, w)),
    ...split(sk), ...split(coins.subarray(0, n)), challenge, encode(body, w), message, key];
  const transcript = Buffer.concat(parts);
  assert.equal(transcript.length, 2 + 7 * w + 4 * n + h + 32);
  const digest = createHash('sha256').update(transcript).digest('hex');
  assert.equal(digest, digests[t]);
  console.log(t, 'wire and hashes OK, decoded transcript bytes', transcript.length);
}
