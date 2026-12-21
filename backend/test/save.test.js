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
  assert.deepEqual(r.save.upgrades, { hook_range: 0, hook_speed: 0, chamber_speed: 0 });
});

test('sanitizeSave keeps shop upgrades, wins and the streak', () => {
  const r = sanitizeSave({ upgrades: { hook_range: 2, jetpack: 9 }, total_wins: 5, streak: 3, last_win_day: '2026-12-20' }, NOW, NOW);
  assert.deepEqual(r.save.upgrades, { hook_range: 2, hook_speed: 0, chamber_speed: 0 });
  assert.equal(r.save.total_wins, 5);
  assert.equal(r.save.streak, 3);
  assert.equal(r.save.last_win_day, '2026-12-20');
  assert.ok(sanitizeSave({ upgrades: { hook_range: 4 } }, NOW, NOW).error, 'above max level');
  assert.ok(sanitizeSave({ last_win_day: 'yesterday' }, NOW, NOW).error);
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
