import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Keypair, SendTransactionError, SystemProgram, Transaction } from '@solana/web3.js';
import { sendAndSettle, UnknownOutcomeError } from '../utils/send.js';

const signer = Keypair.generate();
const transfer = () =>
  new Transaction().add(SystemProgram.transfer({ fromPubkey: signer.publicKey, toPubkey: signer.publicKey, lamports: 1 }));

const connection = (overrides = {}) => ({
  getLatestBlockhash: async () => ({ blockhash: Keypair.generate().publicKey.toBase58(), lastValidBlockHeight: 1 }),
  sendRawTransaction: async () => 'ignored',
  confirmTransaction: async () => ({ value: { err: null } }),
  getSignatureStatus: async () => ({ value: null }),
  ...overrides,
});
const timeout = async () => { throw new Error('timed out'); };
const status = (err) => async () => ({ value: { confirmationStatus: 'confirmed', err } });
const run = (overrides) => sendAndSettle(connection(overrides), transfer(), signer);
const certainFailure = (error) => !(error instanceof UnknownOutcomeError);

test('returns the signature once confirmed', async () => {
  assert.match(await run(), /^[1-9A-HJ-NP-Za-km-z]{64,90}$/);
});

test('a transaction refused before sending or failed on chain is a certain failure', async () => {
  const refused = async () => { throw new SendTransactionError({ action: 'simulate', signature: '', transactionMessage: 'no funds' }); };
  await assert.rejects(run({ getLatestBlockhash: timeout }), certainFailure);
  await assert.rejects(run({ sendRawTransaction: refused }), certainFailure);
  await assert.rejects(run({ confirmTransaction: async () => ({ value: { err: 'InsufficientFunds' } }) }), certainFailure);
  await assert.rejects(run({ confirmTransaction: timeout, getSignatureStatus: status('InsufficientFunds') }), certainFailure);
});

test('a timed out confirmation that landed anyway is a success', async () => {
  assert.ok(await run({ confirmTransaction: timeout, getSignatureStatus: status(null) }));
});

test('a lost answer is reported as unknown, with the signature', async () => {
  const unknown = (error) => error instanceof UnknownOutcomeError && error.signature.length > 60;
  await assert.rejects(run({ sendRawTransaction: timeout }), unknown);
  await assert.rejects(run({ confirmTransaction: timeout }), unknown);
  await assert.rejects(run({ confirmTransaction: timeout, getSignatureStatus: timeout }), unknown);
});
