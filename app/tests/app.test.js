const request = require('supertest');
const app = require('../src/app');

describe('API Health and Core Endpoints', () => {
  it('GET /health should return 200 and healthy status', async () => {
    const res = await request(app).get('/health');
    expect(res.statusCode).toEqual(200);
    expect(res.body).toHaveProperty('status', 'healthy');
    expect(res.body).toHaveProperty('uptime');
  });

  it('GET /api/products should return a list of products', async () => {
    const res = await request(app).get('/api/products');
    expect(res.statusCode).toEqual(200);
    expect(res.body).toHaveProperty('success', true);
    expect(Array.isArray(res.body.data)).toBe(true);
  });

  it('POST /api/products should create a new product when valid data is supplied', async () => {
    const newProd = { name: 'Automated CI/CD Test Item', price: 29.99 };
    const res = await request(app).post('/api/products').send(newProd);
    expect(res.statusCode).toEqual(201);
    expect(res.body.data).toHaveProperty('name', 'Automated CI/CD Test Item');
    expect(res.body.data).toHaveProperty('id');
  });

  it('POST /api/products should return 400 when required fields are missing', async () => {
    const res = await request(app).post('/api/products').send({ name: 'Incomplete Item' });
    expect(res.statusCode).toEqual(400);
    expect(res.body).toHaveProperty('success', false);
  });

  it('GET /metrics should expose Prometheus formatted metrics', async () => {
    const res = await request(app).get('/metrics');
    expect(res.statusCode).toEqual(200);
    expect(res.text).toContain('http_requests_total');
    expect(res.text).toContain('http_request_duration_seconds');
  });
});
