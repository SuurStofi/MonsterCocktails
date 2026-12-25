import express from 'express';
import jwt from 'jsonwebtoken';
import nacl from 'tweetnacl';
import bs58 from 'bs58';
import { PublicKey } from '@solana/web3.js';
import User, { newNonce } from '../models/User.js';
import { isValidSolanaAddress } from '../utils/solana.js';
import { authenticateToken } from '../middleware/auth.js';

const router = express.Router();

// Step 1: the server creates a single-use login message. Clients must sign `message` exactly.
router.post('/nonce', async (req, res) => {
  try {
    const { walletAddress } = req.body;

    if (!walletAddress || !isValidSolanaAddress(walletAddress)) {
      return res.status(400).json({ error: 'Invalid wallet address' });
    }

    let user = await User.findOne({ walletAddress });

    if (!user) {
      user = new User({ walletAddress, nonce: newNonce() });
    }

    const nonce = user.generateNonce();
    await user.save();

    res.json({
      nonce,
      message: user.loginMessage,
      expiresAt: user.nonceExpiresAt.toISOString(),
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

const verifyLoginSignature = (message, signature, walletAddress) => {
  try {
    const messageBytes = new TextEncoder().encode(message);
    const publicKeyBytes = new PublicKey(walletAddress).toBytes();
    const signatureBytes = bs58.decode(signature);
    if (signatureBytes.length !== nacl.sign.signatureLength) return false;
    return nacl.sign.detached.verify(messageBytes, signatureBytes, publicKeyBytes);
  } catch {
    return false;
  }
};

// Step 2: check the signature, then burn the nonce so the signature cannot be replayed.
router.post('/verify', async (req, res) => {
  try {
    const { walletAddress, signature } = req.body;

    if (!walletAddress || !signature || typeof signature !== 'string') {
      return res.status(400).json({ error: 'Wallet address and signature are required' });
    }

    if (!isValidSolanaAddress(walletAddress)) {
      return res.status(400).json({ error: 'Invalid wallet address' });
    }

    const user = await User.findOne({ walletAddress });

    if (!user || !user.loginMessage) {
      return res.status(404).json({ error: 'No login in progress. Request a nonce first.' });
    }

    if (!user.nonceExpiresAt || user.nonceExpiresAt.getTime() < Date.now()) {
      return res.status(401).json({ error: 'Login message expired. Request a new nonce.' });
    }

    if (!verifyLoginSignature(user.loginMessage, signature, walletAddress)) {
      return res.status(401).json({ error: 'Invalid signature' });
    }

    // Consume the nonce atomically: a second request with the same signature finds no match.
    const consumed = await User.findOneAndUpdate(
      { _id: user._id, nonce: user.nonce },
      {
        $set: {
          nonce: newNonce(),
          loginMessage: '',
          nonceExpiresAt: new Date(0),
          lastLogin: new Date(),
        },
      },
      { returnDocument: 'after' }
    );

    if (!consumed) {
      return res.status(401).json({ error: 'Login message already used. Request a new nonce.' });
    }

    const token = jwt.sign(
      { walletAddress, userId: consumed._id },
      process.env.JWT_SECRET,
      { expiresIn: '7d', algorithm: 'HS256' }
    );

    res.json({
      token,
      user: {
        walletAddress: consumed.walletAddress,
        createdAt: consumed.createdAt,
        lastLogin: consumed.lastLogin,
      },
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

router.get('/me', authenticateToken, async (req, res) => {
  try {
    const user = await User.findById(req.user.userId);

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    res.json({
      walletAddress: user.walletAddress,
      createdAt: user.createdAt,
      lastLogin: user.lastLogin,
      totalListingsCreated: user.totalListingsCreated,
      totalPurchases: user.totalPurchases,
      totalTokensMinted: user.totalTokensMinted,
      monsterCredits: user.monsterCredits,
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

export default router;
