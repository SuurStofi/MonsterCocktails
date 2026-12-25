import { test } from 'node:test';
import assert from 'node:assert/strict';
import { hasTokenDeposit, hasSolPayment, solToLamports, tokensToRaw } from '../utils/verify.js';
import { normalizeTokenType, MONSTERS_PER_TOKEN, utcDay } from '../config/rules.js';

const SELLER = 'Seller1111111111111111111111111111111111111';
const BUYER = 'Buyer11111111111111111111111111111111111111';
const ESCROW_ATA = 'EscrowAta111111111111111111111111111111111';
const MINT = 'Mint111111111111111111111111111111111111111';

const LISTED_AT = new Date('2026-12-01T12:00:00Z');
const listedAtSeconds = LISTED_AT.getTime() / 1000;

const tx = ({ err = null, signer, instructions = [], inner = [], blockTime = listedAtSeconds + 60 }) => ({
  blockTime,
  meta: { err, innerInstructions: inner.length ? [{ index: 0, instructions: inner }] : [] },
  transaction: {
    message: {
      accountKeys: [{ pubkey: signer, signer: true }, { pubkey: 'Other', signer: false }],
      instructions,
    },
  },
});

const tokenTransfer = (overrides = {}) => ({
  program: 'spl-token',
  parsed: {
    type: 'transfer',
    info: { source: 'SellerAta', destination: ESCROW_ATA, authority: SELLER, amount: tokensToRaw(2), ...overrides },
  },
});

const deposit = { ownerAddress: SELLER, destinationTokenAccount: ESCROW_ATA, mintAddress: MINT, rawAmount: tokensToRaw(2) };

test('accepts a real escrow deposit', () => {
  assert.equal(hasTokenDeposit(tx({ signer: SELLER, instructions: [tokenTransfer()] }), deposit), true);
});

test('accepts transferChecked with the right mint', () => {
  const ix = { program: 'spl-token', parsed: { type: 'transferChecked', info: {
    destination: ESCROW_ATA, authority: SELLER, mint: MINT, tokenAmount: { amount: tokensToRaw(2) } } } };
  assert.equal(hasTokenDeposit(tx({ signer: SELLER, instructions: [ix] }), deposit), true);
});

test('rejects deposits that failed, are missing, too small, or from someone else', () => {
  assert.equal(hasTokenDeposit(null, deposit), false);
  assert.equal(hasTokenDeposit(tx({ err: { InstructionError: [0, 'x'] }, signer: SELLER, instructions: [tokenTransfer()] }), deposit), false);
  assert.equal(hasTokenDeposit(tx({ signer: SELLER, instructions: [tokenTransfer({ amount: tokensToRaw(1) })] }), deposit), false);
  assert.equal(hasTokenDeposit(tx({ signer: SELLER, instructions: [tokenTransfer({ destination: 'Elsewhere' })] }), deposit), false);
  assert.equal(hasTokenDeposit(tx({ signer: BUYER, instructions: [tokenTransfer({ authority: BUYER })] }), deposit), false);
});

test('rejects transferChecked of another mint', () => {
  const ix = { program: 'spl-token', parsed: { type: 'transferChecked', info: {
    destination: ESCROW_ATA, authority: SELLER, mint: 'OtherMint', tokenAmount: { amount: tokensToRaw(2) } } } };
  assert.equal(hasTokenDeposit(tx({ signer: SELLER, instructions: [ix] }), deposit), false);
});

const solTransfer = (lamports, source = BUYER, destination = SELLER) => ({
  program: 'system',
  parsed: { type: 'transfer', info: { source, destination, lamports } },
});

const payment = { fromAddress: BUYER, toAddress: SELLER, minLamports: solToLamports(0.5), notBefore: LISTED_AT };

test('accepts a full payment, also when split or inner', () => {
  assert.equal(hasSolPayment(tx({ signer: BUYER, instructions: [solTransfer(500_000_000)] }), payment), true);
  assert.equal(hasSolPayment(tx({ signer: BUYER, instructions: [solTransfer(200_000_000)], inner: [solTransfer(300_000_000)] }), payment), true);
});

test('rejects short, failed, misdirected or unsigned payments', () => {
  assert.equal(hasSolPayment(tx({ signer: BUYER, instructions: [solTransfer(499_999_999)] }), payment), false);
  assert.equal(hasSolPayment(tx({ err: 'x', signer: BUYER, instructions: [solTransfer(500_000_000)] }), payment), false);
  assert.equal(hasSolPayment(tx({ signer: BUYER, instructions: [solTransfer(500_000_000, BUYER, 'Someone')] }), payment), false);
  assert.equal(hasSolPayment(tx({ signer: 'Someone', instructions: [solTransfer(500_000_000)] }), payment), false);
});

test('rejects a payment made before the listing existed, or with no known time', () => {
  const paidAt = (blockTime) => tx({ signer: BUYER, instructions: [solTransfer(500_000_000)], blockTime });
  assert.equal(hasSolPayment(paidAt(listedAtSeconds - 3600), payment), false, 'an old transfer');
  assert.equal(hasSolPayment(paidAt(null), payment), false, 'no block time');
  assert.equal(hasSolPayment(paidAt(listedAtSeconds + 1), { ...payment, notBefore: undefined }), false, 'no listing time');
  assert.equal(hasSolPayment(paidAt(listedAtSeconds - 5), payment), true, 'small clock difference is allowed');
});

test('price and amount conversions match the marketplace client', () => {
  assert.equal(solToLamports(0.1), 100_000_000n);
  assert.equal(solToLamports(0.003), 3_000_000n);
  assert.equal(tokensToRaw(3), '3000000000');
});

test('token types and costs', () => {
  assert.equal(normalizeTokenType('apple'), 'APPLE_JUICE');
  assert.equal(normalizeTokenType('GRAPE_SODA'), 'GRAPE_SODA');
  assert.equal(normalizeTokenType('GOLD'), null);
  assert.equal(normalizeTokenType(undefined), null);
  assert.deepEqual(MONSTERS_PER_TOKEN, { APPLE_JUICE: 1, ORANGE_JUICE: 2, GRAPE_SODA: 3 });
  assert.equal(utcDay(new Date('2026-12-07T23:59:59Z')), '2026-12-07');
});
