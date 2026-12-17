const mongoose = require('mongoose');

const userSchema = new mongoose.Schema(
  {
    email: { type: String, required: true, unique: true, lowercase: true, trim: true },
    passwordHash: { type: String, required: true },
    name: { type: String, trim: true, default: '' },
    role: { type: String, enum: ['buyer', 'dealer', 'admin'], default: 'buyer' },
    language: { type: String, enum: ['en', 'roman_urdu'], default: 'en' },
    plan: { type: String, enum: ['free', 'report', 'premium'], default: 'free' },
    quota: {
      used: { type: Number, default: 0 },
      limit: { type: Number, default: 2 }, // FR-04: 2 free checks / month
      month: { type: String, default: '' }, // "2026-12", used for reset on the 1st
    },
  },
  { timestamps: true }
);

module.exports = mongoose.model('User', userSchema);
