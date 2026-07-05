const express = require('express');
const router = express.Router();
const { S3Client, ListObjectsV2Command } = require('@aws-sdk/client-s3');
const { getSignedUrl } = require('@aws-sdk/s3-request-presigner');
const { PutObjectCommand } = require('@aws-sdk/client-s3');
const logger = require('../utils/logger');
const { errorCounter } = require('../utils/metrics');

// Initialize S3 client. In production on EC2, this automatically picks up
// credentials from the IAM Instance Profile (least privilege).
const s3Client = new S3Client({
  region: process.env.AWS_REGION || 'us-east-1'
});

const S3_BUCKET = process.env.S3_BUCKET_NAME || 'devops-assignment-assets-bucket';

// In-memory data store for demonstration
let products = [
  { id: 1, name: 'Cloud Monitor Dashboard', price: 99.99, status: 'Active' },
  { id: 2, name: 'Automated CI/CD Pipeline', price: 149.50, status: 'Active' },
  { id: 3, name: 'IAM Least Privilege Kit', price: 49.00, status: 'Active' }
];

/**
 * @route   GET /health
 * @desc    Health check endpoint for AWS Target Groups, API Gateway, and uptime monitoring
 */
router.get('/health', (req, res) => {
  res.status(200).json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    memoryUsage: process.memoryUsage(),
    version: process.env.APP_VERSION || '1.0.0'
  });
});

/**
 * @route   GET /api/products
 * @desc    Retrieve product catalog
 */
router.get('/api/products', (req, res) => {
  logger.info('Fetched product catalog', { count: products.length });
  res.status(200).json({
    success: true,
    data: products
  });
});

/**
 * @route   POST /api/products
 * @desc    Create a new product
 */
router.post('/api/products', (req, res) => {
  const { name, price } = req.body;
  if (!name || !price) {
    errorCounter.inc({ type: 'validation_error', route: '/api/products' });
    logger.warn('Failed product creation: missing fields', { body: req.body });
    return res.status(400).json({ success: false, message: 'Name and price are required' });
  }

  const newProduct = {
    id: products.length + 1,
    name,
    price: parseFloat(price),
    status: 'Active'
  };

  products.push(newProduct);
  logger.info('Created new product', { productId: newProduct.id });
  res.status(201).json({ success: true, data: newProduct });
});

/**
 * @route   GET /api/s3/files
 * @desc    List static assets or backups stored in AWS S3 bucket
 */
router.get('/api/s3/files', async (req, res) => {
  if (!process.env.S3_BUCKET_NAME && process.env.NODE_ENV !== 'production') {
    // Return mock data for local testing when S3 bucket is not configured
    return res.status(200).json({
      success: true,
      mode: 'mock',
      bucket: S3_BUCKET,
      files: [
        { Key: 'backups/db-backup-2026-07-01.tar.gz', Size: 450392, LastModified: new Date() },
        { Key: 'assets/logo.png', Size: 12043, LastModified: new Date() }
      ]
    });
  }

  try {
    const command = new ListObjectsV2Command({ Bucket: S3_BUCKET, MaxKeys: 20 });
    const response = await s3Client.send(command);
    logger.info('Listed S3 objects successfully', { bucket: S3_BUCKET, keyCount: response.KeyCount });
    res.status(200).json({
      success: true,
      bucket: S3_BUCKET,
      files: response.Contents || []
    });
  } catch (error) {
    errorCounter.inc({ type: 's3_error', route: '/api/s3/files' });
    logger.error('Error fetching from S3', { error: error.message, stack: error.stack });
    res.status(500).json({ success: false, message: 'Failed to access S3 storage', details: error.message });
  }
});

/**
 * @route   POST /api/s3/presigned-url
 * @desc    Generate a presigned URL for secure client-side S3 file upload without exposing IAM credentials
 */
router.post('/api/s3/presigned-url', async (req, res) => {
  const { fileName, fileType } = req.body;
  if (!fileName || !fileType) {
    return res.status(400).json({ success: false, message: 'fileName and fileType required' });
  }

  try {
    const command = new PutObjectCommand({
      Bucket: S3_BUCKET,
      Key: `uploads/${Date.now()}-${fileName}`,
      ContentType: fileType
    });

    // URL expires in 300 seconds (5 minutes)
    const signedUrl = await getSignedUrl(s3Client, command, { expiresIn: 300 });
    logger.info('Generated presigned URL', { fileName, bucket: S3_BUCKET });
    
    res.status(200).json({
      success: true,
      uploadUrl: signedUrl,
      expiresIn: 300
    });
  } catch (error) {
    errorCounter.inc({ type: 's3_presign_error', route: '/api/s3/presigned-url' });
    logger.error('Failed to generate presigned URL', { error: error.message });
    res.status(500).json({ success: false, message: 'Could not generate upload URL' });
  }
});

/**
 * @route   GET /api/load-test
 * @desc    Endpoint designed for load testing and CPU stress simulation (JMeter / k6 / Locust)
 *          Can simulate latency or CPU spikes to test CloudWatch Alarms and scaling behavior.
 */
router.get('/api/load-test', (req, res) => {
  const startTime = Date.now();
  const iterations = parseInt(req.query.iterations) || 100000;
  
  // Simulate artificial CPU intensive calculation
  let sum = 0;
  for (let i = 0; i < iterations; i++) {
    sum += Math.sqrt(i) * Math.sin(i);
  }

  const duration = Date.now() - startTime;
  logger.debug('Load test endpoint triggered', { duration, iterations });
  
  res.status(200).json({
    success: true,
    message: 'Load test execution completed',
    computationResult: sum,
    executionTimeMs: duration
  });
});

module.exports = router;
