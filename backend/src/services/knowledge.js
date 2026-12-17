const ChecklistKnowledge = require('../models/ChecklistKnowledge');
// Curated model-specific notes (seeded with scripts/seed-knowledge.js). null when the model is not in it.
async function forModel(make, model) {
  return ChecklistKnowledge.findOne({ make: String(make).trim().toLowerCase(), model: String(model).trim().toLowerCase() }).lean();
}
module.exports = { forModel };
