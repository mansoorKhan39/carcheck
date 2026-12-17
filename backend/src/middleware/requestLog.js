// One line per request in the server window: "POST /api/v1/auth/login 401 12ms".
// Logs only method, path (no query string), status and time. Never bodies, passwords or tokens.
function requestLog(req, res, next) {
  const start = Date.now();
  res.on('finish', () => {
    const path = String(req.originalUrl || req.url).split('?')[0];
    console.log(`${req.method} ${path} ${res.statusCode} ${Date.now() - start}ms`);
  });
  next();
}

module.exports = requestLog;
