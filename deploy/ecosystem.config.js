// PM2 process definition. Jenkins copies this to /var/www/neo/ on each backend deploy.
// Secrets live in /var/www/neo/backend/.env (created by hand on the server, never in git).
module.exports = {
  apps: [
    {
      name: 'neo-backend',
      cwd: '/var/www/neo/backend',
      script: 'dist/index.js',
      instances: 1,
      exec_mode: 'fork',
      autorestart: true,
      max_memory_restart: '400M',
      env: {
        NODE_ENV: 'production',
      },
    },
  ],
};
