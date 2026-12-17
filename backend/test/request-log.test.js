const test = require('node:test');
const assert = require('node:assert');
const { EventEmitter } = require('node:events');
const requestLog = require('../src/middleware/requestLog');

test('logs method, path without query, status and time; never the query string', () => {
  const lines = [];
  const original = console.log;
  console.log = (l) => lines.push(l);
  try {
    const res = new EventEmitter();
    res.statusCode = 401;
    let called = false;
    requestLog({ method: 'POST', originalUrl: '/api/v1/auth/login?token=SECRET' }, res, () => { called = true; });
    assert.strictEqual(called, true, 'must call next()');
    res.emit('finish');
  } finally {
    console.log = original;
  }
  assert.strictEqual(lines.length, 1);
  assert.match(lines[0], /^POST \/api\/v1\/auth\/login 401 \d+ms$/);
  assert.doesNotMatch(lines[0], /SECRET/);
});
