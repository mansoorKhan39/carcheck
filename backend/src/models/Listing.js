const mongoose = require('mongoose');
// Training / comparable records (public datasets + manually collected). No scraping.
const schema = new mongoose.Schema(
  {
    make: String, model: String, year: Number, mileage: Number,
    city: String, price: Number, sourceNote: String,
  },
  { timestamps: true }
);
schema.index({ make: 1, model: 1, year: 1 });
module.exports = mongoose.model('Listing', schema);
