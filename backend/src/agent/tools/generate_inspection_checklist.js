const generic = require('../../data/generic-checklist.json');
module.exports = {
  name: 'generate_inspection_checklist',
  description: 'Build the inspection checklist: a reviewed general checklist plus model-specific checks from the curated knowledge base when that model is in it. Takes no arguments.',
  required: true,
  async run(ctx) {
    const items = [];
    for (const g of generic) for (const item of g.items) items.push({ item, group: g.group, done: false });
    if (ctx.fields.ncp === true) {
      for (const item of [
        "Ask for the car's registration or profiling record and check that the chassis and engine numbers match the car",
        'Ask the seller where the car can be driven and how it can be sold or transferred later',
        'Compare the price with other NCP cars in Swat and Malakand (our price data covers registered cars)',
      ]) items.push({ item, group: 'NCP car', done: false });
    }
    const kb = await ctx.services.knowledge.forModel(ctx.fields.make, ctx.fields.model);
    let modelSpecific = 0;
    if (kb) {
      for (const f of kb.commonFaults || []) { items.push({ item: `Known weak point to check: ${f}`, group: 'Model-specific', done: false }); modelSpecific++; }
      for (const c of kb.checklistItems || []) { items.push({ item: c, group: 'Model-specific', done: false }); modelSpecific++; }
    }
    ctx.state.checklist = items;
    return { totalItems: items.length, modelSpecificItems: modelSpecific };
  },
  summarize: (r) => `${r.totalItems} checklist items (${r.modelSpecificItems ? `${r.modelSpecificItems} model-specific` : 'no model-specific notes for this model yet'})`,
};
