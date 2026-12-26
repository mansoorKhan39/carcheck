const mongoose = require('mongoose');

const flagSchema = new mongoose.Schema(
  {
    code: String,
    field: String,
    title: String,
    severity: { type: String, enum: ['LOW', 'MEDIUM', 'HIGH'] },
    confidence: { type: String, enum: ['LOW', 'MEDIUM', 'HIGH'] },
    evidence: String,
  },
  { _id: false }
);

const reportSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    status: { type: String, enum: ['PROCESSING', 'DONE', 'FAILED'], default: 'PROCESSING' },
    progress: { type: Number, default: 0 },
    errorCode: String,
    fields: {
      make: String, model: String, year: Number, mileage: Number, city: String,
      fuel: String, transmission: String, engineCc: Number, price: Number,
    },
    verdict: { type: String, enum: ['GOOD_DEAL', 'FAIR', 'OVERPRICED', 'SUSPICIOUS'] },
    priceRange: { low: Number, mid: Number, high: Number },
    confidence: { type: String, enum: ['LOW', 'MEDIUM', 'HIGH'] },
    anomaly: { isAnomaly: Boolean, score: Number, priceRatio: Number },
    modelInfo: { trainedOn: String, agent: Boolean, llm: String },
    summary: String,
    flags: [flagSchema],
    comparables: [{ make: String, model: String, year: Number, mileage: Number, city: String, price: Number, _id: false }],
    checklist: [{ item: String, group: String, done: { type: Boolean, default: false } }],
    sellerQuestions: [String],
    drafts: { en: String, romanUrdu: String, romanPashto: String },
    negotiation: { target: Number, walkAway: Number, flagDiscount: Number, note: String, script: String, walkAwayReason: String },
    findings: [{
      type: { type: String }, text: String, confidence: String, status: String, quality: String, odometerKm: Number,
      issues: [{ label: String, severity: String, component: String, impactPct: Number, _id: false }],
    }],
    condition: mongoose.Schema.Types.Mixed, // price for the car's condition, computed from the photos
  },
  { timestamps: true }
);

module.exports = mongoose.model('Report', reportSchema);
