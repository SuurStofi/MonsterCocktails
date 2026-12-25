import bs58 from 'bs58';
import { SendTransactionError } from '@solana/web3.js';

// Thrown when a transaction may or may not have gone through (for example the RPC server stopped
// answering after it was sent). Callers must not undo or repeat the operation: that could pay twice.
export class UnknownOutcomeError extends Error {
  constructor(signature, cause) {
    super(`Transaction ${signature} was sent but its result is unknown: ${cause?.message || cause}`);
    this.name = 'UnknownOutcomeError';
    this.signature = signature;
  }
}

// Sign, send and confirm a transaction. Returns the signature on success.
// Throws UnknownOutcomeError when the result is not known, and any other error only when the
// transaction certainly had no effect.
export const sendAndSettle = async (connection, transaction, signer) => {
  const { blockhash, lastValidBlockHeight } = await connection.getLatestBlockhash('confirmed');
  transaction.recentBlockhash = blockhash;
  transaction.feePayer = signer.publicKey;
  transaction.sign(signer);
  const signature = bs58.encode(transaction.signature);

  try {
    await connection.sendRawTransaction(transaction.serialize(), { preflightCommitment: 'confirmed' });
  } catch (error) {
    // The RPC server answered and refused it, so it was never sent to the network.
    if (error instanceof SendTransactionError) throw error;
    throw new UnknownOutcomeError(signature, error);
  }

  let result;
  try {
    result = await connection.confirmTransaction({ signature, blockhash, lastValidBlockHeight }, 'confirmed');
  } catch (error) {
    result = await lookUp(connection, signature);
    if (!result) throw new UnknownOutcomeError(signature, error);
  }
  if (result.value.err) {
    throw new Error(`Transaction ${signature} failed on chain: ${JSON.stringify(result.value.err)}`);
  }
  return signature;
};

// Confirmation timed out or the connection dropped: ask once whether it landed anyway.
const lookUp = async (connection, signature) => {
  try {
    const { value } = await connection.getSignatureStatus(signature, { searchTransactionHistory: true });
    const settled = value && ['confirmed', 'finalized'].includes(value.confirmationStatus);
    return settled ? { value: { err: value.err } } : null;
  } catch {
    return null;
  }
};
