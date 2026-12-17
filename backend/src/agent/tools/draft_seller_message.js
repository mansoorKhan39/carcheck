const { buildSellerQuestions } = require('../../rules/questions');
const { templateMessages } = require('../../rules/messages');
const { extractJson } = require('../../llm/json');
const { validateDrafts } = require('../guard');
const { DRAFT_SYSTEM_PROMPT } = require('../prompt');

module.exports = {
  name: 'draft_seller_message',
  description: 'Prepare the questions to ask the seller and draft a polite message in English and Roman Urdu that includes the negotiation target. Needs compute_negotiation_target first. Takes no arguments.',
  requires: ['compute_negotiation_target'],
  required: true,
  async run(ctx) {
    const { fields, state } = ctx;
    const questions = buildSellerQuestions(fields, state.flags);
    state.sellerQuestions = questions.map((q) => q.en);
    let drafts = templateMessages({ fields, negotiation: state.negotiation, questions });
    let source = 'template';
    if (ctx.llm) {
      try {
        const res = await ctx.llm.chat({
          system: DRAFT_SYSTEM_PROMPT, json: true, temperature: 0.3,
          messages: [{ role: 'user', text: JSON.stringify({
            car: { year: fields.year, make: fields.make, model: fields.model, mileageKm: fields.mileage },
            askingPricePKR: fields.price, targetPricePKR: state.negotiation.target,
            questions: questions.slice(0, 6).map((q) => q.en) }) }],
        });
        const allowed = new Set([fields.price, state.negotiation.target, fields.year, fields.mileage].filter(Boolean));
        const ok = validateDrafts(extractJson(res.text), allowed);
        if (ok) { drafts = ok; source = 'ai'; }
      } catch (e) {
        if (e.code && /^AI_/.test(e.code)) throw e; // provider problem: fail the report (NFR-30)
        // bad JSON from the AI: keep the template
      }
    }
    state.drafts = drafts;
    state.draftSource = source;
    return { questions: questions.length, source };
  },
  summarize: (r) => `${r.questions} seller questions and message drafts prepared (${r.source === 'ai' ? 'written by the AI' : 'from template'})`,
};
