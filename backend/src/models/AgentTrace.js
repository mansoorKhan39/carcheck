const mongoose = require('mongoose');
module.exports = mongoose.model(
  'AgentTrace',
  new mongoose.Schema(
    {
      reportId: { type: mongoose.Schema.Types.ObjectId, ref: 'Report', required: true, index: true },
      tool: { type: String, required: true },
      summary: String,
      durationMs: Number,
    },
    { timestamps: true }
  )
);
