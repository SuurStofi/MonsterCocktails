import mongoose from 'mongoose';

const listingSchema = new mongoose.Schema({
  tokenMint: {
    type: String,
    required: true,
    trim: true,
  },
  tokenName: {
    type: String,
    required: true,
    enum: ['Apple Juice', 'Orange Juice', 'Grape Soda'],
  },
  seller: {
    type: String,
    required: true,
    trim: true,
  },
  price: {
    type: Number,
    required: true,
    min: 0,
  },
  amount: {
    type: Number,
    required: true,
    min: 1,
  },
  status: {
    type: String,
    // pending: payment verified, escrow delivery in progress or failed (needs manual check)
    enum: ['active', 'pending', 'sold', 'cancelled'],
    default: 'active',
  },
  buyer: {
    type: String,
    trim: true,
  },
  // Buyer's SOL payment. Unique, so one payment cannot buy two listings.
  transactionSignature: {
    type: String,
    trim: true,
  },
  // Seller's token deposit into escrow. Unique, so one deposit cannot back two listings.
  depositSignature: {
    type: String,
    trim: true,
  },
  // Escrow transfer back to the seller (cancel) or to the buyer (purchase).
  deliverySignature: {
    type: String,
    trim: true,
  },
  createdAt: {
    type: Date,
    default: Date.now,
  },
  updatedAt: {
    type: Date,
    default: Date.now,
  },
});

listingSchema.index({ status: 1, createdAt: -1 });
listingSchema.index({ transactionSignature: 1 }, { unique: true, sparse: true });
listingSchema.index({ depositSignature: 1 }, { unique: true, sparse: true });
listingSchema.index({ seller: 1, status: 1 });

const Listing = mongoose.model('Listing', listingSchema);

export default Listing;

