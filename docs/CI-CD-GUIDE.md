# CI/CD on a single EC2 instance (Jenkins + PM2 + nginx)

```
git push/merge to main
  -> GitHub webhook -> Jenkins (EC2:8080)
       -> backend changed?  npm ci, lint+babel build, rsync to /var/www/neo/backend, pm2 reload, health check
       -> frontend changed? generate environment.ts, ng build --prod, rsync to /var/www/neo/frontend
  -> nginx (EC2:80): serves Angular files, proxies /api/ to the Node app on 127.0.0.1:5000
```

## 1. Launch the EC2 instance
- Ubuntu 24.04, **t3.medium** (4 GB RAM). A t2/t3.micro will run out of memory building Angular.
- Storage: 20 GB gp3.
- Security group inbound: 22 (your IP only), 80 (anywhere), 8080 (your IP for the browser, plus GitHub webhook IPs, see step 5).
- Do not open 5000. nginx is the only public entry for the app.
- Attach an Elastic IP so the address survives reboots.

## 2. Bootstrap the server
```bash
scp -i your-key.pem -r deploy ubuntu@<EC2-IP>:~
ssh -i your-key.pem ubuntu@<EC2-IP>
sudo bash deploy/bootstrap-ec2.sh
```
This installs swap, nginx, Java 21, Node 14.21.3, pm2, and Jenkins. It prints the Jenkins admin password at the end.

## 3. Create the backend secrets (once, on the server)
```bash
sudo -u jenkins nano /var/www/neo/backend/.env
```
Use `backend/.envformat` as the template, with these production values:
```
PORT=5000
CORS_ORIGIN=http://<EC2-IP>
CLIENT_URL=http://<EC2-IP>/dashboard
GOOGLE_CALLBACK_URL=http://<EC2-IP>/api/auth/google/callback
GITHUB_CALLBACK_URL=http://<EC2-IP>/api/auth/github/callback
FACEBOOK_CALLBACK_URL=http://<EC2-IP>/api/auth/facebook/callback
```
plus `MONGO_URI`, `JWT_SECRET`, the OAuth client IDs/secrets, AWS and email values. Update the callback URLs in the Google/GitHub/Facebook developer consoles to match. The `.env` is never overwritten by deploys.

## 4. Configure Jenkins
1. Open `http://<EC2-IP>:8080`, enter the admin password, install suggested plugins, create an admin user.
2. Install plugins: **GitHub Branch Source** (usually included) and **Pipeline**.
3. Manage Jenkins > Credentials > Global > add two **Secret text** credentials:
   - `neo-api-url`: `http://<EC2-IP>/api`
   - `neo-facebook-id`: your Facebook app ID (any placeholder if unused)
4. New Item > **Multibranch Pipeline** named `neo`:
   - Branch Sources > GitHub > repository `https://github.com/MahadevGopanpalli/neo-assessment` (public, so no credentials needed. For a private repo add a GitHub token credential).
   - Build Configuration: by Jenkinsfile, path `Jenkinsfile`.
   - Save. It scans the repo and builds `main`. The first build deploys both parts.

## 5. GitHub webhook
Repo > Settings > Webhooks > Add:
- Payload URL: `http://<EC2-IP>:8080/github-webhook/`
- Content type: `application/json`
- Event: push

Each merge to `main` now fires the pipeline. If you restrict port 8080 to your IP, GitHub cannot reach it, so allow GitHub's hook IP ranges (`curl https://api.github.com/meta`, key `hooks`) or temporarily open 8080 while learning.

## 6. Verify
```bash
sudo -u jenkins pm2 status          # neo-backend: online
curl -I http://<EC2-IP>/            # 200 from nginx
```
Make a small change in `backend/` or `frontend/`, merge to `main`, and watch the Jenkins build.

## Notes and known limits
- `changeset` only compares against the previous build. If a deploy fails, an unrelated later push will not retry it. Fix and re-run the build manually (Build Now).
- Jenkins runs as the `jenkins` user and owns `/var/www/neo`. pm2 also runs as `jenkins`, so use `sudo -u jenkins pm2 ...`.
- Plain HTTP only. HTTPS needs a domain, then `certbot --nginx`. OAuth providers may require HTTPS callbacks, so a domain is the likely next step.
- Next optimizations to explore: Docker images, rollback via release directories, a staging branch, Slack notifications, Jenkins behind nginx.
