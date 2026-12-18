function notFound(req, res) {
  res.status(404).json({ error: 'NOT_FOUND' });
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, req, res, next) {
  console.error(err);
  if (err.name === 'ZodError') {
    return res.status(400).json({ error: 'VALIDATION_ERROR', details: err.errors });
  }
  if (err.code === 11000) {
    const field = Object.keys(err.keyPattern || {})[0];
    return res.status(409).json({ error: field === 'email' ? 'EMAIL_TAKEN' : 'DUPLICATE_KEY', field });
  }
  if (err.type === 'entity.too.large') return res.status(413).json({ error: 'PAYLOAD_TOO_LARGE' });
  res.status(err.status || 500).json({ error: err.code || 'SERVER_ERROR' });
}

module.exports = { notFound, errorHandler };
