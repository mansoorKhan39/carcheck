// Load curated model-specific notes into MongoDB (collection checklist_knowledge).
// Usage: node scripts/seed-knowledge.js src/data/knowledge-template.json
require('dotenv').config();
const fs = require('fs');
const mongoose = require('mongoose');
const ChecklistKnowledge = require('../src/models/ChecklistKnowledge');

const clean = (arr) => (arr || []).map((x) => String(x).trim()).filter((x) => x && !x.startsWith('<'));

(async () => {
  const file = process.argv[2];
  if (!file) return console.log('Usage: node scripts/seed-knowledge.js <json file>');
  const { entries } = JSON.parse(fs.readFileSync(file, 'utf8'));
  await mongoose.connect(process.env.MONGODB_URI);
  let n = 0;
  for (const e of entries) {
    const doc = { make: e.make.toLowerCase().trim(), model: e.model.toLowerCase().trim(),
      commonFaults: clean(e.commonFaults), checklistItems: clean(e.checklistItems) };
    if (!doc.commonFaults.length && !doc.checklistItems.length) continue; // placeholders only
    await ChecklistKnowledge.findOneAndUpdate({ make: doc.make, model: doc.model }, doc, { upsert: true });
    n++;
  }
  console.log(`Saved ${n} knowledge entries`);
  await mongoose.disconnect();
})();
