#!/bin/bash

###############################################################################
# Rollback Script for Staging Environment
# This script rolls back to a previous release
###############################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Configuration
DEPLOY_PATH="${DEPLOY_PATH:-/var/www/sistema-ventas}"
RELEASES_DIR="${DEPLOY_PATH}/releases"
CURRENT_LINK="${DEPLOY_PATH}/current"
SHARED_DIR="${DEPLOY_PATH}/shared"

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

warning() {
    echo -e "${" YELLOW}[WARNING]${NC} $1"
}

list_releases() {
    log "Available releases:"
    echo ""
    cd "${RELEASES_DIR}"
    ls -dt */ | nl
    echo ""
}

get_previous_release() {
    cd "${RELEASES_DIR}"
    
    # Get current release basename
    CURRENT_RELEASE=$(basename "$(readlink -f ${CURRENT_LINK})")
    
    # Get list of all releases sorted by date (newest first)
    RELEASES=($(ls -dt */))
    
    # Find the previous release (the one before current)
    PREVIOUS=""
    FOUND_CURRENT=false
    
    for release in "${RELEASES[@]}"; do
        release_name=$(basename "$release")
        
        if [ "$FOUND_CURRENT" = true ]; then
            PREVIOUS="$release_name"
            break
        fi
        
        if [ "$release_name" = "$CURRENT_RELEASE" ]; then
            FOUND_CURRENT=true
        fi
    done
    
    echo "$PREVIOUS"
}

confirm_rollback() {
    local target_release=$1
    
    echo ""
    warning "You are about to rollback to: ${target_release}"
    echo ""
    read -p "Are you sure you want to continue? (yes/no): " -r
    echo ""
    
    if [[ ! $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
        error "Rollback cancelled by user"
        exit 1
    fi
}

perform_rollback() {
    local target_release=$1
    local target_path="${RELEASES_DIR}/${target_release}"
    
    # Verify target release exists
    if [ ! -d "$target_path" ]; then
        error "Release not found: ${target_release}"
        exit 1
    fi
    
    log "Starting rollback to ${target_release}..."
    
    # Switch symlink
    log "Switching symlink..."
    ln -sfn "${target_path}" "${CURRENT_LINK}"
    
    # Clear caches
    log "Clearing caches..."
    cd "${target_path}"
    php artisan optimize:clear || true
    php artisan config:cache || true
    php artisan route:cache || true
    php artisan view:cache || true
    
    # Update deployment metadata
    log "Updating deployment metadata..."
    cat > "${SHARED_DIR}/.deployment.json" << EOF
{
  "version": "${target_release}",
  "deployed_at": "$(date -Iseconds)",
  "deployed_by": "${USER}",
  "rollback": true,
  "environment": "staging"
}
EOF
    
    # Reload services
    log "Reloading services..."
    sudo systemctl reload php8.2-fpm || sudo systemctl reload php-fpm || warning "Could not reload PHP-FPM"
    sudo systemctl reload nginx || warning "Could not reload Nginx"
    
    sleep 2
    
    log "✅ Rollback completed successfully"
    log "Current release: ${target_release}"
}

main() {
    echo ""
    log "========================================"
    log "🔄 ROLLBACK TOOL"
    log "========================================"
    echo ""
    
    # Check if releases directory exists
    if [ ! -d "$RELEASES_DIR" ]; then
        error "Releases directory not found: ${RELEASES_DIR}"
        exit 1
    fi
    
    # Check if we have a parameter (specific release to rollback to)
    if [ -n "$1" ]; then
        TARGET_RELEASE="$1"
        log "Target release specified: ${TARGET_RELEASE}"
    else
        # Auto-detect previous release
        TARGET_RELEASE=$(get_previous_release)
        
        if [ -z "$TARGET_RELEASE" ]; then
            error "No previous release found to rollback to"
            list_releases
            exit 1
        fi
        
        log "Previous release detected: ${TARGET_RELEASE}"
    fi
    
    # Show available releases
    list_releases
    
    # Confirm rollback
    confirm_rollback "$TARGET_RELEASE"
    
    # Perform rollback
    perform_rollback "$TARGET_RELEASE"
    
    echo ""
    log "========================================"
    log "✅ ROLLBACK COMPLETE"
    log "========================================"
    echo ""
}

main "$@"
