# Guía de Deployment a Staging

## Descripción General

Este documento describe el proceso completo de deployment a staging usando GitHub Actions con self-hosted runners.

## Arquitectura

```
┌─────────────────┐        ┌──────────────────┐       ┌─────────────────┐
│   Developer     │        │  GitHub Actions  │       │ Self-Hosted     │
│   Push Code     │───────▶│   Staging CI     │       │ Runner          │
│ (staging branch)│        │   (Quality Gates)│       │ (192.168.1.5)   │
└─────────────────┘        └──────────────────┘       └─────────────────┘
                                    │                           │
                                    │ CI Success?               │
                                    ▼                           ▼
                           ┌──────────────────┐       ┌─────────────────┐
                           │  GitHub Actions  │       │  Staging Server │
                           │  Deploy Staging  │──SSH──▶│  (192.168.1.6)  │
                           └──────────────────┘       └─────────────────┘
                                    │
                                    ▼
                           ┌──────────────────┐
                           │  Health Checks   │
                           │  Verification    │
                           └──────────────────┘
```

## Pipeline de CI/CD

### 1. Continuous Integration (CI)

**Trigger**: Push o Pull Request a rama `staging`

**Workflow**: `.github/workflows/staging-ci.yml`

**Quality Gates**:
- ✅ Backend Lint (Laravel Pint)
- ✅ Backend Static Analysis (PHPStan)
- ✅ Backend Tests (PHPUnit con MySQL)
- ✅ Frontend Lint (ESLint)
- ✅ Frontend Tests (Vitest)
- ✅ Frontend Build (Vite)

### 2. Continuous Deployment (CD)

**Trigger**: Push a rama `staging` (solo si CI pasó)

**Workflow**: `.github/workflows/deploy-staging.yml`

**Proceso**:

1. **Verify CI Status** (runs-on: ubuntu-latest)
   - Verifica que el workflow de CI haya pasado para este commit
   - Opción de forzar deployment con `force_deploy`

2. **Deploy** (runs-on: self-hosted)
   - Genera versión con timestamp (ej: `v1.0.0-20260125-223000`)
   - Conexión SSH al servidor staging (192.168.1.6)
   - Clone del repositorio (rama staging)
   - Instalación de dependencias (Composer + NPM)
   - Build de assets frontend
   - Link de recursos compartidos (.env, storage)
   - Actualización de `APP_VERSION` en .env
   - Ejecución de migraciones de BD
   - Optimización (cache config, routes, views)
   - Switch atómico del symlink
   - Guardado de metadata de deployment
   - Limpieza de releases antiguos (mantiene últimas 5)
   - Reload de servicios (PHP-FPM, Nginx)

3. **Health Checks** (runs-on: ubuntu-latest)
   - Wait para startup de aplicación
   - Health check en `/api/health`
   - Validación de versión deployed
   - Verificación de estado de BD y servicios

## Configuración Requerida

### GitHub Environments

Crear environment `staging` en GitHub:

**Settings → Environments → New environment → "staging"**

**Environment Secrets**:

```bash
STAGING_HOST=192.168.1.6
STAGING_USER=deploy
STAGING_SSH_KEY=<SSH_PRIVATE_KEY_COMPLETA>
STAGING_SSH_PORT=22
STAGING_PATH=/var/www/sistema-ventas
STAGING_URL=http://192.168.1.6
STAGING_DB_HOST=localhost
STAGING_DB_PORT=3306
STAGING_DB_NAME=sistema_ventas_staging
STAGING_DB_USER=staging_user
STAGING_DB_PASSWORD=<PASSWORD_SEGURO>
```

### Self-Hosted Runner

El runner debe:

1. Estar registrado en GitHub como `self-hosted`
2. Tener acceso SSH al servidor staging sin password
3. Tener instalado: git, gh CLI, curl, jq

**Ver**: `docs/SSH_SETUP_GUIDE.md` para configuración SSH completa.

### Servidor Staging

Estructura de directorios:

```
/var/www/sistema-ventas/
├── releases/
│   ├── 20260125-220000/
│   ├── 20260125-221500/
│   └── 20260125-223000/  ← Release actual
├── shared/
│   ├── .env              ← Configuración persistente
│   ├── storage/          ← Storage persistente
│   │   ├── app/
│   │   ├── framework/
│   │   └── logs/
│   ├── .deployment.json  ← Metadata del deployment
│   └── backups/          ← Backups (opcional)
└── current → releases/20260125-223000/  ← Symlink atómico
```

**Usuario**: `ariel`
**Permisos sudo**: Reload de Nginx y PHP-FPM (NOPASSWD)

## Proceso de Deployment

### Deployment Automático

1. Hacer cambios en código
2. Commit y push a rama `staging`:
   ```bash
   git checkout staging
   git add .
   git commit -m "feat: nueva funcionalidad"
   git push origin staging
   ```
3. GitHub Actions ejecutará automáticamente:
   - Staging CI (quality gates)
   - Deploy Staging (si CI pasa)
4. Verificar en GitHub Actions → Actions → Deploy to Staging
5. Acceder a staging URL y verificar deployment

### Deployment Manual

Desde GitHub:

**Actions → Deploy to Staging → Run workflow**

Opciones:
- `force_deploy`: Forzar deployment sin verificar CI

### Rollback

Si el deployment falla o hay problemas:

#### Opción 1: Rollback Automático desde Servidor

```bash
ssh deploy@192.168.1.6
cd /var/www/sistema-ventas
./scripts/deploy/rollback-staging.sh
```

Esto hará rollback automático a la release anterior.

#### Opción 2: Rollback a Release Específica

```bash
ssh deploy@192.168.1.6
cd /var/www/sistema-ventas
./scripts/deploy/rollback-staging.sh 20260125-220000
```

#### Opción 3: Rollback Manual

```bash
ssh deploy@192.168.1.6
cd /var/www/sistema-ventas
ln -sfn releases/20260125-220000 current
sudo systemctl reload php8.2-fpm nginx
```

## Observabilidad y Logs

### Logs de Aplicación

Los logs incluyen automáticamente:
- `version`: Versión deployed actual
- `environment`: `staging`
- `user_id`: ID del usuario autenticado (o "guest")
- `request_id`: ID único por request
- `ip`: IP del cliente
- `url`: URL del request
- `method`: Método HTTP

**Ubicación**: `/var/www/sistema-ventas/shared/storage/logs/laravel.log`

**Ejemplo de log entry**:

```json
{
  "message": "User created purchase order",
  "context": {
    "version": "v1.0.0-20260125-223000",
    "environment": "staging",
    "user_id": 42,
    "request_id": "req_65b2c3d4e5f67",
    "ip": "192.168.1.100",
    "url": "https://staging.example.com/api/v1/compras",
    "method": "POST",
    "purchase_id": 123,
    "total": 1500.50
  },
  "level": "info",
  "datetime": "2026-01-25T22:30:00+00:00"
}
```

### Ver Logs

```bash
# Logs en tiempo real
ssh deploy@192.168.1.6
tail -f /var/www/sistema-ventas/shared/storage/logs/laravel.log

# Últimas 100 líneas
tail -n 100 /var/www/sistema-ventas/shared/storage/logs/laravel.log

# Filtrar por user_id
grep '"user_id":42' /var/www/sistema-ventas/shared/storage/logs/laravel.log | tail
```

### Metadata de Deployment

Ver versión y metadata actual:

```bash
ssh deploy@192.168.1.6
cat /var/www/sistema-ventas/shared/.deployment.json
```

Ejemplo:

```json
{
  "version": "v1.0.0-20260125-223000",
  "deployed_at": "2026-01-25T22:30:00-04:00",
  "deployed_by": "arielben",
  "workflow_run_id": "12345678",
  "commit": "abc123def456",
  "branch": "staging",
  "environment": "staging"
}
```

### Health Check Endpoint

**URL**: `http://192.168.1.6/api/health`

**Response**:

```json
{
  "status": "ok",
  "timestamp": "2026-01-25T22:30:00+00:00",
  "app": {
    "name": "Sistema Ventas",
    "env": "staging",
    "debug": false,
    "version": "v1.0.0-20260125-223000"
  },
  "db": {
    "ok": true,
    "latency_ms": 5,
    "driver": "mysql"
  },
  "cache": {
    "ok": true,
    "driver": "file"
  },
  "storage": {
    "ok": true,
    "path": "/var/www/sistema-ventas/current/storage",
    "writable": true
  },
  "queue": {
    "ok": true,
    "driver": "database"
  }
}
```

## Troubleshooting

### Deployment Falla en "Verify CI Status"

**Problema**: CI no ha corrido o falló

**Solución**:
1. Ir a Actions → Staging CI Pipeline y ver por qué falló
2. Corregir problemas y push de nuevo
3. O usar `force_deploy: true` en workflow_dispatch (solo en emergencias)

### SSH Connection Failed

**Problema**: Runner no puede conectar a servidor staging

**Solución**:
1. Verificar que servidor staging (192.168.1.6) esté accesible
2. Verificar `STAGING_SSH_KEY` en GitHub Secrets
3. Probar SSH manualmente desde runner:
   ```bash
   ssh deploy@192.168.1.6 "echo 'SSH OK'"
   ```

### Health Check Failed

**Problema**: Health endpoint no responde o retorna error

**Solución**:
1. SSH al servidor y verificar logs:
   ```bash
   tail -f /var/www/sistema-ventas/shared/storage/logs/laravel.log
   ```
2. Verificar que Nginx esté corriendo:
   ```bash
   sudo systemctl status nginx
   ```
3. Verificar que PHP-FPM esté corriendo:
   ```bash
   sudo systemctl status php8.2-fpm
   ```
4. Verificar permisos de archivos:
   ```bash
   ls -la /var/www/sistema-ventas/current
   ```

### Database Migration Failed

**Problema**: Migraciones fallan durante deployment

**Solución**:
1. Verificar conexión a base de datos en `.env`
2. Verificar que base de datos existe:
   ```bash
   mysql -u staging_user -p sistema_ventas_staging -e "SHOW TABLES;"
   ```
3. Hacer rollback y corregir migraciones:
   ```bash
   ./scripts/deploy/rollback-staging.sh
   ```

### Previous Release Not Cleaned Up

**Problema**: Muchos releases acumulados, sin espacio en disco

**Solución**:
```bash
ssh deploy@192.168.1.6
cd /var/www/sistema-ventas/releases
ls -dt */ | tail -n +6 | xargs rm -rf
```

## Comandos Útiles

### Ver Release Actual

```bash
ssh deploy@192.168.1.6
readlink -f /var/www/sistema-ventas/current
```

### Ver Versión de Aplicación

```bash
curl http://192.168.1.6/api/health | jq '.app.version'
```

### Verificar Permisos de Storage

```bash
ssh deploy@192.168.1.6
ls -la /var/www/sistema-ventas/shared/storage
```

### Limpiar Caches

```bash
ssh deploy@192.168.1.6
cd /var/www/sistema-ventas/current
php artisan optimize:clear
```

## Seguridad

### Secrets

- ✅ Todos los secrets están en GitHub Environments (encrypted)
- ✅ Nunca hacer commit de `.env` al repositorio
- ✅ SSH keys solo en GitHub Secrets y servidor
- ✅ Logs no exponen secrets (sanitizados automáticamente)

### Network

- ✅ Runner y servidor staging en red privada (192.168.1.x)
- ✅ Self-hosted runner NO ejecuta workflows de forks públicos
- ✅ SSH con key authentication (no passwords)

### Database

- ✅ Usuario de staging con permisos limitados
- ✅ Backups antes de migraciones (opcional, implementar según necesidad)
- ✅ Migraciones en transactions cuando sea posible

## Referencias

- [SSH Setup Guide](./SSH_SETUP_GUIDE.md)
- [GitHubActions Self-Hosted Runners](https://docs.github.com/en/actions/hosting-your-own-runners)
- [Laravel Deployment Best Practices](https://laravel.com/docs/deployment)

---

**Última actualización**: 2026-01-25
**Versión**: 1.0
