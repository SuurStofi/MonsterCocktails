import crypto from 'crypto';
import mongoose from 'mongoose';
import { RULES } from '../config/rules.js';

const userSchema = new mongoose.Schema({
  walletAddress: {
    type: String,
    required: true,
    unique: true,
    trim: true,
  },
  // Login challenge. Single use, expires after RULES.NONCE_TTL_SECONDS.
  nonce: {
    type: String,
    required: true,
  },
  loginMessage: {
    type: String,
    default: '',
  },
  nonceExpiresAt: {
    type: Date,
    default: () => new Date(0),
  },
  createdAt: {
    type: Date,
    default: Date.now,
  },
  lastLogin: {
    type: Date,
    default: Date.now,
  },
  totalListingsCreated: {
    type: Number,
    default: 0,
  },
  totalPurchases: {
    type: Number,
    default: 0,
  },

  // Game progress tracked by the server, so minting cannot be requested at will.
  // The current hunt (one at a time).
  activeHuntId: {
    type: String,
    default: null,
  },
  activeHuntStartedAt: {
    type: Date,
    default: null,
  },
  // Monsters caught in finished hunts and not yet turned into a minted cocktail.
  monsterCredits: {
    type: Number,
    default: 0,
    min: 0,
  },
  // Daily mint cap and cooldown.
  mintDay: {
    type: String,
    default: '',
  },
  mintsToday: {
    type: Number,
    default: 0,
  },
  lastMintAt: {
    type: Date,
    default: null,
  },
  totalTokensMinted: {
    type: Number,
    default: 0,
  },
  // Cloud backup of the game's local save (see utils/save.js). Never used for minting.
  cloudSave: {
    type: mongoose.Schema.Types.Mixed,
    default: null,
  },
  cloudSaveAt: {
    type: Number,
    default: 0,
  },
});

export const newNonce = () => crypto.randomBytes(16).toString('hex');

// Sign-In-With-Solana style message: domain, wallet, nonce, issue and expiry times.
export const buildLoginMessage = ({ walletAddress, nonce, issuedAt, expiresAt }) =>
  [
    `${RULES.LOGIN_DOMAIN} wants you to sign in with your Solana account:`,
    walletAddress,
    '',
    'Login to monster-cocktail Marketplace',
    '',
    `Nonce: ${nonce}`,
    `Issued At: ${issuedAt.toISOString()}`,
    `Expiration Time: ${expiresAt.toISOString()}`,
  ].join('\n');

userSchema.methods.generateNonce = function () {
  const issuedAt = new Date();
  const expiresAt = new Date(issuedAt.getTime() + RULES.NONCE_TTL_SECONDS * 1000);
  this.nonce = newNonce();
  this.nonceExpiresAt = expiresAt;
  this.loginMessage = buildLoginMessage({
    walletAddress: this.walletAddress,
    nonce: this.nonce,
    issuedAt,
    expiresAt,
  });
  return this.nonce;
};

const User = mongoose.model('User', userSchema);

export default User;
