const { carPayload, fmt } = require('./_car');
module.exports = {
  name: 'predict_fair_price',
  description: 'Predict the fair price range (low, mid, high in PKR) and a confidence level for the listed car with the trained ML model. Takes no arguments.',
  required: true,
  async run(ctx) {
    const r = await ctx.services.ml.predict(carPayload(ctx.fields));
    ctx.state.prediction = r;
    return { fairLow: r.fair_low, fairMid: r.fair_mid, fairHigh: r.fair_high, confidence: r.confidence,
      similarCarsInTrainingData: r.comparable_count, knownModel: r.known_model };
  },
  summarize: (r) => `Fair range PKR ${fmt(r.fairLow)} to ${fmt(r.fairHigh)} (${r.confidence} confidence, ${r.similarCarsInTrainingData} similar cars in training data)`,
};
