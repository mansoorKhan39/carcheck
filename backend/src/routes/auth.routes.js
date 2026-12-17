const router = require('express').Router();
const auth = require('../middleware/auth');
const c = require('../controllers/auth.controller');

// small helper so async errors reach the error handler
const wrap = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

router.post('/register', wrap(c.register));
router.post('/login', wrap(c.login));
router.get('/me', auth, wrap(c.me));
router.delete('/account', auth, wrap(c.deleteAccount)); // FR-07

module.exports = router;
