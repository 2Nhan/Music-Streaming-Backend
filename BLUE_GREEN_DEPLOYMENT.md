# Blue/Green Deployment Guide

## Overview

This project now uses **Blue/Green deployment** to enable zero-downtime updates. Two instances (blue and green) run simultaneously, and traffic switches between them during deployment.

## Architecture

```
┌─────────────────────────┐
│      GitHub Push        │
│    (main branch)        │
└────────────┬────────────┘
             │
             ▼
┌─────────────────────────┐
│   Build Docker Image    │
│  Tag: SHA (immutable)   │
└────────────┬────────────┘
             │
             ▼
┌─────────────────────────┐
│   Push to Docker Hub    │
└────────────┬────────────┘
             │
             ▼
┌──────────────────────────────────────────────┐
│         SSH to EC2 (Blue/Green Deploy)       │
├──────────────────────────────────────────────┤
│ 1. Determine active (blue/green)             │
│ 2. Choose target (opposite)                  │
│ 3. Pull new image                            │
│ 4. Start target container                    │
│ 5. Health check target                       │
│ 6. If OK: switch Nginx upstream              │
│ 7. If FAIL: rollback automatically           │
└──────────────────────────────────────────────┘
```

## One-Time Setup on EC2

### 1. SSH into EC2

```bash
ssh -i your-key.pem ubuntu@<your-elastic-ip>
```

### 2. Clone repository (if not already done)

```bash
cd /home/ubuntu
git clone <your-repo-url> micsu
cd micsu
```

### 3. Run initialization script

```bash
bash scripts/ec2-init-blue-green.sh
```

This will:

- Create necessary directories (`nginx/ssl`, `nginx/conf.d`)
- Initialize active color tracker (`.active_color` file)
- Verify Docker/Docker-Compose installation

### 4. Ensure .env file exists with correct variables

```bash
cat .env
```

Must contain:

```
DB_NAME=music_player
DB_HOST=localhost
DB_PORT=3306
DB_USERNAME=root
DB_PASSWORD=<your-password>
R2_ACCOUNT_ID=<your-r2-id>
R2_ACCESS_KEY=<your-r2-key>
R2_SECRET_KEY=<your-r2-secret>
R2_BUCKET=music-bucket
JWT_SECRET=<your-secret>
JWT_ACCESS_EXPIRATION=<hours>
JWT_REFRESH_EXPIRATION=<days>
```

### 5. Verify Nginx SSL certificates

```bash
ls -la nginx/ssl/
```

Must have:

- `cert.pem` (SSL certificate)
- `key.pem` (SSL private key)

If not present, download from Cloudflare:

```bash
mkdir -p nginx/ssl
# Copy cert.pem and key.pem from Cloudflare into this directory
```

## GitHub Secrets Required

Ensure these secrets are configured in your GitHub repo:

1. **AWS_ELASTIC_IP** - Elastic IP of your EC2 instance
2. **AWS_SSH_KEY** - Private SSH key (.pem content) to access EC2
3. **DOCKERHUB_USERNAME** - Docker Hub username
4. **DOCKERHUB_TOKEN** - Docker Hub authentication token

## Deployment Flow

### Automatic Deployment (Push to main)

1. **Push to `main` branch**

   ```bash
   git push origin main
   ```

2. **GitHub Actions workflow triggers**
   - Build JAR with Maven
   - Build and push Docker image with SHA tag
   - SSH to EC2 and execute blue/green deployment

3. **On EC2:**
   - Determines active color (blue or green)
   - Starts deployment on inactive color
   - Runs health check (`GET /micsu/actuator/health`)
   - If healthy: switches Nginx upstream
   - If unhealthy: automatic rollback

### Manual Switch (if needed)

If you need to manually check or switch colors:

```bash
# SSH to EC2
ssh -i your-key.pem ubuntu@<your-elastic-ip>
cd /home/ubuntu/micsu

# Check current active color
cat .active_color

# Check running containers
docker ps | grep micsu-app

# Check Nginx upstream configuration
docker exec micsu-nginx cat /etc/nginx/conf.d/default.conf | grep -A 2 "upstream"

# Manually switch upstream (advanced)
CURRENT=$(cat .active_color)
if [ "$CURRENT" = "blue" ]; then
  TARGET="green"
else
  TARGET="blue"
fi
docker exec micsu-nginx sed -i "s/server micsu-app-blue:8081;/server micsu-app-$TARGET:8081;/" /etc/nginx/conf.d/default.conf
docker exec micsu-nginx nginx -s reload
echo $TARGET > .active_color
```

## Health Checks

During deployment, the health endpoint is checked:

```
GET http://localhost:8081/micsu/actuator/health
```

Response must contain:

```json
{
  "status": "UP"
}
```

## Monitoring Active Deployment

Watch deployment logs on GitHub:

1. Go to your GitHub repo
2. Click **Actions** tab
3. Click the latest workflow run
4. Check **deploy-to-ec2** job logs

Key log markers:

- ✓ indicates successful steps
- ✗ indicates failures and rollback

## Troubleshooting

### Issue: "Connection refused" when trying to SSH

**Solution:**

- Check EC2 security group allows port 22 (SSH)
- Verify AWS_SSH_KEY secret contains correct private key
- Verify AWS_ELASTIC_IP secret has correct IP

### Issue: Deployment fails with "Health check failed"

**Solution:**

1. SSH to EC2 and check container logs:

   ```bash
   docker logs micsu-app-blue
   docker logs micsu-app-green
   ```

2. Check database connectivity:

   ```bash
   docker exec micsu-mysql mysql -u root -p$DB_PASSWORD -e "SHOW DATABASES;"
   ```

3. Check Redis:
   ```bash
   docker exec micsu-redis redis-cli ping
   ```

### Issue: Nginx reload fails

**Solution:**

1. Check Nginx config syntax:

   ```bash
   docker exec micsu-nginx nginx -t
   ```

2. View current config:
   ```bash
   docker exec micsu-nginx cat /etc/nginx/conf.d/default.conf
   ```

### Issue: Rollback happened but app is still down

**Solution:**

1. Check which color is active:

   ```bash
   cat /home/ubuntu/micsu/.active_color
   ```

2. Verify both containers are running:

   ```bash
   docker ps | grep micsu-app
   ```

3. Manually restart previous color:
   ```bash
   cd /home/ubuntu/micsu
   docker-compose restart micsu-app-blue  # or micsu-app-green
   ```

## Database Migrations

⚠️ **Important:** Ensure database migrations are **backward-compatible**.

- New schema must be readable by old code
- New code must handle old data gracefully
- Avoid dropping columns in the same release

Example flow:

1. Release 1: Add new column (compatible with old code)
2. Release 2: Migrate data to new column
3. Release 3: Remove old column (old code no longer needed)

## Rollback Procedure

### Automatic Rollback

- Triggered if health check fails or smoke test fails
- No action needed, deployment reverts to previous active color

### Manual Rollback

1. Identify the previous active color:

   ```bash
   # If currently green, blue was previous
   cat /home/ubuntu/micsu/.active_color
   ```

2. Switch back:
   ```bash
   cd /home/ubuntu/micsu
   CURRENT=$(cat .active_color)
   TARGET=$([ "$CURRENT" = "blue" ] && echo "green" || echo "blue")
   docker exec micsu-nginx sed -i "s/server micsu-app-$CURRENT:8081;/server micsu-app-$TARGET:8081;/" /etc/nginx/conf.d/default.conf
   docker exec micsu-nginx nginx -s reload
   echo $TARGET > .active_color
   ```

## Monitoring & Alerts

After each deployment, verify:

```bash
# Check app is serving traffic on correct color
curl -sk https://<your-elastic-ip>/micsu/actuator/health

# Check Prometheus metrics
curl -sk https://<your-elastic-ip>/micsu/actuator/prometheus

# Verify which color is active
ssh -i your-key.pem ubuntu@<your-elastic-ip> cat /home/ubuntu/micsu/.active_color
```

## Performance Notes

- **Deployment time:** ~2-3 minutes (including health checks)
- **Downtime:** 0 seconds (traffic switches seamlessly)
- **Rollback time:** < 1 minute
- **Data loss risk:** Zero (shared DB, no downtime)

## References

- [Blue/Green Deployment Pattern](https://martinfowler.com/bliki/BlueGreenDeployment.html)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Nginx Upstream Directive](https://nginx.org/en/docs/http/ngx_http_upstream_module.html)
- [Spring Boot Actuator](https://spring.io/guides/gs/actuator-service/)
