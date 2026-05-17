#!/bin/bash
# EC2 Init Script for Blue/Green Deploy
# Run this ONCE on EC2 to prepare the environment
# Usage: bash ec2-init-blue-green.sh

set -e

DEPLOY_DIR="/home/ubuntu/micsu"
ACTIVE_COLOR_FILE="$DEPLOY_DIR/.active_color"

echo "=== Initializing Blue/Green Deploy Structure on EC2 ==="

# Create required directories
echo "Creating directories..."
mkdir -p "$DEPLOY_DIR/nginx/ssl"
mkdir -p "$DEPLOY_DIR/nginx/conf.d"

# Initialize active color tracking
if [ ! -f "$ACTIVE_COLOR_FILE" ]; then
  echo "blue" > "$ACTIVE_COLOR_FILE"
  echo "✓ Initialized active color tracker: blue"
else
  echo "✓ Active color tracker already exists: $(cat $ACTIVE_COLOR_FILE)"
fi

# Check if docker and docker-compose are installed
echo "Checking Docker installation..."
docker --version && echo "✓ Docker is installed"
docker-compose --version 2>/dev/null || docker compose version || echo "⚠ Note: Docker Compose v2+ recommended"

# Check if nginx is running in container
if docker ps | grep -q micsu-nginx; then
  echo "✓ Nginx container is running"
else
  echo "⚠ Nginx container is not running. Make sure to run: cd $DEPLOY_DIR && docker-compose up -d"
fi

echo ""
echo "=== Setup Complete ==="
echo "✓ Deploy directory: $DEPLOY_DIR"
echo "✓ Active color tracking: $ACTIVE_COLOR_FILE"
echo ""
echo "Next steps:"
echo "1. Ensure all 4 services are running: docker ps"
echo "2. Verify .env file has all required variables: cat $DEPLOY_DIR/.env"
echo "3. Verify nginx config: docker exec micsu-nginx nginx -t"
echo "4. Push code to main branch to trigger blue/green deploy"
echo ""
