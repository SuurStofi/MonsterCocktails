// Pure checks on parsed Solana transactions (connection.getParsedTransaction output).
// Kept free of network calls so they can be unit tested.

const allInstructions = (parsedTx) => {
  const outer = parsedTx?.transaction?.message?.instructions || [];
  const inner = (parsedTx?.meta?.innerInstructions || []).flatMap((group) => group.instructions || []);
  return [...outer, ...inner];
};

const succeeded = (parsedTx) => Boolean(parsedTx) && parsedTx.meta && parsedTx.meta.err === null;

// Block times are whole seconds and may run slightly behind the server clock.
const CLOCK_SLACK_SECONDS = 30;

const madeSince = (parsedTx, notBefore) => {
  const earliest = new Date(notBefore).getTime() / 1000 - CLOCK_SLACK_SECONDS;
  return Number.isFinite(earliest) && Number.isFinite(parsedTx.blockTime) && parsedTx.blockTime >= earliest;
};

const signers = (parsedTx) =>
  (parsedTx?.transaction?.message?.accountKeys || [])
    .filter((key) => key.signer)
    .map((key) => key.pubkey?.toString());

/**
 * True when the transaction succeeded and contains an SPL token transfer of exactly
 * `rawAmount` (string, base units) from `ownerAddress` into `destinationTokenAccount`.
 * The destination is an associated token account, so it already fixes the mint;
 * for transferChecked the mint is also compared.
 */
export const hasTokenDeposit = (parsedTx, { ownerAddress, destinationTokenAccount, mintAddress, rawAmount }) => {
  if (!succeeded(parsedTx)) return false;
  if (!signers(parsedTx).includes(ownerAddress)) return false;

  return allInstructions(parsedTx).some((ix) => {
    if (!['spl-token', 'spl-token-2022'].includes(ix.program)) return false;
    const type = ix.parsed?.type;
    const info = ix.parsed?.info || {};
    if (info.destination !== destinationTokenAccount) return false;
    const authority = info.authority || info.multisigAuthority;
    if (authority !== ownerAddress) return false;
    if (type === 'transfer') return String(info.amount) === String(rawAmount);
    if (type === 'transferChecked') {
      return info.mint === mintAddress && String(info.tokenAmount?.amount) === String(rawAmount);
    }
    return false;
  });
};

/**
 * True when the transaction succeeded, was signed by `fromAddress`, and moves at least
 * `minLamports` SOL from `fromAddress` to `toAddress` with system-program transfers.
 * Payments made before `notBefore` (a Date) do not count: otherwise any old transfer from the
 * buyer to the seller could be used to take a new listing without paying for it.
 */
export const hasSolPayment = (parsedTx, { fromAddress, toAddress, minLamports, notBefore }) => {
  if (!succeeded(parsedTx)) return false;
  if (!madeSince(parsedTx, notBefore)) return false;
  if (!signers(parsedTx).includes(fromAddress)) return false;

  const paid = allInstructions(parsedTx)
    .filter((ix) => ix.program === 'system' && ix.parsed?.type === 'transfer')
    .map((ix) => ix.parsed.info)
    .filter((info) => info.source === fromAddress && info.destination === toAddress)
    .reduce((sum, info) => sum + BigInt(info.lamports), 0n);

  return paid >= BigInt(minLamports);
};

// SOL price to lamports without floating point drift (prices are stored as SOL numbers)
export const solToLamports = (sol) => BigInt(Math.round(Number(sol) * 1e9));

// Whole tokens to base units (all game tokens use 9 decimals)
export const tokensToRaw = (amount) => (BigInt(amount) * 10n ** 9n).toString();
