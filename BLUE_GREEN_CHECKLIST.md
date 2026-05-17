# Blue/Green Deployment Pre-Launch Checklist

Complete this checklist before pushing to `main` for the first time.

## GitHub Secrets ✅

- [ ] `AWS_ELASTIC_IP` is set (check: Settings > Secrets)
- [ ] `AWS_SSH_KEY` is set (contains your EC2 .pem key content)
- [ ] `DOCKERHUB_USERNAME` is set
- [ ] `DOCKERHUB_TOKEN` is set

## Local Repository Files ✅

- [ ] `docker-compose.yml` has `micsu-app-blue` and `micsu-app-green` services
- [ ] `nginx/conf.d/default.conf` has `upstream active_app` definition
- [ ] `.github/workflows/deploy.yml` contains blue/green deploy script
- [ ] `scripts/ec2-init-blue-green.sh` exists
- [ ] `BLUE_GREEN_DEPLOYMENT.md` exists

## EC2 Preparation ✅

### SSH Access

```bash
ssh -i your-key.pem ubuntu@<AWS_ELASTIC_IP>
```

- [ ] Can connect to EC2 without issues

### Docker Installation

```bash
docker --version
docker-compose --version  # or: docker compose version
```

- [ ] Docker 20.10+ is installed
- [ ] Docker Compose v1.29+ or v2+ is installed

### Directory Structure

```bash
ls -la ~/micsu/
```

- [ ] `/home/ubuntu/micsu/` directory exists
- [ ] `docker-compose.yml` is present
- [ ] `.env` file exists with all required variables

### Environment Variables (.env)

```bash
cat ~/micsu/.env
```

- [ ] `DB_NAME` is set
- [ ] `DB_HOST` is set (currently: localhost)
- [ ] `DB_USERNAME` is set
- [ ] `DB_PASSWORD` is set
- [ ] `R2_ACCOUNT_ID` is set
- [ ] `R2_ACCESS_KEY` is set
- [ ] `R2_SECRET_KEY` is set
- [ ] `R2_BUCKET` is set
- [ ] `JWT_SECRET` is set
- [ ] `JWT_ACCESS_EXPIRATION` is set
- [ ] `JWT_REFRESH_EXPIRATION` is set

### SSL Certificates

```bash
ls -la ~/micsu/nginx/ssl/
```

- [ ] `cert.pem` exists
- [ ] `key.pem` exists
- [ ] Both files are readable by docker

### Current Services Running

```bash
docker ps
```

- [ ] `micsu-mysql` is running
- [ ] `micsu-redis` is running
- [ ] `micsu-nginx` is running
- [ ] At least one `micsu-app` service is running

### Docker Compose Configuration

```bash
cd ~/micsu && docker-compose config | head -20
```

- [ ] Config loads without errors
- [ ] Environment variables are substituted correctly

### Nginx Configuration

```bash
docker exec micsu-nginx nginx -t
```

- [ ] Output shows "successful" or "ok"
- [ ] No configuration syntax errors

## Test Deployment (Optional but Recommended)

Before pushing to `main`, test the workflow manually:

### 1. Create a test branch

```bash
git checkout -b test/blue-green-deploy
```

### 2. Make a small change (e.g., increment version)

```bash
# Edit something minor to trigger build
git add .
git commit -m "test: blue-green deployment workflow"
```

### 3. Push to test branch

```bash
git push origin test/blue-green-deploy
```

### 4. Go to GitHub Actions and monitor

- [ ] Workflow `Deploy to AWS EC2 (Blue/Green)` triggers
- [ ] Build job succeeds
- [ ] Deploy job succeeds
- [ ] Check EC2 to verify new version is running:
  ```bash
  docker ps
  curl https://<aws-elastic-ip>/micsu/actuator/health
  cat ~/micsu/.active_color
  ```

### 5. If successful, merge to main

```bash
git checkout main
git merge test/blue-green-deploy
git push origin main
```

### 6. If failed, check logs

- [ ] GitHub Actions shows clear error message
- [ ] SSH into EC2 and check docker logs:
  ```bash
  docker logs micsu-app-blue
  docker logs micsu-app-green
  docker exec micsu-nginx cat /etc/nginx/conf.d/default.conf
  ```

## Post-Deployment Verification ✅

After first successful deployment:

```bash
# Check active color
ssh -i your-key.pem ubuntu@<AWS_ELASTIC_IP> cat /home/ubuntu/micsu/.active_color

# Verify app is responding
curl -sk https://<AWS_ELASTIC_IP>/micsu/actuator/health

# Check both containers are running
ssh -i your-key.pem ubuntu@<AWS_ELASTIC_IP> docker ps | grep micsu-app

# Verify Nginx is routing to active color
ssh -i your-key.pem ubuntu@<AWS_ELASTIC_IP> docker exec micsu-nginx cat /etc/nginx/conf.d/default.conf | grep -A 1 "upstream"
```

- [ ] Active color is either "blue" or "green"
- [ ] App health endpoint returns `{"status":"UP"}`
- [ ] Both app-blue and app-green containers exist
- [ ] Nginx upstream points to active color

## Troubleshooting Notes

If anything fails:

1. **Check workflow logs** in GitHub Actions
2. **SSH to EC2** and check:
   ```bash
   docker logs micsu-app-blue
   docker logs micsu-app-green
   docker logs micsu-nginx
   docker exec micsu-nginx nginx -t
   ```
3. **Review** [BLUE_GREEN_DEPLOYMENT.md](./BLUE_GREEN_DEPLOYMENT.md) troubleshooting section

## Next Steps

- [ ] Complete all checkboxes above
- [ ] Run test deployment if desired
- [ ] Push changes to `main` branch
- [ ] Monitor first production deployment via GitHub Actions
- [ ] Verify app is healthy and traffic is served

---

**Ready to deploy?** Run:

```bash
git push origin main
```

Watch deployment at: `https://github.com/<your-org>/<your-repo>/actions`
