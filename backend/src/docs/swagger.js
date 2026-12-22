const path = require('node:path');
const swaggerJsdoc = require('swagger-jsdoc');
const env = require('../config/env');

const options = {
  definition: {
    openapi: '3.0.3',
    info: {
      title: 'FoodLens Backend & AI Integration API',
      version: '1.0.0',
      description:
        'REST API for FoodLens (Client/Patient, Doctor/Clinician, Admin) connected to the FastAPI AI model service (`Food_Lens_Model`).\n\n' +
        '**AI Model Integration:**\n' +
        '- Calls `POST {AI_SERVICE_URL}/predict` with `multipart/form-data` field `file` (30s timeout).\n' +
        '- Returns top 3 dish predictions so the user can confirm the dish, enriched with nutrition estimates and `may contain` allergen notices.\n' +
        '- Returns HTTP `503` when the AI service is unreachable (no silent mock fallback).\n\n' +
        '**Seeded Demo Accounts for Swagger Testing:**\n' +
        '- **Patient:** `alex@example.com` / `NutriLover2024!`\n' +
        '- **Approved Doctor:** `doctor@foodlens.com` / `Doctor123!` (Clinic code: `DOC-8849`)\n' +
        '- **Admin:** `admin@foodlens.com` / `Admin123!`\n',
    },
    servers: [
      {
        url: `http://localhost:${env.port}`,
        description: 'Local Development Server',
      },
    ],
    components: {
      securitySchemes: {
        bearerAuth: {
          type: 'http',
          scheme: 'bearer',
          bearerFormat: 'JWT',
        },
      },
    },
  },
  apis: [path.join(__dirname, '../routes/*.js').replace(/\\/g, '/')],
};

const swaggerSpec = swaggerJsdoc(options);

module.exports = swaggerSpec;
