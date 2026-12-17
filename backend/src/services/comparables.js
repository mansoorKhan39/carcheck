const Listing = require('../models/Listing');

// FR-25: up to 10 similar listings (same make+model, year within 2). Closest first.
// closeness = year difference + mileage difference / 30,000 km  (our own simple heuristic)
// Uses the names the ML service matched in the training data (e.g. "Wagon R" -> "wagon"), so names line up.
async function findComparables(fields, prediction, limit = 10) {
  const make = (prediction && prediction.matched_make) || fields.make.trim().toLowerCase();
  const model = (prediction && prediction.matched_model) || fields.model.trim().toLowerCase();
  const rows = await Listing.find({
    make, model, year: { $gte: fields.year - 2, $lte: fields.year + 2 },
  }).limit(300).lean();
  const score = (l) => Math.abs(l.year - fields.year) + Math.abs((l.mileage || 0) - fields.mileage) / 30000;
  return rows
    .sort((a, b) => score(a) - score(b))
    .slice(0, limit)
    .map((l) => ({ make: l.make, model: l.model, year: l.year, mileage: l.mileage, city: l.city, price: l.price }));
}

module.exports = { findComparables };
