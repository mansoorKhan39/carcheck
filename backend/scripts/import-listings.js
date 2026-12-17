// Load the cleaned CSV from the ML service into MongoDB (used for "similar listings").
// Usage:  node scripts/import-listings.js ../ml-service/data/clean/listings.csv [--reset]
require('dotenv').config();
require('../src/config/dns-fix');
const fs = require('fs');
const mongoose = require('mongoose');
const Listing = require('../src/models/Listing');
const { parseCsv } = require('../src/utils/csv');

(async () => {
  const file = process.argv[2];
  if (!file) return console.log('Usage: node scripts/import-listings.js <clean listings.csv> [--reset]');
  const rows = parseCsv(fs.readFileSync(file, 'utf8')).map((r) => ({
    make: r.make, model: r.model, year: Number(r.year), mileage: Number(r.mileage),
    city: r.city, price: Number(r.price), sourceNote: r.source_file || 'import',
  })).filter((r) => r.make && r.model && r.year && r.price);
  await mongoose.connect(process.env.MONGODB_URI);
  if (process.argv.includes('--reset')) await Listing.deleteMany({});
  for (let i = 0; i < rows.length; i += 1000) await Listing.insertMany(rows.slice(i, i + 1000));
  console.log(`Imported ${rows.length} listings`);
  await mongoose.disconnect();
})();
