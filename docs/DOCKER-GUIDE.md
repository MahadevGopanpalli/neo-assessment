# Deploy with Docker images (same EC2, same Jenkins)

The old pm2 setup is untouched and kept for reference: `Jenkinsfile.pm2` and `docs/CI-CD-GUIDE.md`.

## How it works

```
You click "Build with Parameters" on the main branch in Jenkins
  DEPLOY_BACKEND ticked?  docker build neo-backend:<sha>  -> docker compose up -d backend  -> curl /health
  DEPLOY_FRONTEND ticked? docker build neo-frontend:<sha> -> docker compose up -d frontend -> curl :8081
(pushes, merges, PR builds and other branches never deploy)
```
```
browser -> host nginx :443 (HTTPS, certbot)
             /      -> frontend container  127.0.0.1:8081  (nginx + Angular files)
             /api/  -> backend container   127.0.0.1:5000  (Node, host network)
backend container -> MongoDB on the host (systemd mongod, localhost:27017)
```

| File | Purpose |
|---|---|
| `backend/Dockerfile` | Multi-stage: lint + babel build, then a small runtime image with production dependencies only |
| `frontend/Dockerfile` | Multi-stage: `ng build --prod` (writes the environment files from build args), then nginx serving the files |
| `docker-compose.yml` | Defines both containers, ports, restart policy, health check |
| `Jenkinsfile` | The Docker pipeline |
| `deploy/docker/install-docker.sh` | One-time Docker install on the server |
| `deploy/docker/nginx-neo-docker.conf` | Host nginx: `/` now proxies to the frontend container |

Design choices (and what to improve later):
- Images are built on the same server and tagged with the git SHA. No registry yet. Next step: push to Amazon ECR.
- The backend uses `network_mode: host`, so `MONGO_URI=mongodb://localhost:27017` and port 5000 keep working with no change. Next step: run MongoDB as a container on a Docker network and drop host networking.
- Secrets stay in `/var/www/neo/backend/.env` on the server. `.dockerignore` keeps `.env` out of the image.
- `restart: unless-stopped` brings containers back after a reboot. If the backend starts before MongoDB is ready it exits and Docker restarts it until MongoDB answers.

## One-time server setup

1. **Copy the files and install Docker.** From your Mac, after pushing to GitHub, on the server:
   ```bash
   git clone https://github.com/MahadevGopanpalli/neo-assessment.git ~/neo-assessment   # or git pull
   sudo bash ~/neo-assessment/deploy/docker/install-docker.sh
   ```
   This installs Docker, adds `ubuntu` to the `docker` group, and restarts Jenkins so builds can run `docker`. Log out and back in to use `docker` without sudo.

2. **Switch the host nginx to proxy to the frontend container.** Edit `/etc/nginx/sites-available/neo` and replace only the `location / { ... }` block with the one in `deploy/docker/nginx-neo-docker.conf`. Keep certbot's HTTPS lines. Then:
   ```bash
   sudo nginx -t && sudo systemctl reload nginx
   ```

3. **Stop the pm2 backend** (it holds port 5000) and the pm2 boot service:
   ```bash
   pm2 delete neo-backend && pm2 save
   sudo systemctl disable --now neo-startup
   ```
   Keep `mongod` enabled. The containers still need it.

4. **Check that the Jenkins credentials `neo-api-url` and `neo-facebook-id` exist.** They are reused. `neo-api-url` should be `https://<your-domain>/api`.

5. **Merge these changes to `main`, then deploy by hand:** Jenkins > the job > `main` > **Build with Parameters** > tick what to deploy > Build. The first build after the merge only registers the parameters and deploys nothing, so run it once more. A run started by a push or webhook never deploys.

## Verify
```bash
docker ps                                   # neo-backend-1 (healthy), neo-frontend-1
curl -s http://127.0.0.1:5000/health        # {"status":"ok",...,"database":"connected"}
curl -sI https://<your-domain>/             # 200
docker compose -p neo logs --tail 30 backend
```

## Everyday commands
```bash
docker ps                                   # what is running
docker compose -p neo logs -f backend       # follow logs
docker images | grep neo-                   # tags = git SHAs you can roll back to
```

## Roll back
Every deploy keeps its image, tagged with the commit SHA. To go back to the previous version:
```bash
docker images neo-backend                   # pick an older tag, e.g. 3fa91c2
cd ~/neo-assessment      # any folder containing docker-compose.yml
BACKEND_TAG=3fa91c2 docker compose -p neo up -d --no-deps backend
```
Images older than 7 days are pruned after a successful build.

## Back to pm2
Set the Jenkins job's Script Path to `Jenkinsfile.pm2`, restore the original nginx `location /` block, then `docker compose -p neo down` and start the app with pm2 (`pm2 start /var/www/neo/ecosystem.config.js`, `sudo systemctl enable --now neo-startup`).

## Common problems
| Symptom | Cause and fix |
|---|---|
| `permission denied ... /var/run/docker.sock` in the build | Jenkins was not restarted after the group change. `sudo systemctl restart jenkins` |
| Backend container restarts in a loop | `docker compose -p neo logs backend`. Usually the `.env` is missing, or MongoDB is down (`systemctl status mongod`) |
| `address already in use` on port 5000 | The old pm2 process is still running. `pm2 delete neo-backend` |
| Site shows nginx default or 502 | Host nginx not edited, or the frontend container is down. Check `docker ps` and `curl 127.0.0.1:8081` |
| Frontend calls `http://localhost...` | The `neo-api-url` credential is wrong or was changed after the image was built. Fix it and rebuild the frontend (change a file under `frontend/` and push) |
| Disk filling up | `docker system df`, then `docker image prune -a` |
