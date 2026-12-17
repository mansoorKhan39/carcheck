// Writes the finished agent state into the Report document.
async function save(report, s, meta) {
  Object.assign(report, {
    status: 'DONE', progress: 100,
    verdict: s.verdict,
    priceRange: { low: s.prediction.fair_low, mid: s.prediction.fair_mid, high: s.prediction.fair_high },
    confidence: s.prediction.confidence,
    anomaly: { isAnomaly: s.anomaly.is_anomaly, score: s.anomaly.anomaly_score, priceRatio: s.anomaly.price_ratio },
    flags: s.flags, comparables: s.comparables, checklist: s.checklist,
    sellerQuestions: s.sellerQuestions, drafts: s.drafts, negotiation: s.negotiation, summary: s.summary,
    modelInfo: { trainedOn: s.prediction.trained_on, agent: meta.agent, llm: meta.provider },
  });
  await report.save();
}
module.exports = { save };
