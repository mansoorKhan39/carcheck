const norm = (s) => (s && String(s).trim() ? String(s).trim() : undefined);
const carPayload = (f) => ({
  make: f.make, model: f.model, year: f.year, mileage: f.mileage,
  city: norm(f.city), fuel: norm(f.fuel), transmission: norm(f.transmission),
  engine_cc: f.engineCc || undefined,
});
const fmt = (n) => Number(n).toLocaleString('en-US');
module.exports = { carPayload, fmt };
