const mongoose = require('mongoose');
// Curated model-fault notes: checklists must come from here, not free LLM invention.
module.exports = mongoose.model(
  'ChecklistKnowledge',
  new mongoose.Schema(
    {
      make: String,
      model: String,
      commonFaults: [String],
      checklistItems: [String],
    },
    { timestamps: true }
  )
);
