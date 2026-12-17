const test = require('node:test');
const assert = require('node:assert');
const tool = require('../src/agent/tools/find_comparables');
const { makeCtx, prediction } = require('../testlib/fakes');

test('find_comparables passes the ML-matched names so "Wagon R" finds the dataset\'s "wagon"', async () => {
  const ctx = makeCtx();
  let args;
  ctx.services.findComparables = async (...a) => { args = a; return []; };
  ctx.state.prediction = prediction({ matched_make: 'suzuki', matched_model: 'wagon' });
  await tool.run(ctx, {});
  assert.strictEqual(args[1].matched_model, 'wagon');
});

test('find_comparables needs the prediction first', () => assert.deepStrictEqual(tool.requires, ['predict_fair_price']));
