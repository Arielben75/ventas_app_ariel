#!/bin/bash

###############################################################################
# Deployment Script for Staging Environment
# This script handles the deployment of the Laravel application to staging
###############################################################################

set -e  # Exit on error

# Colors for output  
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration (can be overridden by environment variables)
DEPLOY_PATH="${DEPLOY_PATH:-/var/www/sistema-ventas}"
RELEASE_VERSION="${RELEASE_VERSION:-$(date +%Y%m%d-%H%M%S)}"
KEEP_RELEASES="${KEEP_RELEASES:-5}"

# Derived paths
RELEASES_DIR="${DEPLOY_PATH}/releases"
SHARED_DIR="${DEPLOY_PATH}/shared"
CURRENT_LINK="${DEPLOY_PATH}/current"
RELEASE_DIR="${RELEASES_DIR}/${RELEASE_VERSION}"

###############################################################################
# Helper Functions
###############################################################################

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

check_requirements() {
    log "Checking requirements..."
    
    # Check if required commands exist
    local commands=("php" "composer" "npm" "git")
    for cmd in "${commands[@]}"; do
        if ! command -v $cmd &> /dev/null; then
            error "Required command not found: $cmd"
            exit 1
        fi
    done
    
    # Check if deploy path exists
    if [ ! -d "$DEPLOY_PATH" ]; then
        error "Deploy path does not exist: $DEPLOY_PATH"
        exit 1
    fi
    
    # Check if shared .env exists
    if [ ! -f "${SHARED_DIR}/.env" ]; then
        error "Shared .env file not found: ${SHARED_DIR}/.env"
        exit 1
    fi
    
    info "✓ All requirements met"
}

create_release_directory() {
    log "Creating release directory: ${RELEASE_DIR}"
    mkdir -p "${RELEASE_DIR}"
}

clone_repository() {
    log "Cloning repository to release directory..."
    cd "${RELEASE_DIR}"
    
    # Clone the staging branch
    git clone --branch staging --single-branch --depth 1 \
        "https://github.com/${GITHUB_REPOSITORY:-your-org/your-repo}.git" .
    
    info "✓ Repository cloned"
}

install_dependencies() {
    log "Installing Composer dependencies..."
    cd "${RELEASE_DIR}"
    composer install --no-dev --optimize-autoloader --no-interaction --quiet
    info "✓ Composer dependencies installed"
    
    log "Installing NPM dependencies..."
    npm ci --quiet
    info "✓ NPM dependencies installed"
}

build_assets() {
    log "Building frontend assets..."
    cd "${RELEASE_DIR}"
    npm run build
    
    # Remove node_modules to save space
    rm -rf node_modules
    info "✓ Frontend assets built"
}

link_shared_resources() {
    log "Linking shared resources..."
    cd "${RELEASE_DIR}"
    
    # Link .env
    rm -f .env
    ln -sf "${SHARED_DIR}/.env" .env
    info "✓ Linked .env"
    
    # Link storage
    if [ -d "storage" ]; then
        rm -rf storage
    fi
    ln -sf "${SHARED_DIR}/storage" storage
    info "✓ Linked storage"
    
    # Ensure storage structure
    mkdir -p "${SHARED_DIR}/storage/app/public"
    mkdir -p "${SHARED_DIR}/storage/framework/cache"
    mkdir -p "${SHARED_DIR}/storage/framework/sessions"
    mkdir -p "${SHARED_DIR}/storage/framework/views"
    mkdir -p "${SHARED_DIR}/storage/logs"
}

update_env_version() {
    log "Updating APP_VERSION in .env..."
    
    if grep -q "^APP_VERSION=" "${SHARED_DIR}/.env"; then
        sed -i "s/^APP_VERSION=.*/APP_VERSION=${RELEASE_VERSION}/" "${SHARED_DIR}/.env"
    else
        echo "APP_VERSION=${RELEASE_VERSION}" >> "${SHARED_DIR}/.env"
    fi
    
    info "✓ APP_VERSION set to ${RELEASE_VERSION}"
}

run_migrations() {
    log "Running database migrations..."
    cd "${RELEASE_DIR}"
    
    # Backup database before migrations (optional)
    # mysqldump -u user -p database > "${SHARED_DIR}/backups/db_$(date +%Y%m%d_%H%M%S).sql"
    
    php artisan migrate --force --no-interaction
    info "✓ Migrations completed"
}

optimize_application() {
    log "Optimizing application..."
    cd "${RELEASE_DIR}"
    
    # Clear all caches first
    php artisan optimize:clear
    
    # Cache configuration
    php artisan config:cache
    
    # Cache routes
    php artisan route:cache
    
    # Cache views
    php artisan view:cache
    
    info "✓ Application optimized"
}

switch_symlink() {
    log "Switching current symlink to new release..."
    
    # Atomic symlink switch
    ln -sfn "${RELEASE_DIR}" "${CURRENT_LINK}"
    
    info "✓ Symlink switched to ${RELEASE_VERSION}"
}

save_deployment_metadata() {
    log "Saving deployment metadata..."
    
    cat > "${SHARED_DIR}/.deployment.json" << EOF
{
  "version": "${RELEASE_VERSION}",
  "deployed_at": "$(date -Iseconds)",
  "deployed_by": "${USER}",
  "commit": "$(cd ${RELEASE_DIR} && git rev-parse HEAD)",
  "branch": "staging",
  "environment": "staging"
}
EOF
    
    info "✓ Deployment metadata saved"
}

cleanup_old_releases() {
    log "Cleaning up old releases (keeping last ${KEEP_RELEASES})..."
    cd "${RELEASES_DIR}"
    
    # Remove old releases, keeping the most recent ones
    ls -dt */ | tail -n +$((KEEP_RELEASES + 1)) | xargs -r rm -rf
    
    info "✓ Old releases cleaned up"
}

reload_services() {
    log "Reloading web services..."
    
    # Reload PHP-FPM
    if sudo systemctl reload php8.2-fpm 2>/dev/null; then
        info "✓ PHP-FPM reloaded"
    elif sudo systemctl reload php-fpm 2>/dev/null; then
        info "✓ PHP-FPM reloaded"
    else
        warning "Could not reload PHP-FPM"
    fi
    
    # Reload Nginx
    if sudo systemctl reload nginx 2>/dev/null; then
        info "✓ Nginx reloaded"
    else
        warning "Could not reload Nginx"
    fi
    
    # Wait for services to be ready
    sleep 2
}

###############################################################################
# Main Deployment Flow
###############################################################################

main() {
    echo ""
    log "========================================"
    log "🚀 STARTING DEPLOYMENT TO STAGING"
    log "========================================"
    log "Release: ${RELEASE_VERSION}"
    log "Deploy Path: ${DEPLOY_PATH}"
    echo ""
    
    check_requirements
    create_release_directory
    clone_repository
    install_dependencies
    build_assets
    link_shared_resources
    update_env_version
    run_migrations
    optimize_application
    switch_symlink
    save_deployment_metadata
    cleanup_old_releases
    reload_services
    
    echo ""
    log "========================================"
    log "✅ DEPLOYMENT COMPLETED SUCCESSFULLY"
    log "========================================"
    log "Version: ${RELEASE_VERSION}"
    log "Location: ${CURRENT_LINK} -> ${RELEASE_DIR}"
    echo ""
}

# Run main function
main "$@"
