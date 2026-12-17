const { fmt } = require('./_car');
module.exports = {
  name: 'find_comparables',
  description: 'Find up to 10 similar listings (same make and model, similar year) from our database. Needs predict_fair_price first. Takes no arguments.',
  requires: ['predict_fair_price'],
  required: true,
  async run(ctx) {
    const list = await ctx.services.findComparables(ctx.fields, ctx.state.prediction);
    ctx.state.comparables = list;
    const prices = list.map((l) => l.price).sort((a, b) => a - b);
    return { count: list.length, minPrice: prices[0] || null, medianPrice: prices.length ? prices[Math.floor(prices.length / 2)] : null, maxPrice: prices[prices.length - 1] || null };
  },
  summarize: (r) => (r.count ? `${r.count} similar listings, PKR ${fmt(r.minPrice)} to ${fmt(r.maxPrice)}` : 'No similar listings in our database'),
};
