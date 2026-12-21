import { test } from 'node:test';
import assert from 'node:assert/strict';
import { sanitizeSave, MAX_SAVE_BYTES } from '../utils/save.js';

const NOW = 1_800_000_000;

test('sanitizeSave keeps known fields and drops the rest', () => {
  const r = sanitizeSave({
    monsters: { 'Blue Monster': 3, 'Fake Monster': 99 },
    cocktails: { 'Double Mix': 2.7 },
    coins: 125, solana: 0.5,
    seen_hints: { hunt: true, converter: true, evil: 'yes' },
    admin: true,
  }, NOW - 10, NOW);
  assert.equal(r.error, undefined);
  assert.equal(r.save.monsters['Blue Monster'], 3);
  assert.equal(r.save.monsters['Orange Monster'], 0);
  assert.equal(r.save.monsters['Fake Monster'], undefined);
  assert.equal(r.save.cocktails['Double Mix'], 2);
  assert.deepEqual(r.save.seen_hints, { hunt: true, converter: true });
  assert.equal(r.save.admin, undefined);
});

test('sanitizeSave refuses bad values', () => {
  assert.ok(sanitizeSave(null, NOW, NOW).error);
  assert.ok(sanitizeSave([], NOW, NOW).error);
  assert.ok(sanitizeSave({}, 0, NOW).error, 'no savedAt');
  assert.ok(sanitizeSave({}, NOW + 3600, NOW).error, 'future savedAt');
  assert.ok(sanitizeSave({ coins: -1 }, NOW, NOW).error);
  assert.ok(sanitizeSave({ coins: 'lots' }, NOW, NOW).error);
  assert.ok(sanitizeSave({ monsters: { 'Blue Monster': -2 } }, NOW, NOW).error);
  assert.ok(sanitizeSave({ junk: 'x'.repeat(MAX_SAVE_BYTES) }, NOW, NOW).error, 'too large');
});
