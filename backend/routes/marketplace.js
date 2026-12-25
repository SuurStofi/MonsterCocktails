import express from 'express';
import { body, validationResult } from 'express-validator';
import { authenticateToken, optionalAuth } from '../middleware/auth.js';
import { getTokenMints, TOKEN_NAMES, getAuthorityKeypair } from '../config/solana.js';
import Listing from '../models/Listing.js';
import User from '../models/User.js';
import { transferFromEscrow, getEscrowInfoForMint, getParsedTransaction, getOrCreateAssociatedTokenAccount } from '../utils/solana.js';
import { hasTokenDeposit, hasSolPayment, solToLamports, tokensToRaw } from '../utils/verify.js';
import { UnknownOutcomeError } from '../utils/send.js';

const router = express.Router();

// Query values can also arrive as objects (?seller[$ne]=x), so only known values and plain
// strings are passed on to the database.
const SORT_FIELDS = ['createdAt', 'price', 'amount'];
const LISTING_STATUSES = ['active', 'pending', 'sold', 'cancelled'];

router.get('/listings', optionalAuth, async (req, res) => {
  try {
    const { tokenType, seller, order = 'desc' } = req.query;
    const sortBy = SORT_FIELDS.includes(req.query.sortBy) ? req.query.sortBy : 'createdAt';

    const query = { status: 'active' };
    
    if (tokenType) {
      const tokenName = TOKEN_NAMES[tokenType];
      if (tokenName) {
        query.tokenName = tokenName;
      }
    }
    
    if (seller) {
      if (typeof seller !== 'string') {
        return res.status(400).json({ error: 'Invalid seller' });
      }
      query.seller = seller;
    }

    const sortOrder = order === 'asc' ? 1 : -1;
    const listings = await Listing.find(query)
      .sort({ [sortBy]: sortOrder })
      .limit(100);

    res.json({ listings });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

router.get('/listings/:id', async (req, res) => {
  try {
    const listing = await Listing.findById(req.params.id);
    
    if (!listing) {
      return res.status(404).json({ error: 'Listing not found' });
    }

    res.json({ listing });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

// Get escrow info (authority and token account) for a specific token type
router.get('/escrow/:tokenType', authenticateToken, async (req, res) => {
  try {
    const { tokenType } = req.params;
    const tokenMints = getTokenMints();
    const mintAddress = tokenMints[tokenType];

    if (!mintAddress) {
      return res.status(400).json({ error: 'Token not configured' });
    }

    const info = await getEscrowInfoForMint(mintAddress.toString());
    res.json({
      tokenMint: mintAddress.toString(),
      escrowAuthority: info.escrowAuthority,
      escrowTokenAccount: info.escrowTokenAccount,
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

// Create a listing. The seller first sends the tokens to escrow, then calls this with that
// transaction's signature. The server checks the deposit on chain before listing anything.
router.post(
  '/listings',
  authenticateToken,
  [
    body('tokenType').isIn(['APPLE_JUICE', 'ORANGE_JUICE', 'GRAPE_SODA']).withMessage('Invalid token type'),
    body('price').isFloat({ min: 0.001 }).withMessage('Price must be greater than 0.001 SOL'),
    body('amount').isInt({ min: 1, max: 1000000 }).withMessage('Amount must be a whole number greater than 0'),
    body('depositSignature').isString().notEmpty().withMessage('depositSignature (the escrow transfer) is required'),
  ],
  async (req, res) => {
    try {
      const errors = validationResult(req);
      if (!errors.isEmpty()) {
        return res.status(400).json({ errors: errors.array() });
      }

      const { tokenType, price, depositSignature } = req.body;
      const amount = parseInt(req.body.amount, 10);
      const { walletAddress } = req.user;

      const mintAddress = getTokenMints()[tokenType];
      if (!mintAddress) {
        return res.status(400).json({ error: 'Token not configured' });
      }

      if (await Listing.exists({ depositSignature })) {
        return res.status(409).json({ error: 'This deposit is already used by another listing' });
      }

      const authority = getAuthorityKeypair();
      const { address: escrowAccount } = await getOrCreateAssociatedTokenAccount(mintAddress, authority.publicKey);
      const parsedTx = await getParsedTransaction(depositSignature);

      const deposited = hasTokenDeposit(parsedTx, {
        ownerAddress: walletAddress,
        destinationTokenAccount: escrowAccount.toString(),
        mintAddress: mintAddress.toString(),
        rawAmount: tokensToRaw(amount),
      });

      if (!deposited) {
        return res.status(400).json({
          error: 'Deposit not found: the transaction must be confirmed and send exactly this amount from your wallet to escrow',
        });
      }

      const listing = new Listing({
        tokenMint: mintAddress.toString(),
        tokenName: TOKEN_NAMES[tokenType],
        seller: walletAddress,
        price,
        amount,
        status: 'active',
        depositSignature,
      });

      await listing.save();

      await User.findOneAndUpdate(
        { walletAddress },
        { $inc: { totalListingsCreated: 1 } }
      );

      res.status(201).json({
        success: true,
        message: 'Listing created successfully',
        listing,
      });
    } catch (error) {
      if (error?.code === 11000) {
        return res.status(409).json({ error: 'This deposit is already used by another listing' });
      }
      console.error(error);
      res.status(500).json({ error: 'Server error' });
    }
  }
);

// Send a claimed listing's tokens out of escrow. The signature is stored before the transfer is
// sent, so whatever happens next, a pending listing shows which transaction to look up.
const sendFromEscrow = (listing, recipient) =>
  transferFromEscrow(listing.tokenMint, recipient, Number(listing.amount), {
    listingId: listing._id,
    onSigned: (deliverySignature) => Listing.updateOne({ _id: listing._id }, { $set: { deliverySignature } }),
  });

// Cancel a listing and return the escrowed tokens to the seller.
router.delete('/listings/:id', authenticateToken, async (req, res) => {
  try {
    const { walletAddress } = req.user;
    const listing = await Listing.findById(req.params.id);

    if (!listing) {
      return res.status(404).json({ error: 'Listing not found' });
    }

    if (listing.seller !== walletAddress) {
      return res.status(403).json({ error: 'You cannot delete someone else\'s listing' });
    }

    // Claim the listing atomically, so it cannot be bought or cancelled twice meanwhile. It stays
    // "pending" until the refund is settled, so a crash in between leaves it visible.
    const claimed = await Listing.findOneAndUpdate(
      { _id: listing._id, status: 'active' },
      { $set: { status: 'pending', updatedAt: new Date() } },
      { returnDocument: 'after' }
    );

    if (!claimed) {
      return res.status(400).json({ error: 'Listing is not active' });
    }

    // Listings made before deposits were checked have no verified deposit: nothing to return.
    let refundSignature;
    if (claimed.depositSignature) {
      try {
        refundSignature = await sendFromEscrow(claimed, walletAddress);
      } catch (transferError) {
        console.error('Escrow refund error:', transferError);
        if (transferError instanceof UnknownOutcomeError) {
          // The tokens may already be back with the seller. Reopening the listing would let them
          // be paid out of escrow a second time, so it stays pending for a manual check.
          return res.status(502).json({
            error: 'The refund was sent but not confirmed yet. Check your wallet; contact support if the tokens do not arrive.',
            refundSignature: transferError.signature,
          });
        }
        await Listing.updateOne(
          { _id: claimed._id },
          { $set: { status: 'active', updatedAt: new Date() }, $unset: { deliverySignature: 1 } }
        );
        return res.status(500).json({ error: 'Could not return your tokens from escrow. The listing is still active.' });
      }
    }

    // Outside the try block: the tokens are already returned, so a database error here must
    // not reopen the listing.
    await Listing.updateOne({ _id: claimed._id }, { $set: { status: 'cancelled', updatedAt: new Date() } });

    res.json({
      success: true,
      message: 'Listing cancelled',
      refundSignature,
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

router.post('/buy/:id', authenticateToken, async (req, res) => {
  try {
    const { walletAddress } = req.user;
    const listing = await Listing.findById(req.params.id);

    if (!listing) {
      return res.status(404).json({ error: 'Listing not found' });
    }

    if (listing.status !== 'active') {
      return res.status(400).json({ error: 'Listing is not active' });
    }

    if (listing.seller === walletAddress) {
      return res.status(400).json({ error: 'You cannot buy your own listing' });
    }

    res.json({
      success: true,
      transactionDetails: {
        seller: listing.seller,
        tokenMint: listing.tokenMint,
        price: listing.price,
        amount: listing.amount,
        listingId: listing._id,
      },
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

// Confirm a purchase. The buyer has paid the seller in SOL; the server checks that payment
// on chain, then sends the escrowed tokens to the buyer.
router.post(
  '/confirm-purchase',
  authenticateToken,
  [
    body('listingId').isMongoId().withMessage('Invalid listing ID'),
    body('transactionSignature').isString().notEmpty().withMessage('Transaction signature is required'),
  ],
  async (req, res) => {
    try {
      const errors = validationResult(req);
      if (!errors.isEmpty()) {
        return res.status(400).json({ errors: errors.array() });
      }

      const { listingId, transactionSignature } = req.body;
      const { walletAddress } = req.user;

      const listing = await Listing.findById(listingId);

      if (!listing) {
        return res.status(404).json({ error: 'Listing not found' });
      }

      if (listing.status !== 'active') {
        return res.status(400).json({ error: 'Listing is not active' });
      }

      if (listing.seller === walletAddress) {
        return res.status(400).json({ error: 'You cannot buy your own listing' });
      }

      if (await Listing.exists({ transactionSignature })) {
        return res.status(409).json({ error: 'This payment was already used' });
      }

      const parsedTx = await getParsedTransaction(transactionSignature);
      const paid = hasSolPayment(parsedTx, {
        fromAddress: walletAddress,
        toAddress: listing.seller,
        minLamports: solToLamports(listing.price),
        notBefore: listing.createdAt,
      });

      if (!paid) {
        return res.status(402).json({
          error: 'Payment not found: the transaction must be confirmed and pay the seller the full price from your wallet',
        });
      }

      // Claim the listing atomically. The unique index on transactionSignature also stops reuse.
      const claimed = await Listing.findOneAndUpdate(
        { _id: listing._id, status: 'active' },
        { $set: { status: 'pending', buyer: walletAddress, transactionSignature, updatedAt: new Date() } },
        { returnDocument: 'after' }
      );

      if (!claimed) {
        return res.status(409).json({ error: 'Listing was just sold or cancelled. Contact support with your transaction signature for a refund.' });
      }

      try {
        claimed.deliverySignature = await sendFromEscrow(claimed, walletAddress);
      } catch (transferError) {
        // Payment is verified, so keep the listing as pending for a manual retry instead of reopening it.
        console.error('Escrow transfer error:', transferError);
        if (!(transferError instanceof UnknownOutcomeError)) {
          // Nothing was sent, so there is no transaction to look up.
          await Listing.updateOne({ _id: claimed._id }, { $unset: { deliverySignature: 1 } });
        }
        return res.status(500).json({ error: 'Payment received, but the tokens are not confirmed as delivered. Contact support with your transaction signature.' });
      }

      claimed.status = 'sold';
      claimed.updatedAt = new Date();
      await claimed.save();

      await User.findOneAndUpdate(
        { walletAddress },
        { $inc: { totalPurchases: 1 } }
      );

      res.json({
        success: true,
        message: 'Purchase confirmed successfully',
        deliverySignature: claimed.deliverySignature,
      });
    } catch (error) {
      if (error?.code === 11000) {
        return res.status(409).json({ error: 'This payment was already used' });
      }
      console.error(error);
      res.status(500).json({ error: 'Server error' });
    }
  }
);

router.get('/my-listings', authenticateToken, async (req, res) => {
  try {
    const { walletAddress } = req.user;
    const status = LISTING_STATUSES.includes(req.query.status) ? req.query.status : 'active';

    const listings = await Listing.find({
      seller: walletAddress,
      status,
    }).sort({ createdAt: -1 });

    res.json({ listings });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

export default router;

