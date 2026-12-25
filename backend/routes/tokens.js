import express from 'express';
import rateLimit from 'express-rate-limit';
import { getTokenMints } from '../config/solana.js';
import { getTokenBalance, isValidSolanaAddress, mintTokensToPlayer } from '../utils/solana.js';
import { UnknownOutcomeError } from '../utils/send.js';
import { authenticateToken } from '../middleware/auth.js';
import User from '../models/User.js';
import { RULES, MONSTERS_PER_TOKEN, normalizeTokenType, utcDay } from '../config/rules.js';

const router = express.Router();

const mintLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: RULES.MINT_RATE_LIMIT_PER_MINUTE,
  message: { error: 'Too many mint requests. Please try again later.' },
  standardHeaders: true,
  legacyHeaders: false,
  skip: (req) => {
    return req.path.includes('/health') || req.path.includes('/balance');
  }
});

router.get('/balance/:walletAddress', async (req, res) => {
  try {
    const { walletAddress } = req.params;

    if (!isValidSolanaAddress(walletAddress)) {
      return res.status(400).json({ error: 'Invalid wallet address' });
    }

    const tokenMints = getTokenMints();
    
    const balances = await Promise.all([
      getTokenBalance(tokenMints.APPLE_JUICE?.toString(), walletAddress),
      getTokenBalance(tokenMints.ORANGE_JUICE?.toString(), walletAddress),
      getTokenBalance(tokenMints.GRAPE_SODA?.toString(), walletAddress),
    ]);

    res.json({
      walletAddress,
      balances: {
        appleJuice: balances[0],
        orangeJuice: balances[1],
        grapeSoda: balances[2],
      },
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

// Minting is decided by the server, not the client:
// - the player must have enough monster credits from finished hunts (1, 2 or 3 per cocktail),
// - at most RULES.MINT_DAILY_CAP mints per wallet per UTC day,
// - at least RULES.MINT_COOLDOWN_SECONDS between mints.
// Credits and counters are reserved atomically before the transaction and refunded if it fails.
// If the result is unknown nothing is refunded, because the cocktail may have been minted.
router.post('/mint', mintLimiter, authenticateToken, async (req, res) => {
  const tokenType = normalizeTokenType(req.body?.tokenType);
  if (!tokenType) {
    return res.status(400).json({
      error: 'Invalid token type. Use: APPLE_JUICE, ORANGE_JUICE, or GRAPE_SODA',
    });
  }

  const mintAddress = getTokenMints()[tokenType];
  if (!mintAddress) {
    return res.status(500).json({ error: 'Token mint not configured' });
  }

  const userId = req.user.userId;
  const walletAddress = req.user.walletAddress;
  const cost = MONSTERS_PER_TOKEN[tokenType];
  const now = new Date();
  const today = utcDay(now);
  const cooldownCutoff = new Date(now.getTime() - RULES.MINT_COOLDOWN_SECONDS * 1000);

  let reserved = null;
  try {
    // New day: reset the counter.
    await User.updateOne({ _id: userId, mintDay: { $ne: today } }, { $set: { mintDay: today, mintsToday: 0 } });

    reserved = await User.findOneAndUpdate(
      {
        _id: userId,
        walletAddress,
        mintDay: today,
        mintsToday: { $lt: RULES.MINT_DAILY_CAP },
        monsterCredits: { $gte: cost },
        $or: [{ lastMintAt: null }, { lastMintAt: { $lte: cooldownCutoff } }],
      },
      { $inc: { mintsToday: 1, monsterCredits: -cost }, $set: { lastMintAt: now } },
      { returnDocument: 'before' }
    );

    if (!reserved) {
      const user = await User.findById(userId);
      if (!user) return res.status(404).json({ error: 'User not found' });
      if (user.monsterCredits < cost) {
        return res.status(403).json({
          error: `Not enough monsters. ${tokenType} needs ${cost}, you have ${user.monsterCredits}. Catch more in a hunt.`,
          monsterCredits: user.monsterCredits,
        });
      }
      if (user.mintDay === today && user.mintsToday >= RULES.MINT_DAILY_CAP) {
        return res.status(429).json({ error: `Daily mint limit reached (${RULES.MINT_DAILY_CAP}). Try again tomorrow.` });
      }
      return res.status(429).json({ error: `Please wait ${RULES.MINT_COOLDOWN_SECONDS} seconds between mints.` });
    }

    console.log(`🪙 Minting ${tokenType} to ${walletAddress}`);
    const signature = await mintTokensToPlayer(mintAddress.toString(), walletAddress, 1);
    // The token exists now: a database error in this counter must not give the credits back.
    await User.updateOne({ _id: userId }, { $inc: { totalTokensMinted: 1 } }).catch((counterError) =>
      console.error('Mint counter update failed:', counterError)
    );
    console.log(`Mint successful: ${tokenType} to ${walletAddress}, signature: ${signature}`);

    res.json({
      success: true,
      signature,
      walletAddress,
      tokenType,
      amount: 1,
      monsterCredits: reserved.monsterCredits - cost,
    });
  } catch (error) {
    console.error('❌ Mint error:', error.message);

    if (reserved && !(error instanceof UnknownOutcomeError)) {
      // Give back what was reserved, so a failed transaction costs the player nothing.
      await User.updateOne(
        { _id: userId },
        { $inc: { mintsToday: -1, monsterCredits: cost }, $set: { lastMintAt: reserved.lastMintAt } }
      ).catch((refundError) => console.error('Mint refund failed:', refundError));
    }

    if (error instanceof UnknownOutcomeError) {
      return res.status(502).json({
        error: 'The mint was sent but not confirmed yet. Check your wallet before trying again.',
        signature: error.signature,
      });
    }

    if (error.message.includes('mint authority')) {
      return res.status(403).json({
        error: 'Mint authority validation failed. Please contact support.',
        details: process.env.NODE_ENV === 'development' ? error.message : undefined,
      });
    }

    if (error.message.includes('Invalid mint address')) {
      return res.status(400).json({
        error: 'Invalid mint address. Token configuration error.',
        details: process.env.NODE_ENV === 'development' ? error.message : undefined,
      });
    }

    res.status(500).json({
      error: 'Server error during minting',
      details: process.env.NODE_ENV === 'development' ? error.message : undefined,
    });
  }
});

export default router;

