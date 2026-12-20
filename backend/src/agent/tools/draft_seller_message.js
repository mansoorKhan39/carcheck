const { buildSellerQuestions } = require('../../rules/questions');

module.exports = {
  name: 'draft_seller_message',
  description: 'Prepare the questions to ask the seller. Needs compute_negotiation_target first. Takes no arguments.',
  requires: ['compute_negotiation_target'],
  required: true,
  async run(ctx) {
    const { fields, state } = ctx;
    const questions = buildSellerQuestions(fields, state.flags);
    state.sellerQuestions = questions.map((q) => q.en);
    state.drafts = {};
    state.draftSource = 'template';
    return { questions: questions.length };
  },
  summarize: (r) => `${r.questions} questions to ask the seller prepared`,
};
