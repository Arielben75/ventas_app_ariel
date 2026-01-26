# 🚀 CI/CD Pipeline Documentation

Complete guide to the Sistema de Ventas CI/CD pipeline with GitHub Actions.

## 📊 Pipeline Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        DEVELOPER PUSH                            │
│                   (main or develop branch)                       │
└────────────────────────┬────────────────────────────────────────┘
                         │
                         ▼
        ┌─────────────────────────────────────────┐
        │      Build & Release Workflow            │
        │  (.github/workflows/build-release.yml)  │
        └────────────┬────────────────────────────┘
                     │
        ┌────────────┴────────────┐
        │  Pre-build Quality      │
        │  - Pint (Formatting)    │
        │  - PHPStan (Analysis)   │
        │  - ESLint (JS)          │
        └────────────┬────────────┘
                     │
        ┌────────────▼────────────┐
        │   Build Application     │
        │  - Install dependencies │
        │  - Build frontend (Vite)│
        │  - Cache optimization   │
        └────────────┬────────────┘
                     │
        ┌────────────▼────────────┐
        │  Create GitHub Release  │
        │  - Artifact (.tar.gz)   │
        │  - Checksum (.sha256)   │
        │  - Metadata (.meta.json)│
        └────────────┬────────────┘
                     │
        ┌────────────▼───────────────────┐
        │  Deploy to Staging (Auto)       │
        │  (workflow_run trigger)         │
        └────────┬──────────────────┬─────┘
                 │                  │
    ┌────────────▼──────┐  ┌────────▼─────────┐
    │  SSH Connection   │  │  Download        │
    │  Pre-deploy check │  │  Artifact        │
    └────────────┬──────┘  │  Verify integrity│
                 │          └────────┬─────────┘
                 │                   │
        ┌────────▼───────────────────▼──┐
        │  Extract & Deploy              │
        │  - Run migrations              │
        │  - Clear caches                │
        │  - Atomic symlink switch       │
        │  - Cleanup old releases        │
        └────────┬───────────────────────┘
                 │
        ┌────────▼──────────────┐
        │  Health Checks        │
        │  (3 retries, 5s wait) │
        │  /api/health → 200 OK │
        └────────┬──────────────┘
                 │
        ┌────────▼────────────────────────┐
        │  Deployment Success              │
        │  Ready for Production            │
        └────────┬─────────────────────────┘
                 │
        ┌────────▼──────────────────────────┐
        │  Deploy to Production (Manual)     │
        │  (requires environment approval)   │
        │  (workflow_dispatch or auto-ready)│
        └────────┬───────────────────────────┘
                 │
        ┌────────▼──────────────────┐
        │  Production Deployment    │
        │  - Maintenance mode ON    │
        │  - Database backup        │
        │  - Run migrations         │
        │  - Atomic symlink switch  │
        │  - Maintenance mode OFF   │
        └────────┬──────────────────┘
                 │
        ┌────────▼──────────────────┐
        │  Health Checks            │
        │  (5 retries, 10s wait)    │
        │  /api/health → 200 OK     │
        └────────┬──────────────────┘
                 │
        ┌────────▼──────────────┐
        │  ✅ Production Live    │
        │  📊 Logs & Metadata    │
        └───────────────────────┘
```

---

## 🔄 Workflows Overview

### 1️⃣ Build & Release (`build-release.yml`)

**Triggers:**
- Push to `main` or `develop`
- Manual workflow dispatch

**What it does:**
1. Runs quality gates (Pint, PHPStan, ESLint)
2. Builds application once
3. Creates tar.gz artifact with all code
4. Generates checksum for integrity verification
5. Creates GitHub Release
6. Stores artifacts for 30 days

**Key Files:**
- Creates: `.tar.gz`, `.sha256`, `.meta.json`
- Excludes: git folder, node_modules, test files

**Duration:** ~8-10 minutes

---

### 2️⃣ Deploy to Staging (`deploy-staging.yml`)

**Triggers:**
- Automatic after successful `build-release.yml` on main/develop
- Manual `workflow_dispatch` with release tag

**What it does:**
1. Verifies staging server readiness (disk space, directories)
2. Downloads artifact from GitHub releases
3. Verifies checksum integrity
4. Extracts to new `/releases/{timestamp}/` directory
5. Links shared resources (`.env`, `storage`)
6. Clears application caches
7. Runs database migrations with `--force`
8. **Atomic symlink switch**: `/current → /releases/{timestamp}/`
9. Reloads web server (Nginx + PHP-FPM)
10. Health checks with 3 retries
11. Cleans up old releases (keeps last 5)

**SSH Commands Used:**
- `mkdir`, `tar`, `ln -sfn` (atomic switch)
- `php artisan migrate --force`
- `sudo systemctl reload`

**Health Check:**
- Endpoint: `/api/health`
- Expected: HTTP 200
- Timeout: 30 seconds
- Retries: 3 (every 5 seconds)

**Duration:** ~5-7 minutes

**On Failure:**
- Previous symlink not switched
- Server continues running previous version
- Manual investigation required

---

### 3️⃣ Deploy to Production (`deploy-production.yml`)

**Triggers:**
- Manual `workflow_dispatch` with release tag
- OR automatic after staging deployment (requires approval)

**Requires:**
- ✅ Manual approval via GitHub Environment
- ✅ Assigned reviewer acknowledgment

**What it does:**
1. Checks staging deployment was successful
2. Gets release tag from input or latest production release
3. **MAINTENANCE MODE ON** (handles in-flight requests)
4. Downloads and verifies artifact
5. Pre-deploy checks (disk space, directories)
6. Extracts to new `/releases/{timestamp}/` directory
7. **Creates database backup** before migrations
8. Runs migrations with `--force`
9. **Atomic symlink switch**
10. Saves deployment metadata (who, when, version, backup)
11. **MAINTENANCE MODE OFF**
12. Health checks with 5 retries
13. **Automatic rollback on failure**
14. Cleans up old releases (keeps last 3)

**Health Check (Production):**
- Endpoint: `/api/health`
- Expected: HTTP 200
- Timeout: 60 seconds
- Retries: 5 (every 10 seconds)

**Database Backup:**
- Path: `/shared/backups/pre-{timestamp}.sql.gz`
- Used for manual restore if needed
- Supports MySQL and PostgreSQL

**On Failure:**
- Automatic rollback to previous release
- Symlink switched back
- Application restored to previous version
- **NO manual intervention needed**

**Duration:** ~10-12 minutes

---

## 🔐 Environment Configuration

### GitHub Secrets

All secrets are stored in GitHub Environment settings, not in repository.

**Both Environments:**
```
SSH_HOST
SSH_USER  
SSH_KEY (private key content)
SSH_PORT
DEPLOY_PATH
URL (for health checks)
```

**Example:**
```bash
STAGING_HOST = staging.example.com
STAGING_USER = deploy
STAGING_SSH_KEY = -----BEGIN OPENSSH PRIVATE KEY-----
                  ... key content ...
                  -----END OPENSSH PRIVATE KEY-----
STAGING_SSH_PORT = 22
STAGING_PATH = /var/www/sistema-ventas
STAGING_URL = https://staging.example.com
```

---

## 📁 Release Directory Structure

After deployment, server has:

```
/var/www/sistema-ventas/
├── current/ → (symlink to latest release)
├── releases/
│   ├── 20260125-143022/  ← Latest
│   │   ├── app/
│   │   ├── bootstrap/
│   │   ├── config/
│   │   ├── database/
│   │   ├── public/
│   │   ├── resources/
│   │   ├── routes/
│   │   ├── vendor/
│   │   ├── storage/ → (symlink to shared/storage)
│   │   ├── .env → (symlink to shared/.env)
│   │   └── artisan
│   ├── 20260124-120000/
│   └── 20260123-100000/
└── shared/
    ├── .env  (configuration)
    ├── .env.example
    ├── .deployment.json (metadata from last deploy)
    ├── .previous_release (path to rollback target)
    ├── storage/
    │   ├── app/
    │   ├── framework/
    │   │   ├── cache/
    │   │   └── sessions/
    │   └── logs/
    └── backups/
        ├── pre-20260125-143022.sql.gz
        ├── pre-20260124-120000.sql.gz
        └── pre-20260123-100000.sql.gz
```

---

## 🔐 Atomic Symlink Switch

The key to zero-downtime deployments:

```bash
# OLD (non-atomic):
rm /var/www/current
ln -s /var/www/releases/new_release /var/www/current
# ❌ Downtime window: rm completes before ln completes

# NEW (atomic):
ln -sfn /var/www/releases/new_release /var/www/current
# ✅ Atomic operation: symlink switches instantly
```

The `-f` flag forces overwrite, `-n` treats symlink itself as target.

---

## 📊 Deployment Metadata

Each deployment saves metadata in `shared/.deployment.json`:

```json
{
  "release": "v1.0.0-20260125-143022",
  "deployed_at": "2026-01-25T14:30:22+00:00",
  "deployed_by": "github-username",
  "workflow_run_id": "12345678901",
  "commit": "abc123def456...",
  "branch": "main",
  "backup": "pre-20260125-143022.sql.gz",
  "previous_release": "/var/www/sistema-ventas/releases/20260124-120000"
}
```

**Used by:**
- Audit logging (version tracking)
- Health checks (shows current version)
- Rollback procedures
- Accountability tracking

---

## 🏥 Health Check Endpoint

Located at `/api/health`, returns:

```json
{
  "status": "ok",
  "timestamp": "2026-01-25T14:30:22+00:00",
  "environment": "production",
  "app": {
    "name": "Sistema de Ventas",
    "version": "v1.0.0-20260125-143022"
  },
  "checks": {
    "database": {
      "status": "ok",
      "latency_ms": 2
    },
    "cache": {
      "status": "ok"
    }
  }
}
```

**HTTP 200:** All systems healthy  
**HTTP 503:** System degraded/unhealthy

---

## 🔄 Rollback Scenarios

### Automatic Rollback (Production)

Triggered by:
- Health check failure after deployment
- Migration failure
- Any error during deployment steps

**Process:**
1. Detects failure
2. Reads `.previous_release` from shared directory
3. Switches symlink: `ln -sfn /previous/release /current`
4. Reloads web server
5. Logs rollback event

**Result:** Application instantly reverts to previous version

### Manual Rollback

```bash
# 1. SSH to server
ssh deploy@prod.example.com

# 2. List available releases
cd /var/www/sistema-ventas/releases
ls -lt  # Shows releases, newest first

# 3. Check which was running before
cat /var/www/sistema-ventas/shared/.deployment.json

# 4. Switch to previous (e.g., 20260124-120000)
ln -sfn /var/www/sistema-ventas/releases/20260124-120000 /var/www/sistema-ventas/current

# 5. Reload web server
sudo systemctl reload nginx
sudo systemctl reload php8.2-fpm

# 6. Verify
curl https://app.example.com/api/health
```

### Database Rollback

```bash
# 1. Find backup file
ls /var/www/sistema-ventas/shared/backups/

# 2. Restore (MySQL)
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260125-143022.sql.gz | \
  mysql -h localhost -u user -p database_name

# 3. Verify
# Test application functionality
```

---

## 📝 Audit Logging

All operations logged with context:

```
[2026-01-25 14:30:22]
ENVIRONMENT: production | VERSION: v1.0.0-20260125-143022
RELEASE: v1.0.0-20260125-143022
TYPE: VENTA_CREADA
LEVEL: info
DESCRIPTION: Venta #1234 creada por 5000.00
USER: 1 | John Doe (john@example.com)
IP: 192.168.1.100
URL: https://app.example.com/api/v1/ventas
CONTEXT: {
  "venta_id": 1234,
  "amount": 5000.00
}
```

Logged to: `/var/www/sistema-ventas/current/storage/logs/laravel.log`

---

## 🚨 Common Issues & Solutions

### Issue: "Artifact not found"

**Cause:** GitHub Release download failed  
**Solution:**
1. Check release exists on GitHub
2. Verify artifact name matches
3. Check GitHub token in secrets

### Issue: "Health check failed after deployment"

**Cause:** Application not starting, database issue, or connectivity problem  
**Solution:**
1. Check application logs: `tail -f storage/logs/laravel.log`
2. Check database connection in `.env`
3. Verify migrations ran: `php artisan migrate:status`
4. Manual rollback if needed

### Issue: "Insufficient disk space"

**Cause:** Old releases and backups consuming space  
**Solution:**
```bash
# Manual cleanup
cd /var/www/sistema-ventas/releases
du -sh *  # Show sizes
ls -t | tail -n +4 | xargs rm -rf  # Keep last 3
```

### Issue: "SSH connection refused"

**Cause:** SSH key not authorized, wrong port, or firewall  
**Solution:**
```bash
# Test SSH locally
ssh -i github_deploy.pub deploy@prod.example.com

# Verify key in authorized_keys
cat ~/.ssh/authorized_keys | grep github

# Check SSH port
grep '^Port' /etc/ssh/sshd_config
```

---

## 📊 Monitoring Commands

```bash
# View current deployment
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Check current symlink
ls -l /var/www/sistema-ventas/current

# View recent releases
ls -lt /var/www/sistema-ventas/releases | head -5

# Check application health
curl https://app.example.com/api/health | jq

# Monitor logs in real-time
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log | grep -E 'VENTA|COMPRA|ERROR'

# Check disk usage
df -h /var/www/sistema-ventas
du -sh /var/www/sistema-ventas/releases
```

---

## 🔐 Security Best Practices

1. **Never commit secrets to repository**
   - Use GitHub Environments exclusively
   - Rotate SSH keys every 90 days

2. **Production requires approval**
   - Add team members as required reviewers
   - Log all deployments and approvers

3. **Database backups before every production deploy**
   - Test restores periodically
   - Store in separate secure location

4. **Health checks before going live**
   - Ensures application is working
   - Prevents silent failures

5. **Atomic deploys and rollbacks**
   - Zero-downtime deployments
   - Instant rollback capability

---

## 📚 References

- [Laravel Deployment](https://laravel.com/docs/11.x/deployment)
- [GitHub Actions](https://docs.github.com/en/actions)
- [SSH Key Management](https://man.openbsd.org/ssh-keygen)
- [Atomic Operations](https://en.wikipedia.org/wiki/Atomicity_(database_systems))

---

**Last Updated:** 2026-01-25  
**Version:** 1.0.0
