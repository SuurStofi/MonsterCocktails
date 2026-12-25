import { PublicKey, Transaction, TransactionInstruction } from '@solana/web3.js';
import {
  getAssociatedTokenAddress,
  createAssociatedTokenAccountInstruction,
  createMintToInstruction,
  createTransferInstruction,
  getAccount,
  getMint,
} from '@solana/spl-token';
import { getSolanaConnection, getAuthorityKeypair } from '../config/solana.js';
import { sendAndSettle } from './send.js';

export const getOrCreateAssociatedTokenAccount = async (mint, owner) => {
  const connection = getSolanaConnection();
  const associatedTokenAddress = await getAssociatedTokenAddress(
    mint,
    owner
  );

  try {
    await getAccount(connection, associatedTokenAddress);
    return { address: associatedTokenAddress, needsCreation: false };
  } catch (error) {
    return { address: associatedTokenAddress, needsCreation: true };
  }
};

export const validateMintAuthority = async (mintAddress, authorityPublicKey) => {
  const connection = getSolanaConnection();
  const mint = new PublicKey(mintAddress);
  
  try {
    const mintInfo = await getMint(connection, mint);
    
    // Если mint authority null, токен не может быть наминт
    if (!mintInfo.mintAuthority) {
      throw new Error(`Token mint ${mintAddress} has no mint authority (supply frozen)`);
    }
    
    // Проверяем, что authority совпадает с mint authority
    if (mintInfo.mintAuthority.toString() !== authorityPublicKey.toString()) {
      throw new Error(`Authority ${authorityPublicKey.toString()} is not the mint authority for ${mintAddress}. Mint authority is ${mintInfo.mintAuthority.toString()}`);
    }
    
    return true;
  } catch (error) {
    if (error.message.includes('Invalid public key')) {
      throw new Error(`Invalid mint address: ${mintAddress}`);
    }
    throw error;
  }
};

export const mintTokensToPlayer = async (mintAddress, playerAddress, amount) => {
  const connection = getSolanaConnection();
  const authority = getAuthorityKeypair();
  
  const mint = new PublicKey(mintAddress);
  const player = new PublicKey(playerAddress);
  
  // Валидация mint authority перед минтингом
  await validateMintAuthority(mintAddress, authority.publicKey);
  
  const { address: tokenAccount, needsCreation } = await getOrCreateAssociatedTokenAccount(mint, player);
  
  const transaction = new Transaction();
  
  if (needsCreation) {
    transaction.add(
      createAssociatedTokenAccountInstruction(
        authority.publicKey, // payer
        tokenAccount,
        player, // owner
        mint
      )
    );
  }
  
  transaction.add(
    createMintToInstruction(
      mint,
      tokenAccount,
      authority.publicKey,
      amount * Math.pow(10, 9)
    )
  );
  
  return sendAndSettle(connection, transaction, authority);
};

const MEMO_PROGRAM_ID = new PublicKey('MemoSq4gqABAXKb96qnH8TysNcWxMyWCqXgDLGmfcHr');

// Two transfers with the same contents and blockhash are one transaction on chain, so only one of
// them would happen. The memo makes each one unique, and shows which listing it belongs to.
export const memoInstruction = (text) =>
  new TransactionInstruction({ keys: [], programId: MEMO_PROGRAM_ID, data: Buffer.from(String(text), 'utf8') });

// Send tokens out of the escrow account (owned by the authority) to `recipientAddress`.
// `listingId` goes into the memo; `onSigned` is described in send.js.
export const transferFromEscrow = async (mintAddress, recipientAddress, amount, { listingId, onSigned }) => {
  const connection = getSolanaConnection();
  const authority = getAuthorityKeypair();
  const mint = new PublicKey(mintAddress);
  const recipient = new PublicKey(recipientAddress);

  const { address: escrowAta } = await getOrCreateAssociatedTokenAccount(mint, authority.publicKey);
  const { address: recipientAta, needsCreation } = await getOrCreateAssociatedTokenAccount(mint, recipient);

  const transaction = new Transaction();

  if (needsCreation) {
    transaction.add(
      createAssociatedTokenAccountInstruction(
        authority.publicKey,
        recipientAta,
        recipient,
        mint
      )
    );
  }

  transaction.add(
    createTransferInstruction(
      escrowAta,
      recipientAta,
      authority.publicKey,
      BigInt(amount) * 10n ** 9n
    ),
    memoInstruction(listingId)
  );

  return sendAndSettle(connection, transaction, authority, onSigned);
};

// Fetch a confirmed transaction in parsed form, or null if it is not found.
export const getParsedTransaction = async (signature) => {
  const connection = getSolanaConnection();
  return connection.getParsedTransaction(signature, {
    commitment: 'confirmed',
    maxSupportedTransactionVersion: 0,
  });
};

export const getTokenBalance = async (mintAddress, ownerAddress) => {
  try {
    const connection = getSolanaConnection();
    const mint = new PublicKey(mintAddress);
    const owner = new PublicKey(ownerAddress);
    
    const tokenAccount = await getAssociatedTokenAddress(mint, owner);
    const accountInfo = await getAccount(connection, tokenAccount);
    
    return Number(accountInfo.amount) / Math.pow(10, 9);
  } catch (error) {
    return 0;
  }
};

export const getEscrowInfoForMint = async (mintAddress) => {
  const authority = getAuthorityKeypair();
  const mint = new PublicKey(mintAddress);
  const { address } = await getOrCreateAssociatedTokenAccount(mint, authority.publicKey);
  return {
    escrowAuthority: authority.publicKey.toString(),
    escrowTokenAccount: address.toString(),
  };
};

// Strings only: PublicKey also accepts numbers, arrays and some objects, which created junk
// users or server errors when sent in a request body.
export const isValidSolanaAddress = (address) => {
  if (typeof address !== 'string') return false;
  try {
    new PublicKey(address);
    return true;
  } catch (error) {
    return false;
  }
};

