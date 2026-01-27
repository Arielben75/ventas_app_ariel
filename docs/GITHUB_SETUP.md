# 🔐 GitHub CI/CD Setup Guide

Complete setup instructions for GitHub Actions workflows, environments, and secrets for Sistema de Ventas.

## 📋 Table of Contents

1. [Repository Secrets](#repository-secrets)
2. [GitHub Environments](#github-environments)
3. [SSH Key Setup](#ssh-key-setup)
4. [Server Preparation](#server-preparation)
5. [Pipeline Overview](#pipeline-overview)
6. [Health Checks](#health-checks)
7. [Rollback Procedures](#rollback-procedures)

---

## 🔐 Repository Secrets

GitHub Secrets are configured at **Settings → Secrets and variables → Actions → Secrets**.

### Global Secrets (Required)
```
GITHUB_TOKEN: (automatically available)
```

---

## 🌍 GitHub Environments

Create **two environments** in your GitHub repository:
- **Settings → Environments → New environment**

### 1️⃣ Staging Environment

**Environment name:** `staging`

**Deployment branches:** 
- Automatically trigger on: `main`, `develop`

**Secrets to add:**

| Secret | Value | Description |
|--------|-------|-------------|
| `STAGING_HOST` | `staging.example.com` | Staging server hostname/IP |
| `STAGING_USER` | `deploy` | SSH user for deployment |
| `STAGING_SSH_KEY` | (private key) | Private SSH key for authentication |
| `STAGING_SSH_PORT` | `22` | SSH port (default: 22) |
| `STAGING_PATH` | `/var/www/sistema-ventas` | Deployment root path |
| `STAGING_URL` | `https://staging.example.com` | Public URL for health checks |

**How to generate SSH key:**
```bash
# Generate SSH key pair
ssh-keygen -t ed25519 -f deploy_key -C "github-actions" -N ""

# Copy private key to GitHub (STAGING_SSH_KEY)
cat deploy_key

# Add public key to server authorized_keys
cat deploy_key.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

---

### 2️⃣ Production Environment

**Environment name:** `production`

**Deployment protection:**
- ✅ **Enable "Required reviewers"**
- Add team members or specific users as reviewers
- Require approval before deployment

**Secrets to add:**

| Secret | Value | Description |
|--------|-------|-------------|
| `PROD_HOST` | `prod.example.com` | Production server hostname/IP |
| `PROD_USER` | `deploy` | SSH user for deployment |
| `PROD_SSH_KEY` | (private key) | Private SSH key for authentication |
| `PROD_SSH_PORT` | `22` | SSH port (default: 22) |
| `PROD_PATH` | `/var/www/sistema-ventas` | Deployment root path |
| `PROD_URL` | `https://app.example.com` | Public URL for health checks |

---

## 🔑 SSH Key Setup

### Option 1: Single Deploy Key (Recommended)

Generate once, use for both staging and production:

```bash
# Generate key
ssh-keygen -t ed25519 -f github_deploy -C "github-actions" -N ""

# Save to GitHub Secrets (both environments)
# STAGING_SSH_KEY = contents of github_deploy
# PROD_SSH_KEY = contents of github_deploy

# Add public key to both servers
ssh-copy-id -i github_deploy.pub -p 22 deploy@staging.example.com
ssh-copy-id -i github_deploy.pub -p 22 deploy@prod.example.com
```

### Option 2: Separate Keys per Environment

```bash
# Staging key
ssh-keygen -t ed25519 -f staging_deploy -C "github-staging" -N ""
ssh-copy-id -i staging_deploy.pub deploy@staging.example.com

# Production key
ssh-keygen -t ed25519 -f prod_deploy -C "github-production" -N ""
ssh-copy-id -i prod_deploy.pub deploy@prod.example.com
```

### Security Best Practices

1. **Never commit SSH keys to repository**
2. **Rotate keys every 90 days**
3. **Use ed25519 keys** (more secure than RSA)
4. **Restrict key permissions on server:**
   ```bash
   chmod 700 ~/.ssh
   chmod 600 ~/.ssh/authorized_keys
   ```
5. **Use deploy user** (not root):
   ```bash
   sudo useradd -m -s /bin/bash deploy
   sudo usermod -aG www-data deploy
   ```

---

## 🖥️ Server Preparation

### Prerequisites on Staging & Production

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install dependencies
sudo apt install -y \
  php8.2-fpm php8.2-cli php8.2-mysql php8.2-pgsql \
  php8.2-mbstring php8.2-xml php8.2-zip php8.2-intl \
  mysql-client postgresql-client \
  nginx curl git
```

### Directory Structure

Create base directory structure:

```bash
# As deploy user
mkdir -p /var/www/sistema-ventas/{releases,shared}

# Shared resources
mkdir -p /var/www/sistema-ventas/shared/{storage,backups}

# .env file (copy from development)
cp .env.example /var/www/sistema-ventas/shared/.env

# Set permissions
chmod 775 /var/www/sistema-ventas/shared/storage
chmod 644 /var/www/sistema-ventas/shared/.env
```

### Initial Symlinks

```bash
cd /var/www/sistema-ventas

# Create initial current symlink (will point to first release)
ln -s releases/initial current

# This gets updated atomically during each deployment
```

### Nginx Configuration

```nginx
# /etc/nginx/sites-available/sistema-ventas
server {
    listen 80;
    listen [::]:80;
    server_name staging.example.com;
    
    # Redirect to HTTPS
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name staging.example.com;
    
    ssl_certificate /etc/letsencrypt/live/staging.example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/staging.example.com/privkey.pem;
    
    root /var/www/sistema-ventas/current/public;
    index index.php index.html index.htm;
    
    # Health check endpoint
    location /api/health {
        try_files $uri $uri/ /index.php?$query_string;
    }
    
    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }
    
    location ~ \.php$ {
        fastcgi_pass unix:/run/php/php8.2-fpm.sock;
        fastcgi_param SCRIPT_FILENAME $realpath_root$fastcgi_script_name;
        include fastcgi_params;
    }
}
```

Enable and reload:
```bash
sudo ln -s /etc/nginx/sites-available/sistema-ventas /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

### PHP-FPM Configuration

```ini
# /etc/php/8.2/fpm/pool.d/www.conf
[www]
user = www-data
group = www-data
listen = /run/php/php8.2-fpm.sock
listen.owner = www-data
listen.group = www-data

; Allow deploy user to reload PHP-FPM
; Add to sudoers: deploy ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.2-fpm
```

### Sudoers Configuration

Allow deploy user to run necessary commands without password:

```bash
sudo visudo
# Add lines:
deploy ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.2-fpm
deploy ALL=(ALL) NOPASSWD: /bin/systemctl reload nginx
deploy ALL=(ALL) NOPASSWD: /usr/bin/supervisorctl restart
deploy ALL=(ALL) NOPASSWD: /bin/chown
deploy ALL=(ALL) NOPASSWD: /bin/find
deploy ALL=(ALL) NOPASSWD: /bin/chmod
```

---

## 🔄 Pipeline Overview

### Workflow Triggers

```
main/develop branch → Build & Release
                            ↓
                   Create GitHub Release
                   (artifact + metadata)
                            ↓
                  ┌─────────┴─────────┐
                  ↓                   ↓
            Deploy to Staging   (available)
                  ↓
           Health Checks (3 retries)
                  ↓
        Available for Production Deploy
                  (manual approval required)
```

### Build Process

1. **Pre-build quality gates**
   - Laravel Pint (formatting)
   - PHPStan (static analysis)
   - ESLint (frontend linting)

2. **Build & Release**
   - Single compilation (reused for all environments)
   - Create tar.gz artifact with:
     - PHP code (vendor included)
     - JavaScript assets (built with Vite)
     - Configuration files
     - Version metadata

3. **GitHub Release**
   - Tag: `v1.0.0-YYYYMMDD-HHMMSS`
   - Artifact: `sistema-ventas-{tag}.tar.gz`
   - Checksum: `.sha256` file
   - Metadata: `.meta.json`

### Deploy to Staging

**Trigger:** Automatic after successful build
- Downloads artifact
- Verifies integrity (checksum)
- Extracts to `/releases/{timestamp}/`
- Links shared resources (`.env`, `storage`)
- Runs migrations
- Optimizes application
- **Atomic symlink switch**: `/current → /releases/{timestamp}/`
- Health checks with retries
- Cleanup old releases (keep last 5)

### Deploy to Production

**Trigger:** Manual (requires environment approval)
- Same steps as staging
- Enables maintenance mode before deploying
- Creates database backup
- Health checks with more retries (5 instead of 3)
- Automatic rollback on failure
- Disables maintenance mode on success
- Cleanup old releases (keep last 3 for production)

---

## 🏥 Health Checks

### Health Check Endpoint

The application should have a `/api/health` endpoint returning `200 OK`:

```php
// routes/api.php
Route::get('/health', function () {
    return response()->json([
        'status' => 'ok',
        'version' => config('app.version'),
        'environment' => config('app.env'),
        'timestamp' => now()->toIso8601String(),
    ]);
})->name('health');
```

### Staging Health Check
- URL: `$STAGING_URL/api/health`
- Timeout: 30 seconds
- Retries: 3
- Interval: 5 seconds between retries

### Production Health Check
- URL: `$PROD_URL/api/health`
- Timeout: 60 seconds
- Retries: 5
- Interval: 10 seconds between retries

---

## 🔙 Rollback Procedures

### Automatic Rollback (on deployment failure)

Production deployment automatically rolls back if:
- Health checks fail
- Migrations fail
- Any step fails during deployment

Process:
1. Saves previous release path before deploying
2. On failure, switches symlink back to previous release
3. Reloads web server
4. Logs rollback to deployment metadata

### Manual Rollback

```bash
# SSH into server
ssh deploy@prod.example.com

# List releases
cd /var/www/sistema-ventas/releases
ls -lt

# Switch to previous release
ln -sfn /var/www/sistema-ventas/releases/20260124-153022 /var/www/sistema-ventas/current

# Reload web server
sudo systemctl reload nginx
sudo systemctl reload php8.2-fpm

# Verify
curl https://app.example.com/api/health
```

### Restore from Database Backup

Backups are created before each production deployment:

```bash
# List backups
ls -lt /var/www/sistema-ventas/shared/backups/

# Restore (MySQL example)
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260124-153022.sql.gz | \
  mysql -h DB_HOST -u DB_USER -p DB_NAME

# For PostgreSQL
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260124-153022.sql.gz | \
  psql -h DB_HOST -U DB_USER DB_NAME
```

---

## 📊 Deployment Metadata

Each deployment saves metadata in `/shared/.deployment.json`:

```json
{
  "release": "v1.0.0-20260125-143022",
  "deployed_at": "2026-01-25T14:30:22+00:00",
  "deployed_by": "github-user",
  "workflow_run_id": "123456789",
  "commit": "abc123def456...",
  "branch": "main",
  "backup": "pre-20260125-143022.sql.gz",
  "previous_release": "/var/www/sistema-ventas/releases/20260124-120000"
}
```

Use this for:
- Audit logging
- Release tracking
- Debugging deployments
- Accountability

---

## 🔍 Monitoring & Logs

### GitHub Actions Logs

View deployment logs in repository:
- **Actions tab** → Select workflow → Click run
- Shows all steps with timestamps
- Real-time output during deployment

### Server Application Logs

```bash
# Laravel application logs
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log

# Nginx access/error logs
tail -f /var/log/nginx/access.log
tail -f /var/log/nginx/error.log

# PHP-FPM logs
tail -f /var/log/php8.2-fpm.log

# Deployment metadata
cat /var/www/sistema-ventas/shared/.deployment.json | jq
```

### Key Metrics to Monitor

1. **Deployment Duration**
   - Build: ~5-10 minutes
   - Staging Deploy: ~5 minutes
   - Prod Deploy: ~10 minutes

2. **Health Check Success Rate**
   - Target: 100%
   - Failures indicate application issues

3. **Storage Space**
   - Releases directory growth
   - Backup retention

4. **Database Migration Time**
   - Critical on large databases
   - Monitor for slow queries

---

## 🚨 Troubleshooting

### Deployment Fails: "SSH connection refused"

- **Check:** Server hostname and SSH port
- **Check:** SSH key is added to authorized_keys
- **Check:** Firewall allows SSH port
- **Fix:** `ssh-copy-id -i key.pub deploy@host`

### Deployment Fails: "Insufficient disk space"

- **Staging requires:** 2 GB free
- **Production requires:** 3 GB free
- **Fix:** Clean old releases or increase storage
  ```bash
  cd /var/www/sistema-ventas/releases
  ls -t | tail -n +4 | xargs rm -rf  # Keep last 3
  ```

### Health Check Fails

- **Check:** `/api/health` endpoint exists
- **Check:** Application is actually running
- **Check:** Database connection works
- **Debug:** `curl -v https://staging.example.com/api/health`

### Database Migrations Fail

- **Check:** Migration files syntax
- **Check:** Database permissions
- **Check:** Sufficient disk space in database
- **Rollback:** Automatic (symlink switched back)

### Maintenance Mode Stuck

```bash
# Remove maintenance file
rm -f /var/www/sistema-ventas/current/storage/framework/down

# Or use Artisan
/var/www/sistema-ventas/current/artisan up
```

---

## 📝 Checklist: First Deployment

- [ ] SSH keys generated and added to servers
- [ ] GitHub Environment "staging" created with secrets
- [ ] GitHub Environment "production" created with secrets
- [ ] Server directories created (`/releases`, `/shared`)
- [ ] `.env` file copied to `/shared/.env`
- [ ] Nginx configured and symlink pointing to releases
- [ ] PHP-FPM configured and sudoers set
- [ ] Initial symlink created in `/var/www/sistema-ventas/current`
- [ ] Health check endpoint implemented (`/api/health`)
- [ ] Database prepared (migrations up to date)
- [ ] First deployment: manual trigger `workflow_dispatch`
- [ ] Health checks pass
- [ ] Application accessible at both URLs

---

## 🔐 Security Checklist

- [ ] SSH keys use ed25519 encryption
- [ ] SSH keys never committed to repository
- [ ] Secrets not visible in logs
- [ ] Deploy user is not root
- [ ] Deploy user can only run necessary commands (sudoers)
- [ ] Production environment requires approval
- [ ] Reviewers assigned to production environment
- [ ] .env files not in repository (only .env.example)
- [ ] Database credentials protected
- [ ] HTTPS enabled on both environments
- [ ] SSL certificates valid and auto-renewing
- [ ] Regular security audits (`composer audit`, `npm audit`)

---

## 📚 Additional Resources

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Laravel Deployment Guide](https://laravel.com/docs/11.x/deployment)
- [SSH Key Management Best Practices](https://wiki.archlinux.org/title/SSH_keys)
- [Nginx Configuration](https://nginx.org/en/docs/)

---

**Last Updated:** 2026-01-25  
**Version:** 1.0  
**Maintained by:** Development Team
