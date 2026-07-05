const winston = require('winston');

// Structured JSON logging is essential for AWS CloudWatch Logs integration.
// CloudWatch Logs Insights can easily parse JSON fields like level, message, timestamp, and metadata.
const logger = winston.createLogger({
  level: process.env.LOG_LEVEL || 'info',
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.errors({ stack: true }),
    winston.format.json()
  ),
  defaultMeta: { service: 'cloud-ops-api', environment: process.env.NODE_ENV || 'development' },
  transports: [
    new winston.transports.Console({
      format: process.env.NODE_ENV === 'production'
        ? winston.format.json()
        : winston.format.combine(
            winston.format.colorize(),
            winston.format.simple()
          )
    })
  ]
});

module.exports = logger;
