const express = require('express');
const cors = require('cors');
const dotenv = require('dotenv');
const logger = require('./utils/logger');
const { register, httpRequestDurationMicroseconds, httpRequestsTotal, errorCounter } = require('./utils/metrics');
const apiRoutes = require('./routes/api');

dotenv.config();

const app = express();

// Middleware
app.use(cors());
app.use(express.json());

// Prometheus metric collection & structured logging middleware
app.use((req, res, next) => {
  const end = httpRequestDurationMicroseconds.startTimer();
  res.on('finish', () => {
    // Record request duration and total counts for Prometheus/CloudWatch metrics
    end({ method: req.method, route: req.route ? req.route.path : req.path, status_code: res.statusCode });
    httpRequestsTotal.inc({ method: req.method, route: req.route ? req.route.path : req.path, status_code: res.statusCode });
    
    // Log access in structured JSON
    if (res.statusCode >= 400) {
      logger.warn(`HTTP ${res.statusCode} - ${req.method} ${req.originalUrl}`, {
        method: req.method,
        url: req.originalUrl,
        statusCode: res.statusCode,
        ip: req.ip
      });
    } else {
      logger.info(`HTTP ${res.statusCode} - ${req.method} ${req.originalUrl}`, {
        method: req.method,
        url: req.originalUrl,
        statusCode: res.statusCode
      });
    }
  });
  next();
});

// Root endpoint
app.get('/', (req, res) => {
  res.status(200).json({
    service: 'AWS DevOps Free-Tier Production API',
    status: 'Running',
    documentation: '/api/products',
    healthCheck: '/health',
    metrics: '/metrics'
  });
});

// Mount API routes
app.use('/', apiRoutes);

// Prometheus metrics endpoint for CloudWatch Agent scraping
app.get('/metrics', async (req, res) => {
  try {
    res.set('Content-Type', register.contentType);
    res.end(await register.metrics());
  } catch (err) {
    errorCounter.inc({ type: 'metrics_error', route: '/metrics' });
    logger.error('Error generating Prometheus metrics', { error: err.message });
    res.status(500).end(err.message);
  }
});

// Global 404 handler
app.use((req, res) => {
  errorCounter.inc({ type: '404_not_found', route: req.originalUrl });
  res.status(404).json({ success: false, message: 'Endpoint not found' });
});

// Global Error Handler
app.use((err, req, res, next) => {
  errorCounter.inc({ type: 'unhandled_exception', route: req.originalUrl });
  logger.error('Unhandled Server Exception', { error: err.message, stack: err.stack });
  res.status(500).json({ success: false, message: 'Internal Server Error' });
});

module.exports = app;
