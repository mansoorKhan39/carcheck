const mongoose = require('mongoose');
// Simulated billing only (no real money).
module.exports = mongoose.model(
  'Subscription',
  new mongoose.Schema(
    {
      userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
      plan: { type: String, enum: ['free', 'report', 'premium'], required: true },
      status: { type: String, enum: ['SIMULATED_ACTIVE', 'CANCELLED'], default: 'SIMULATED_ACTIVE' },
    },
    { timestamps: true }
  )
);
