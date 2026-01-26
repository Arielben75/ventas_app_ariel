# Guía Rápida: Configuración Final para Deployment

## Estado Actual

✅ Servidor staging (192.168.1.6) configurado con `setup-staging-server.sh`  
✅ Usuario `ariel` con permisos completos  
✅ Estructura `/var/www/ventas-staging` creada  
✅ MySQL, Nginx, PHP 8.3 instalados  
✅ Workflows y scripts de deployment creados  

## Pasos Finales (10-15 minutos)

### 1. Configurar SSH entre Runner y Staging Server

**En el Runner (192.168.1.5)**:

```bash
# Conectar al runner como usuario que ejecuta GitHub Actions
sudo su - runner  # Ajusta según tu usuario

# Generar SSH key (presiona Enter 2 veces para sin passphrase)
ssh-keygen -t ed25519 -f ~/.ssh/id_rsa

# Mostrar clave pública
cat ~/.ssh/id_rsa.pub
# Copiar el output completo
```

**En el Servidor Staging (192.168.1.6)**:

```bash
# Como usuario ariel
mkdir -p ~/.ssh
chmod 700 ~/.ssh
nano ~/.ssh/authorized_keys
# Pegar la clave pública del runner
# Guardar: Ctrl+X, Y, Enter

chmod 600 ~/.ssh/authorized_keys
```

**Configurar Sudo (IMPORTANTE)**:

```bash
# En el servidor staging como ariel
ssh ariel@192.168.1.6

# Configurar sudoers para reload de servicios
sudo tee /etc/sudoers.d/deploy-staging > /dev/null << 'EOF'
ariel ALL=(ALL) NOPASSWD: /bin/systemctl reload nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl restart nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.3-fpm
ariel ALL=(ALL) NOPASSWD: /bin/systemctl restart php8.3-fpm
ariel ALL=(ALL) NOPASSWD: /bin/systemctl status nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl status php8.3-fpm
EOF

sudo chmod 0440 /etc/sudoers.d/deploy-staging
sudo visudo -c
exit
```

**Test desde Runner**:

```bash
# Test SSH
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "echo 'SSH OK'"

# Test sudo (NO debe pedir password)
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "sudo systemctl status nginx"
```

### 2. Configurar GitHub Environment & Secrets

**GitHub → Settings → Environments → New environment** → Nombre: `staging`

**Agregar estos Secrets**:

```
STAGING_HOST=192.168.1.6
STAGING_USER=ariel
STAGING_SSH_PORT=22
STAGING_PATH=/var/www/ventas-staging
STAGING_URL=http://192.168.1.6
STAGING_DB_HOST=127.0.0.1
STAGING_DB_PORT=3306
STAGING_DB_NAME=laravel
STAGING_DB_USER=ventas_staging
STAGING_DB_PASSWORD=St4g1ng_V3nt4s_2026!
```

> **Nota**: NO necesitas `STAGING_SSH_KEY` porque el runner usa su clave local.

### 3. Generar APP_KEY en .env

```bash
ssh ariel@192.168.1.6
cd /var/www/ventas-staging/shared
php artisan key:generate
# O manualmente:
php -r "echo 'APP_KEY=base64:' . base64_encode(random_bytes(32)) . PHP_EOL;"
```

Editar `.env`:

```bash
nano /var/www/ventas-staging/shared/.env
```

Asegurar que tenga:
```
APP_KEY=base64:... (generada arriba)
APP_VERSION=dev
LOG_CHANNEL=daily  # o 'json' para logs estructurados
```

### 4. Crear y Push Rama Staging

```bash
git checkout -b staging
git push origin staging
```

### 5. Primer Deployment de Prueba

**Opción A - Automático**:

```bash
# Hacer un cambio pequeño
echo "# Test deployment" >> README.md
git add README.md
git commit -m "test: first staging deployment"
git push origin staging
```

GitHub Actions ejecutará automáticamente:
1. CI (quality gates)
2. Deploy (si CI pasa)

**Opción B - Manual**:

GitHub → Actions → Deploy to Staging → Run workflow → Branch: `staging` → Run

### 6. Verificar Deployment

1. **GitHub Actions**: Ver que workflow completa exitosamente
2. **Health Check**:
   ```bash
   curl http://192.168.1.6/api/health | jq
   ```
3. **Logs**:
   ```bash
   ssh ariel@192.168.1.6
   tail -f /var/www/ventas-staging/shared/storage/logs/laravel.log
   ```

## Configuración de Secrets - Visual

| Secret | Valor | Origen |
|--------|-------|--------|
| STAGING_HOST | 192.168.1.6 | IP del servidor |
| STAGING_USER | ariel | Tu usuario existente |
| STAGING_PATH | /var/www/ventas-staging | Del script setup |
| STAGING_DB_NAME | laravel | Del script setup (línea 26) |
| STAGING_DB_USER | ventas_staging | Del script setup (línea 27) |
| STAGING_DB_PASSWORD | St4g1ng_V3nt4s_2026! | Del script setup (línea 28) |

## Troubleshooting Rápido

### Deployment falla en SSH
```bash
# Verificar desde runner
ssh -i ~/.ssh/id_rsa -v ariel@192.168.1.6
```

### Health check falla
```bash
# Ver logs
ssh ariel@192.168.1.6
tail -100 /var/www/ventas-staging/shared/storage/logs/laravel.log
sudo systemctl status nginx
sudo systemctl status php8.3-fpm
```

### CI falla
Ver GitHub Actions → Staging CI Pipeline → Detalles del error

## Diagrama de Flujo

```
Developer
   │
   ├─ Push a 'staging'
   │
   ▼
GitHub Actions: Staging CI
   ├─ Backend Lint (Pint)
   ├─ Backend Tests (PHPUnit + MySQL)
   ├─ Frontend Lint (ESLint)  
   ├─ Frontend Tests (Vitest)
   └─ Frontend Build
   │
   ▼ CI Success?
   │
GitHub Actions: Deploy Staging
   │
   ├─ Runner (192.168.1.5)
   │  │
   │  ├─ SSH → Staging (192.168.1.6)
   │  ├─ Clone repo
   │  ├─ Install deps
   │  ├─ Build assets
   │  ├─ Migrations
   │  ├─ Optimize
   │  └─ Atomic symlink
   │
   ▼
Health Checks
   ├─ /api/health
   └─ Verify version
   │
   ▼
✅ Deployment Complete
```

## Siguiente: Production

Una vez staging funcione bien, crear environment `production`:
- Mismo proceso pero con secrets de production
- Requires manual approval
- Deploy desde rama `main`

---

**¿Listo para deployment?**
✅ SSH configurado  
✅ GitHub Secrets agregados  
✅ Rama staging existe  
✅ Push código  → Automático! 🚀
