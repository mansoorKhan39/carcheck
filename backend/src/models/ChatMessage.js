const mongoose = require('mongoose');
module.exports = mongoose.model(
  'ChatMessage',
  new mongoose.Schema(
    {
      reportId: { type: mongoose.Schema.Types.ObjectId, ref: 'Report', required: true, index: true },
      role: { type: String, enum: ['user', 'assistant'], required: true },
      text: { type: String, required: true },
    },
    { timestamps: true }
  )
);
