# ⚡ Quick Start Guide - CI/CD Deployment

Complete, professional CI/CD setup for Sistema de Ventas using GitHub Actions.

## 🎯 What You Get

✅ **Single Build, Multiple Environments**
- Build once (compile dependencies, assets)
- Deploy to staging (auto on every merge)
- Deploy to production (manual approval)

✅ **Zero-Downtime Deployments**
- Atomic symlink switches
- Instant rollback capability
- Maintenance mode during deploy

✅ **Professional Practices**
- Database backups before deployment
- Health checks after deployment
- Comprehensive audit logging
- Version tracking in logs
- Automated rollback on failure

✅ **Security**
- SSH key-based authentication
- GitHub Environment protection rules
- Production requires manual approval
- No secrets in repository
- No secrets in logs

---

## 🚀 First-Time Setup (15 minutes)

### Step 1: Create SSH Deploy Key

```bash
# Generate key pair
ssh-keygen -t ed25519 -f ~/.ssh/github_deploy -N "" -C "github-actions"

# This creates:
# ~/.ssh/github_deploy (private key)
# ~/.ssh/github_deploy.pub (public key)
```

### Step 2: Add Key to Servers

```bash
# Staging
ssh-copy-id -i ~/.ssh/github_deploy.pub deploy@staging.example.com

# Production  
ssh-copy-id -i ~/.ssh/github_deploy.pub deploy@prod.example.com

# Verify
ssh -i ~/.ssh/github_deploy deploy@staging.example.com
# Should work without password
```

### Step 3: Create GitHub Environments

**Settings → Environments → New environment**

Create two: **staging** and **production**

### Step 4: Add Staging Secrets

**Settings → Environments → staging → Add secret**

```
STAGING_HOST = staging.example.com
STAGING_USER = deploy
STAGING_SSH_KEY = [contents of ~/.ssh/github_deploy]
STAGING_SSH_PORT = 22
STAGING_PATH = /var/www/sistema-ventas
STAGING_URL = https://staging.example.com
```

### Step 5: Add Production Secrets

Same as staging but with PROD_ prefix and production URLs.

**IMPORTANT:** For production, also:
- Settings → Environments → production
- Click "Edit" 
- Check: "Required reviewers"
- Add team members who can approve production deployments

### Step 6: Prepare Servers

```bash
# SSH to staging AND production servers
ssh deploy@staging.example.com

# Create directory structure
mkdir -p /var/www/sistema-ventas/{releases,shared}

# Copy .env file
cp .env.example /var/www/sistema-ventas/shared/.env

# Edit for your environment
nano /var/www/sistema-ventas/shared/.env

# Set permissions
chmod 775 /var/www/sistema-ventas/shared
chmod 644 /var/www/sistema-ventas/shared/.env

# Repeat for production server
```

### Step 7: Verify Health Check Endpoint

The health check route should already be in `routes/api.php`:

```php
Route::get('/health', HealthController::class);
```

If not, add it:
```php
// routes/api.php
Route::get('/health', \App\Http\Controllers\HealthController::class);
```

### Step 8: First Deployment

```bash
# Push code to main branch
git push origin main

# Watch GitHub Actions → Actions tab
# You'll see:
# 1. Build & Release (creates artifact)
# 2. Deploy to Staging (automatic)
# 3. Deploy to Production (manual - triggers approval notification)

# For production deployment:
# 1. Go to Actions → Deploy to Production workflow
# 2. Click "Review deployments"
# 3. Select environment: production
# 4. Approve deployment
```

---

## 📊 Daily Usage

### Deploy to Staging (Automatic)

```bash
# Just push to main or develop
git commit -m "feat: new feature"
git push origin main

# Automatically:
# 1. Builds application
# 2. Creates GitHub Release
# 3. Deploys to staging
# 4. Health checks
# 5. Ready for production

# Watch progress: GitHub Actions tab
```

### Deploy to Production (Manual Approval)

```bash
# Option 1: Automatic after staging (requires approval)
# - Wait for staging deployment to complete
# - Go to: Actions → Deploy to Production
# - Click "Review deployments"
# - Approve

# Option 2: Manual trigger
# - Actions → Deploy to Production
# - Click "Run workflow"
# - Select release tag (e.g., v1.0.0-20260125-143022)
# - Approve the pending deployment
```

### Check Deployment Status

```bash
# GitHub Actions tab
Actions → Click workflow → See progress

# Or SSH to server
ssh deploy@prod.example.com
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Check health
curl https://app.example.com/api/health | jq
```

---

## 🔧 Troubleshooting

### "SSH connection refused"

```bash
# Check key is authorized on server
ssh -i ~/.ssh/github_deploy deploy@staging.example.com

# If fails, re-add key
ssh-copy-id -f -i ~/.ssh/github_deploy.pub deploy@staging.example.com
```

### "Health check failed"

```bash
# SSH to server
ssh deploy@prod.example.com

# Check application logs
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log | grep -E "ERROR|Exception"

# Check database connection
curl -v https://prod.example.com/api/health

# Check if current symlink points to latest release
ls -l /var/www/sistema-ventas/current
```

### "Insufficient disk space"

```bash
# Clean old releases
ssh deploy@prod.example.com
cd /var/www/sistema-ventas/releases
du -sh *  # Show sizes
ls -t | tail -n +4 | xargs rm -rf  # Keep last 3
```

### "Deployment stuck in maintenance mode"

```bash
# Remove maintenance file
ssh deploy@prod.example.com
rm -f /var/www/sistema-ventas/current/storage/framework/down

# Reload web server
sudo systemctl reload nginx
sudo systemctl reload php8.2-fpm
```

---

## 📝 Important Files

**Workflows:**
- `.github/workflows/build-release.yml` - Builds & creates release
- `.github/workflows/deploy-staging.yml` - Deploy to staging
- `.github/workflows/deploy-production.yml` - Deploy to production

**Documentation:**
- `GITHUB_SETUP.md` - Complete setup guide with all details
- `CICD_PIPELINE.md` - Pipeline architecture & explanation
- `deploy.sh` - Fallback deployment script (if Actions unavailable)

**Application Code:**
- `app/Services/AuditLogger.php` - Logging with version tracking
- `app/Http/Controllers/HealthController.php` - Health check endpoint
- `routes/api.php` - API routes (includes health check)

---

## 🔐 Security Reminders

- ✅ Never commit `.env` files
- ✅ SSH keys stored only in GitHub Secrets
- ✅ Production requires human approval
- ✅ Database backups before every prod deploy
- ✅ Automatic rollback on deployment failure
- ✅ Version tracking in all logs

---

## 📊 Common Commands

### Monitor Deployment

```bash
# SSH to server
ssh deploy@prod.example.com

# View latest deployment info
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# View last 20 lines of logs
tail -20 /var/www/sistema-ventas/current/storage/logs/laravel.log

# Check health status
curl https://app.example.com/api/health | jq

# View available releases
ls -lt /var/www/sistema-ventas/releases | head -5

# Check what's running now
readlink /var/www/sistema-ventas/current
```

### Manual Rollback

```bash
# SSH to server
ssh deploy@prod.example.com

# Get previous release from metadata
PREVIOUS=$(cat /var/www/sistema-ventas/shared/.deployment.json | jq -r '.previous_release')

# Switch symlink
ln -sfn "$PREVIOUS" /var/www/sistema-ventas/current

# Reload web server
sudo systemctl reload nginx php8.2-fpm

# Verify
curl https://app.example.com/api/health
```

### Database Restore

```bash
# Find backup
ssh deploy@prod.example.com
ls /var/www/sistema-ventas/shared/backups/

# Restore (example: MySQL)
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260125-143022.sql.gz | \
  mysql -h localhost -u user -p database_name
```

---

## 📚 More Information

For complete details, see:
- **[GITHUB_SETUP.md](./GITHUB_SETUP.md)** - Complete setup guide
- **[CICD_PIPELINE.md](./CICD_PIPELINE.md)** - Pipeline architecture details

---

## ✅ Verification Checklist

- [ ] SSH keys generated and authorized on servers
- [ ] GitHub Environments created (staging, production)
- [ ] All secrets added to GitHub Environments
- [ ] Server directories created (/releases, /shared, /backups)
- [ ] .env file in /shared on both servers
- [ ] Nginx configured with symlink to /current
- [ ] PHP-FPM configured properly
- [ ] Initial symlink created: `/current → /releases/initial`
- [ ] Health check endpoint working (`/api/health`)
- [ ] Database migrations up-to-date
- [ ] First deployment successful
- [ ] Health checks passing
- [ ] Application accessible at both URLs

---

## 🎉 You're Ready!

Your CI/CD pipeline is now fully operational:

1. **Push to main/develop** → Build & Release
2. **Automatic staging** → Deploy & Health checks
3. **Manual production** → Approval required
4. **Instant rollback** → On any failure

**Questions?** Check the detailed guides above or review workflow logs in GitHub Actions.

---

**Created:** 2026-01-25  
**Version:** 1.0.0  
**Status:** Ready for Production ✅
