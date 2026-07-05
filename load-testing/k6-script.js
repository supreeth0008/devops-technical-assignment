import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend } from 'k6/metrics';

// Custom k6 metrics
export let errorRate = new Rate('errors');
export let productLatency = new Trend('product_latency');

// k6 Load Testing Options
export let options = {
  stages: [
    { duration: '30s', target: 20 }, // Ramp up to 20 concurrent virtual users over 30 seconds
    { duration: '1m', target: 50 },  // Maintain 50 virtual users for 1 minute (Peak load)
    { duration: '30s', target: 0 },  // Ramp down to 0 users (Cool down)
  ],
  thresholds: {
    'http_req_duration': ['p(95)<500', 'p(99)<1000'], // 95% of requests must complete under 500ms
    'errors': ['rate<0.01'],                          // Error rate must remain under 1%
  },
};

const BASE_URL = __ENV.TARGET_URL || 'http://localhost:3000';

export default function () {
  // 1. Health Check Endpoint
  let resHealth = http.get(`${BASE_URL}/health`);
  check(resHealth, {
    'health check status is 200': (r) => r.status === 200,
    'health check returns valid JSON': (r) => r.json('status') === 'healthy',
  }) || errorRate.add(1);

  sleep(0.5);

  // 2. Fetch Catalog Products
  let startProductTime = new Date().getTime();
  let resProducts = http.get(`${BASE_URL}/api/products`);
  productLatency.add(new Date().getTime() - startProductTime);
  
  check(resProducts, {
    'products endpoint status is 200': (r) => r.status === 200,
    'products list is not empty': (r) => r.json('data.length') > 0,
  }) || errorRate.add(1);

  sleep(1);

  // 3. Simulate S3 Presigned URL Upload Request
  let payload = JSON.stringify({
    fileName: `test-backup-${Math.floor(Math.random() * 100000)}.tar.gz`,
    fileType: 'application/gzip',
  });

  let params = {
    headers: { 'Content-Type': 'application/json' },
  };

  let resPresign = http.post(`${BASE_URL}/api/s3/presigned-url`, payload, params);
  check(resPresign, {
    'presign endpoint status is 200': (r) => r.status === 200,
    'presign returns upload URL': (r) => r.json('uploadUrl') !== undefined,
  }) || errorRate.add(1);

  sleep(0.5);

  // 4. Stress Test Endpoint (Trigger Artificial CPU Load)
  let resStress = http.get(`${BASE_URL}/api/load-test?iterations=10000`);
  check(resStress, {
    'stress test completes successfully': (r) => r.status === 200,
  });
}
