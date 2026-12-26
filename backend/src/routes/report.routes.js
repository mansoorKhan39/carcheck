const router = require('express').Router();
const auth = require('../middleware/auth');
const rateLimit = require('express-rate-limit');
const c = require('../controllers/report.controller');
const chat = require('../controllers/chat.controller');
const photo = require('../controllers/photo.controller');
const express = require('express');

const chatLimiter = rateLimit({ windowMs: 60 * 1000, max: 20, keyGenerator: (req) => String(req.user._id) });

const photoLimiter = rateLimit({ windowMs: 60 * 1000, max: 24, keyGenerator: (req) => String(req.user._id) });

const wrap = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

router.use(auth);
router.post('/', wrap(c.create));
router.get('/', wrap(c.list));
router.get('/:id', wrap(c.get));
router.get('/:id/trace', wrap(c.trace));
router.post('/:id/feedback', wrap(c.feedback));
router.patch('/:id/checklist', wrap(c.tick));
router.get('/:id/chat', wrap(chat.history));
router.post('/:id/chat', chatLimiter, wrap(chat.send));
router.post('/:id/inspect', express.json({ limit: '3mb' }), photoLimiter, wrap(photo.inspect));
router.post('/:id/describe', chatLimiter, wrap(photo.describe));
router.post('/:id/reprice', chatLimiter, wrap(photo.reprice));
router.delete('/:id/describe', chatLimiter, wrap(photo.clearDescription));
router.delete('/:id', wrap(c.remove));

module.exports = router;
