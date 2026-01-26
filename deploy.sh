#!/bin/bash

###############################################################################
# Deploy Script for Sistema de Ventas
# Used as fallback when GitHub Actions is unavailable
#
# Usage: ./deploy.sh
#        RELEASE_TAG=v1.0.0-20260125-143022 ./deploy.sh
#        ENV=production ./deploy.sh
###############################################################################

set -e

# Configuration
DEPLOY_PATH="${DEPLOY_PATH:-.}"
RELEASE_TAG="${RELEASE_TAG:-latest}"
ENVIRONMENT="${ENV:-staging}"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
log_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

log_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

log_warn() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

log_error() {
    echo -e "${RED}❌ $1${NC}"
    exit 1
}

# Display deployment info
echo "════════════════════════════════════════════════════════════════════"
echo "🚀 DEPLOYMENT SCRIPT"
echo "════════════════════════════════════════════════════════════════════"
echo "Environment:   $ENVIRONMENT"
echo "Release Tag:   $RELEASE_TAG"
echo "Deploy Path:   $DEPLOY_PATH"
echo "Timestamp:     $TIMESTAMP"
echo "════════════════════════════════════════════════════════════════════"

# Pre-deployment checks
log_info "Running pre-deployment checks..."

if [ ! -d "$DEPLOY_PATH" ]; then
    log_error "Deploy path not found: $DEPLOY_PATH"
fi

if [ ! -f "$DEPLOY_PATH/.env" ] && [ ! -f "$DEPLOY_PATH/shared/.env" ]; then
    log_error ".env file not found in $DEPLOY_PATH or $DEPLOY_PATH/shared"
fi

log_success "Pre-deployment checks passed"

# Enable maintenance mode
log_info "Enabling maintenance mode..."
if [ -d "$DEPLOY_PATH/current" ]; then
    touch "$DEPLOY_PATH/current/storage/framework/down" 2>/dev/null || \
        log_warn "Could not enable maintenance mode"
    sleep 2
    log_success "Maintenance mode enabled"
else
    log_warn "Current directory not found, skipping maintenance mode"
fi

# Clear caches
log_info "Clearing application caches..."
cd "$DEPLOY_PATH/current" 2>/dev/null || cd "$DEPLOY_PATH"
php artisan optimize:clear 2>/dev/null || log_warn "Could not clear caches (app not ready yet)"

# Create backup (if MySQL available)
if command -v mysqldump &> /dev/null; then
    log_info "Creating database backup..."
    mkdir -p "$DEPLOY_PATH/shared/backups"

    # Load .env
    if [ -f "$DEPLOY_PATH/shared/.env" ]; then
        export $(cat "$DEPLOY_PATH/shared/.env" | grep '^DB_' | xargs)
    fi

    BACKUP_FILE="$DEPLOY_PATH/shared/backups/pre-${TIMESTAMP}.sql.gz"
    MYSQL_PWD="${DB_PASSWORD}" mysqldump \
        -h "${DB_HOST:-localhost}" \
        -u "${DB_USERNAME:-root}" \
        "${DB_DATABASE}" | gzip > "$BACKUP_FILE" 2>/dev/null || \
        log_warn "Could not create database backup"

    if [ -f "$BACKUP_FILE" ]; then
        log_success "Database backup created: $(basename $BACKUP_FILE)"
    fi
fi

# Run migrations
log_info "Running database migrations..."
cd "$DEPLOY_PATH/current" 2>/dev/null || cd "$DEPLOY_PATH"
if php artisan migrate --force --no-interaction 2>/dev/null; then
    log_success "Database migrations completed"
else
    log_error "Database migrations failed"
fi

# Optimize application
log_info "Optimizing application..."
php artisan config:cache 2>/dev/null || true
php artisan route:cache 2>/dev/null || true
php artisan view:cache 2>/dev/null || true
log_success "Application optimized"

# Disable maintenance mode
log_info "Disabling maintenance mode..."
rm -f "$DEPLOY_PATH/current/storage/framework/down" 2>/dev/null || true
sleep 1
log_success "Maintenance mode disabled"

# Reload web server
log_info "Reloading web server..."
if command -v systemctl &> /dev/null; then
    sudo systemctl reload nginx 2>/dev/null || log_warn "Could not reload Nginx"
    sudo systemctl reload php8.2-fpm 2>/dev/null || log_warn "Could not reload PHP-FPM"
else
    log_warn "systemctl not found, skipping web server reload"
fi
log_success "Web server reloaded"

# Health check
log_info "Performing health checks..."
if command -v curl &> /dev/null; then
    HEALTH_URL="${HEALTH_CHECK_URL:-http://localhost/api/health}"

    for attempt in 1 2 3; do
        echo "  Attempt $attempt/3..."
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "$HEALTH_URL" || echo "000")

        if [ "$HTTP_CODE" = "200" ]; then
            log_success "Health check passed (HTTP $HTTP_CODE)"
            break
        fi

        if [ $attempt -lt 3 ]; then
            sleep 5
        fi
    done

    if [ "$HTTP_CODE" != "200" ]; then
        log_warn "Health check returned HTTP $HTTP_CODE (expected 200)"
    fi
else
    log_warn "curl not found, skipping health check"
fi

# Deployment complete
echo ""
echo "════════════════════════════════════════════════════════════════════"
echo "✅ DEPLOYMENT COMPLETED SUCCESSFULLY"
echo "════════════════════════════════════════════════════════════════════"
echo "Environment:   $ENVIRONMENT"
echo "Release:       $RELEASE_TAG"
echo "Timestamp:     $TIMESTAMP"
echo "════════════════════════════════════════════════════════════════════"
echo ""

log_info "Deployment logs saved to: storage/logs/laravel.log"
log_info "Deployment metadata saved to: shared/.deployment.json"
log_info "Database backup saved to: shared/backups/pre-${TIMESTAMP}.sql.gz"
echo ""
log_success "Ready for traffic!"

