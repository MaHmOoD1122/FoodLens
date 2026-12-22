const env = require('./config/env');
const { initDatabase } = require('./db/database');
const { seedDatabase } = require('./db/seed');
const { createApp } = require('./app');

function startServer() {
  const db = initDatabase();
  seedDatabase(db);

  const app = createApp();
  const server = app.listen(env.port, () => {
    console.log(`FoodLens backend running on http://localhost:${env.port}`);
    console.log(`Swagger UI available at  http://localhost:${env.port}/api-docs`);
    console.log(`AI service target:       ${env.aiServiceUrl}/predict (timeout ${env.aiTimeoutMs}ms)`);
  });

  return server;
}

if (require.main === module) {
  startServer();
}

module.exports = { startServer };
