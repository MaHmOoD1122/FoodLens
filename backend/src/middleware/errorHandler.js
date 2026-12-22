function notFoundHandler(req, res) {
  res.status(404).json({
    error: `Route not found: ${req.method} ${req.originalUrl}`,
  });
}

function errorHandler(err, _req, res, _next) {
  const statusCode = err.statusCode || (err.name === 'MulterError' ? 400 : 500);
  const payload = {
    error: err.message || 'Internal server error',
  };
  if (err.details) {
    payload.details = err.details;
  }
  res.status(statusCode).json(payload);
}

module.exports = {
  notFoundHandler,
  errorHandler,
};
