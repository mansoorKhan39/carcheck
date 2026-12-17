const mongoose = require('mongoose');
module.exports = mongoose.model(
  'Feedback',
  new mongoose.Schema(
    {
      reportId: { type: mongoose.Schema.Types.ObjectId, ref: 'Report', required: true },
      userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
      correct: { type: Boolean, required: true },
      note: String,
    },
    { timestamps: true }
  )
);
