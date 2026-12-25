import { test } from 'node:test';
import assert from 'node:assert/strict';
import { configProblems } from '../config/check.js';
import { isValidSolanaAddress } from '../utils/solana.js';

const MONGODB_URI = 'mongodb://localhost/test';

test('the server refuses to start without its required settings', () => {
  assert.equal(configProblems({}).length, 2);
  assert.equal(configProblems({ MONGODB_URI, JWT_SECRET: '' }).length, 1);
});

test('a short JWT secret is refused in production only', () => {
  assert.equal(configProblems({ MONGODB_URI, JWT_SECRET: 'short', NODE_ENV: 'production' }).length, 1);
  assert.deepEqual(configProblems({ MONGODB_URI, JWT_SECRET: 'short' }), []);
  assert.deepEqual(configProblems({ MONGODB_URI, JWT_SECRET: 'x'.repeat(32), NODE_ENV: 'production' }), []);
});

test('only base58 strings are wallet addresses', () => {
  assert.equal(isValidSolanaAddress('11111111111111111111111111111111'), true);
  for (const bad of [{ _bn: 1, $ne: '' }, { $ne: '' }, 1, [1], '', 'not-an-address', null, undefined]) {
    assert.equal(isValidSolanaAddress(bad), false, JSON.stringify(bad));
  }
});
