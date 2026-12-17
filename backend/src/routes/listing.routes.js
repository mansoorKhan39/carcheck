const router = require('express').Router();
const rateLimit = require('express-rate-limit');
const auth = require('../middleware/auth');
const c = require('../controllers/listing.controller');

const wrap = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
// parsing costs an AI call, so it has its own tighter limit per user
const limiter = rateLimit({ windowMs: 60 * 1000, max: 10, keyGenerator: (req) => String(req.user._id) });

router.use(auth);
router.post('/parse', limiter, wrap(c.parse));

module.exports = router;
