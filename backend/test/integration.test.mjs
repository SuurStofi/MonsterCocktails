// Integration test: login, hunts, monster credits and mint limits against an in-memory MongoDB.
// Solana is mocked, so no network or keys are needed. Run with: npm run test:integration
import { test, mock, after, before } from 'node:test';
import assert from 'node:assert/strict';
import { MongoMemoryServer } from 'mongodb-memory-server';

process.env.JWT_SECRET = 'test-secret';
process.env.HUNT_MIN_SECONDS = '1';
process.env.MINT_COOLDOWN_SECONDS = '0';
process.env.MINT_DAILY_CAP = '3';
process.env.MINT_RATE_LIMIT_PER_MINUTE = '1000';
process.env.APPLE_JUICE_MINT = '11111111111111111111111111111111';
process.env.ORANGE_JUICE_MINT = '11111111111111111111111111111111';
process.env.GRAPE_SODA_MINT = '11111111111111111111111111111111';

let failMint = false;
const solanaUrl = new URL('../utils/solana.js', import.meta.url).href;
const real = await import(solanaUrl);
mock.module(solanaUrl, { namedExports: { ...real, mintTokensToPlayer: async () => { if (failMint) throw failMint === true ? new Error('rpc down') : failMint; return 'SIG'; } } });

const { default: mongoose } = await import('mongoose');
const { default: express } = await import('express');
const { default: jwt } = await import('jsonwebtoken');
const nacl = (await import('tweetnacl')).default;
const bs58 = (await import('bs58')).default;
const { Keypair } = await import('@solana/web3.js');

let server, base, mongod;
before(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());
  const app = express(); app.use(express.json());
  app.use('/auth', (await import('../routes/auth.js')).default);
  app.use('/game', (await import('../routes/game.js')).default);
  app.use('/tokens', (await import('../routes/tokens.js')).default);
  server = app.listen(0); base = `http://127.0.0.1:${server.address().port}`;
});
after(async () => { server.close(); await mongoose.disconnect(); await mongod.stop(); });

const post = async (path, body, token) => {
  const r = await fetch(base + path, { method: 'POST', headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: JSON.stringify(body) });
  return { status: r.status, body: await r.json() };
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

let token;
test('login: sign the server message, single use, rejects old format', async () => {
  const kp = Keypair.generate(); const wallet = kp.publicKey.toBase58();
  const n = await post('/auth/nonce', { walletAddress: wallet });
  assert.equal(n.status, 200); assert.match(n.body.message, /wants you to sign in/); assert.equal(n.body.nonce.length, 32);
  const oldMsg = `Login to monster-cocktail Marketplace\nNonce: ${n.body.nonce}`;
  const badSig = bs58.encode(nacl.sign.detached(new TextEncoder().encode(oldMsg), kp.secretKey));
  assert.equal((await post('/auth/verify', { walletAddress: wallet, signature: badSig })).status, 401);
  const sig = bs58.encode(nacl.sign.detached(new TextEncoder().encode(n.body.message), kp.secretKey));
  const v = await post('/auth/verify', { walletAddress: wallet, signature: sig });
  assert.equal(v.status, 200); token = v.body.token;
  assert.equal((await post('/auth/verify', { walletAddress: wallet, signature: sig })).status, 404, 'replay must fail');
  assert.equal((await post('/auth/verify', { walletAddress: wallet, signature: 'garbage!!' })).status, 404);
});

test('mint without hunt credits is refused', async () => {
  const r = await post('/tokens/mint', { tokenType: 'APPLE_JUICE' }, token);
  assert.equal(r.status, 403); assert.match(r.body.error, /Not enough monsters/);
});

test('hunt: too fast, too many, replay are refused; valid hunt gives credits', async () => {
  const h = await post('/game/hunt/start', {}, token); assert.equal(h.status, 200);
  assert.equal((await post('/game/hunt/finish', { huntId: h.body.huntId, caught: 4 }, token)).body.error, 'Hunt finished too quickly');
  await sleep(1100);
  assert.equal((await post('/game/hunt/finish', { huntId: h.body.huntId, caught: 5 }, token)).status, 400);
  const f = await post('/game/hunt/finish', { huntId: h.body.huntId, caught: 4 }, token);
  assert.equal(f.status, 200); assert.equal(f.body.monsterCredits, 4);
  assert.equal((await post('/game/hunt/finish', { huntId: h.body.huntId, caught: 4 }, token)).status, 400, 'replay');
});

test('mint spends credits; failed mint refunds; daily cap holds', async () => {
  failMint = true;
  assert.equal((await post('/tokens/mint', { tokenType: 'GRAPE_SODA' }, token)).status, 500);
  failMint = false;
  let r = await post('/tokens/mint', { tokenType: 'GRAPE_SODA' }, token);
  assert.equal(r.status, 200); assert.equal(r.body.monsterCredits, 1, 'refund restored credits, then spent 3');
  r = await post('/tokens/mint', { tokenType: 'ORANGE' }, token);
  assert.equal(r.status, 403, 'only 1 credit left');
  r = await post('/tokens/mint', { tokenType: 'apple' }, token); assert.equal(r.status, 200); assert.equal(r.body.monsterCredits, 0);
  // two more hunts to have credits, then hit the cap of 3 (failed mint did not count)
  for (let i = 0; i < 1; i++) { const h = await post('/game/hunt/start', {}, token); await sleep(1100); await post('/game/hunt/finish', { huntId: h.body.huntId, caught: 4 }, token); }
  r = await post('/tokens/mint', { tokenType: 'APPLE_JUICE' }, token); assert.equal(r.status, 200, 'third mint today');
  r = await post('/tokens/mint', { tokenType: 'APPLE_JUICE' }, token); assert.equal(r.status, 429); assert.match(r.body.error, /Daily mint limit/);
});

test('parallel mints cannot overspend credits', async () => {
  const User = (await import('../models/User.js')).default;
  const u = await User.findOne({}); u.monsterCredits = 1; u.mintsToday = 0; await u.save();
  const results = await Promise.all(Array.from({ length: 8 }, () => post('/tokens/mint', { tokenType: 'APPLE_JUICE' }, token)));
  assert.equal(results.filter((x) => x.status === 200).length, 1);
  assert.equal((await User.findOne({})).monsterCredits, 0);
});

test('a mint with an unknown result does not give the credits back', async () => {
  const User = (await import('../models/User.js')).default;
  const { UnknownOutcomeError } = await import('../utils/send.js');
  await User.updateOne({}, { $set: { monsterCredits: 2, mintsToday: 0 } });
  failMint = new UnknownOutcomeError('MAYBE', new Error('timed out'));
  const r = await post('/tokens/mint', { tokenType: 'APPLE_JUICE' }, token);
  failMint = false;
  assert.equal(r.status, 502); assert.equal(r.body.signature, 'MAYBE');
  const user = await User.findOne({});
  assert.equal(user.monsterCredits, 1); assert.equal(user.mintsToday, 1);
});

test('credits cap at MAX_MONSTER_CREDITS', async () => {
  for (let i = 0; i < 4; i++) { const h = await post('/game/hunt/start', {}, token); await sleep(1050); await post('/game/hunt/finish', { huntId: h.body.huntId, caught: 4 }, token); }
  const r = await (await fetch(base + '/game/status', { headers: { authorization: 'Bearer ' + token } })).json();
  assert.equal(r.monsterCredits, 12);
});

test('cloud save: upload, read back, older save refused, bad save refused', async () => {
  const put = async (body) => {
    const r = await fetch(base + '/game/save', { method: 'PUT', headers: { 'content-type': 'application/json', authorization: 'Bearer ' + token }, body: JSON.stringify(body) });
    return { status: r.status, body: await r.json() };
  };
  const get = async () => (await fetch(base + '/game/save', { headers: { authorization: 'Bearer ' + token } })).json();
  assert.deepEqual(await get(), { save: null, savedAt: 0 });
  const now = Math.floor(Date.now() / 1000);
  assert.equal((await put({ save: { coins: 40, monsters: { 'Blue Monster': 2 } }, savedAt: now - 5 })).status, 200);
  const g = await get();
  assert.equal(g.save.coins, 40); assert.equal(g.save.monsters['Blue Monster'], 2); assert.equal(g.savedAt, now - 5);
  const stale = await put({ save: { coins: 1 }, savedAt: now - 60 });
  assert.equal(stale.status, 409); assert.equal(stale.body.savedAt, now - 5);
  assert.equal((await put({ save: { coins: -5 }, savedAt: now })).status, 400);
  assert.equal((await get()).save.coins, 40, 'refused saves change nothing');
  const noAuth = await fetch(base + '/game/save');
  assert.equal(noAuth.status, 401);
});
