// Integration test: marketplace listings, purchases and cancellations against an in-memory MongoDB.
// Solana is mocked, so no network or keys are needed. Run with: npm run test:integration
import { test, mock, after, before, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { MongoMemoryServer } from 'mongodb-memory-server';
import mongoose from 'mongoose';
import express from 'express';
import jwt from 'jsonwebtoken';
import bs58 from 'bs58';
import { Keypair } from '@solana/web3.js';
import { UnknownOutcomeError } from '../utils/send.js';

process.env.JWT_SECRET = 'test-secret';
process.env.APPLE_JUICE_MINT = Keypair.generate().publicKey.toBase58();
process.env.AUTHORITY_PRIVATE_KEY = bs58.encode(Keypair.generate().secretKey);

const seller = Keypair.generate().publicKey.toBase58();
const buyer = Keypair.generate().publicKey.toBase58();
const escrow = Keypair.generate().publicKey;

const chain = new Map(); // signature -> parsed transaction
let transfers = [];      // tokens sent out of escrow
let transfer;            // what the next escrow transfer does

const solanaUrl = new URL('../utils/solana.js', import.meta.url).href;
const real = await import(solanaUrl);
mock.module(solanaUrl, {
  namedExports: {
    ...real,
    getOrCreateAssociatedTokenAccount: async () => ({ address: escrow, needsCreation: false }),
    getParsedTransaction: async (signature) => chain.get(signature) ?? null,
    transferFromEscrow: async (mint, to, amount, { onSigned }) => {
      await onSigned('SIGNED');
      transfers.push({ to, amount });
      return transfer();
    },
  },
});

let server, base, mongod, Listing, User;
before(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());
  Listing = (await import('../models/Listing.js')).default;
  User = (await import('../models/User.js')).default;
  await Listing.init();
  const app = express();
  app.use(express.json());
  app.use('/auth', (await import('../routes/auth.js')).default);
  app.use('/marketplace', (await import('../routes/marketplace.js')).default);
  server = app.listen(0);
  base = `http://127.0.0.1:${server.address().port}`;
});
after(async () => { server.close(); await mongoose.disconnect(); await mongod.stop(); });
beforeEach(async () => {
  chain.clear();
  transfers = [];
  transfer = () => 'DELIVERY';
  await Listing.deleteMany({});
});

const call = async (method, path, wallet, body) => {
  const headers = { 'content-type': 'application/json' };
  if (wallet) headers.authorization = `Bearer ${jwt.sign({ walletAddress: wallet }, process.env.JWT_SECRET)}`;
  const response = await fetch(base + path, { method, headers, body: body && JSON.stringify(body) });
  return { status: response.status, body: await response.json() };
};

const nowSeconds = () => Math.floor(Date.now() / 1000);
const addTransaction = (signature, signer, instruction, blockTime = nowSeconds()) =>
  chain.set(signature, {
    blockTime,
    meta: { err: null, innerInstructions: [] },
    transaction: { message: { accountKeys: [{ pubkey: signer, signer: true }], instructions: [instruction] } },
  });
const pay = (signature, lamports, blockTime) =>
  addTransaction(signature, buyer, { program: 'system', parsed: { type: 'transfer', info: { source: buyer, destination: seller, lamports } } }, blockTime);

const list = async () => {
  addTransaction('DEPOSIT', seller, {
    program: 'spl-token',
    parsed: { type: 'transfer', info: { destination: escrow.toString(), authority: seller, amount: '2000000000' } },
  });
  const r = await call('POST', '/marketplace/listings', seller, { tokenType: 'APPLE_JUICE', price: 0.5, amount: 2, depositSignature: 'DEPOSIT' });
  assert.equal(r.status, 201);
  return r.body.listing._id;
};
const buy = (listingId, transactionSignature) =>
  call('POST', '/marketplace/confirm-purchase', buyer, { listingId, transactionSignature });

test('a full payment delivers the tokens once', async () => {
  const id = await list();
  pay('PAYMENT', 500_000_000);
  assert.equal((await buy(id, 'PAYMENT')).status, 200);
  assert.deepEqual(transfers, [{ to: buyer, amount: 2 }]);
  assert.equal((await buy(id, 'PAYMENT')).status, 400, 'already sold');
  assert.equal(transfers.length, 1);
});

test('an old transfer to the seller does not pay for a new listing', async () => {
  const id = await list();
  pay('OLD', 500_000_000, nowSeconds() - 86400);
  assert.equal((await buy(id, 'OLD')).status, 402);
  assert.equal(transfers.length, 0);
  assert.equal((await Listing.findById(id)).status, 'active');
});

test('a deposit backs one listing only', async () => {
  await list();
  const again = await call('POST', '/marketplace/listings', seller, { tokenType: 'APPLE_JUICE', price: 0.5, amount: 2, depositSignature: 'DEPOSIT' });
  assert.equal(again.status, 409);
});

test('only the seller can cancel, and is refunded once', async () => {
  const id = await list();
  assert.equal((await call('DELETE', `/marketplace/listings/${id}`, buyer)).status, 403);
  assert.equal((await call('DELETE', `/marketplace/listings/${id}`, seller)).status, 200);
  assert.equal((await call('DELETE', `/marketplace/listings/${id}`, seller)).status, 400);
  assert.deepEqual(transfers, [{ to: seller, amount: 2 }]);
});

test('a refund that certainly failed can be tried again', async () => {
  const id = await list();
  transfer = () => { throw new Error('rpc down'); };
  assert.equal((await call('DELETE', `/marketplace/listings/${id}`, seller)).status, 500);
  transfer = () => 'DELIVERY';
  assert.equal((await call('DELETE', `/marketplace/listings/${id}`, seller)).status, 200);
});

test('a refund with an unknown result cannot be claimed twice', async () => {
  const id = await list();
  transfer = () => { throw new UnknownOutcomeError('SIGNED', new Error('timed out')); };
  const first = await call('DELETE', `/marketplace/listings/${id}`, seller);
  assert.equal(first.status, 502);
  assert.equal(first.body.refundSignature, 'SIGNED');
  assert.equal((await call('DELETE', `/marketplace/listings/${id}`, seller)).status, 400);
  assert.equal(transfers.length, 1);
  const listing = await Listing.findById(id);
  assert.equal(listing.status, 'pending');
  assert.equal(listing.deliverySignature, 'SIGNED');
});

test('while tokens are on their way the listing is pending and shows the signature', async () => {
  let during;
  const watch = (id) => async () => { during = await Listing.findById(id).lean(); return 'SIGNED'; };
  let id = await list();
  transfer = watch(id);
  assert.equal((await call('DELETE', `/marketplace/listings/${id}`, seller)).status, 200);
  assert.deepEqual([during.status, during.deliverySignature], ['pending', 'SIGNED'], 'refund');
  assert.equal((await Listing.findById(id)).status, 'cancelled');
  await Listing.deleteMany({});
  id = await list();
  pay('PAYMENT', 500_000_000);
  transfer = watch(id);
  assert.equal((await buy(id, 'PAYMENT')).status, 200);
  assert.deepEqual([during.status, during.deliverySignature], ['pending', 'SIGNED'], 'purchase');
});

test('a delivery that failed keeps its signature only if it may have landed', async () => {
  let id = await list();
  pay('PAYMENT', 500_000_000);
  transfer = () => { throw new UnknownOutcomeError('SIGNED', new Error('timed out')); };
  assert.equal((await buy(id, 'PAYMENT')).status, 500);
  let listing = await Listing.findById(id);
  assert.deepEqual([listing.status, listing.deliverySignature], ['pending', 'SIGNED']);
  await Listing.deleteMany({});
  id = await list();
  transfer = () => { throw new Error('no funds'); };
  assert.equal((await buy(id, 'PAYMENT')).status, 500);
  listing = await Listing.findById(id);
  assert.deepEqual([listing.status, listing.deliverySignature], ['pending', undefined]);
});

test('objects and numbers in place of strings are refused or ignored', async () => {
  await list();
  await User.create({ walletAddress: buyer, nonce: 'n' });
  assert.equal((await call('POST', '/auth/nonce', null, { walletAddress: { _bn: 1, $ne: '' } })).status, 400);
  assert.equal((await call('POST', '/auth/nonce', null, { walletAddress: 5 })).status, 400);
  assert.equal((await call('POST', '/auth/verify', null, { walletAddress: { _bn: 1, $ne: '' }, signature: 'x' })).status, 400);
  assert.equal((await call('GET', '/marketplace/listings?seller[$ne]=x')).status, 400);
  assert.equal((await call('GET', '/marketplace/listings?sortBy[$x]=1&order=asc')).body.listings.length, 1);
  assert.equal((await call('GET', `/marketplace/listings?seller=${seller}&sortBy=price`)).body.listings.length, 1);
  assert.equal((await call('GET', '/marketplace/my-listings?status[$ne]=sold', seller)).body.listings.length, 1);
});
