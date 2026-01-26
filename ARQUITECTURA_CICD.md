# 🚀 Documentación de Arquitectura del Pipeline CI/CD

Guía completa de la arquitectura del pipeline CI/CD de Sistema de Ventas con GitHub Actions.

## 📊 Arquitectura del Pipeline

```
┌─────────────────────────────────────────────────────────────────┐
│                    PUSH DEL DESARROLLADOR                        │
│                   (rama main o develop)                          │
└────────────────────────┬────────────────────────────────────────┘
                         │
                         ▼
        ┌─────────────────────────────────────────┐
        │    Workflow Build & Release              │
        │  (.github/workflows/build-release.yml)  │
        └────────────┬────────────────────────────┘
                     │
        ┌────────────┴────────────┐
        │  Quality Gates Pre-Build │
        │  - Pint (Formateo)      │
        │  - PHPStan (Análisis)   │
        │  - ESLint (JS)          │
        └────────────┬────────────┘
                     │
        ┌────────────▼────────────┐
        │   Construir Aplicación  │
        │  - Instalar deps        │
        │  - Build frontend (Vite)│
        │  - Cache optimization   │
        └────────────┬────────────┘
                     │
        ┌────────────▼────────────┐
        │ Crear GitHub Release    │
        │  - Artifact (.tar.gz)   │
        │  - Checksum (.sha256)   │
        │  - Metadata (.meta.json)│
        └────────────┬────────────┘
                     │
        ┌────────────▼───────────────────┐
        │  Desplegar a Staging (Auto)     │
        │  (workflow_run trigger)         │
        └────────┬──────────────────┬─────┘
                 │                  │
    ┌────────────▼──────┐  ┌────────▼─────────┐
    │ Conexión SSH      │  │ Descargar        │
    │ Checks pre-deploy │  │ Artifact         │
    └────────────┬──────┘  │ Verificar integ. │
                 │          └────────┬─────────┘
                 │                   │
        ┌────────▼───────────────────▼──┐
        │ Extraer & Desplegar             │
        │ - Ejecutar migraciones          │
        │ - Limpiar caches                │
        │ - Switch atómico de symlink     │
        │ - Cleanup despliegues antiguos  │
        └────────┬───────────────────────┘
                 │
        ┌────────▼──────────────┐
        │ Health Checks         │
        │ (3 reintentos, 5s)    │
        │ /api/health → 200 OK  │
        └────────┬──────────────┘
                 │
        ┌────────▼────────────────────────┐
        │ Despliegue Exitoso               │
        │ Listo para Producción            │
        └────────┬─────────────────────────┘
                 │
        ┌────────▼──────────────────────────┐
        │ Desplegar a Producción (Manual)    │
        │ (requiere aprobación de ambiente)  │
        │ (workflow_dispatch o auto-ready)  │
        └────────┬───────────────────────────┘
                 │
        ┌────────▼──────────────────┐
        │ Despliegue a Producción   │
        │ - Modo mantenimiento ON   │
        │ - Backup de BD            │
        │ - Ejecutar migraciones    │
        │ - Switch atómico symlink  │
        │ - Modo mantenimiento OFF  │
        └────────┬──────────────────┘
                 │
        ┌────────▼──────────────────┐
        │ Health Checks             │
        │ (5 reintentos, 10s)       │
        │ /api/health → 200 OK      │
        └────────┬──────────────────┘
                 │
        ┌────────▼──────────────┐
        │ ✅ Producción en Vivo  │
        │ 📊 Logs & Metadata     │
        └───────────────────────┘
```

---

## 🔄 Resumen de Workflows

### 1️⃣ Build & Release (`build-release.yml`)

**Desencadenadores:**
- Push a `main` o `develop`
- Activación manual workflow dispatch

**¿Qué hace?**
1. Ejecuta quality gates (Pint, PHPStan, ESLint)
2. Construye aplicación una sola vez
3. Crea artifact tar.gz con todo el código
4. Genera checksum para verificación de integridad
5. Crea GitHub Release
6. Almacena artifacts 30 días

**Archivos clave:**
- Crea: `.tar.gz`, `.sha256`, `.meta.json`
- Excluye: carpeta .git, node_modules, archivos de tests

**Duración:** ~8-10 minutos

---

### 2️⃣ Desplegar a Staging (`deploy-staging.yml`)

**Desencadenadores:**
- Automático después de `build-release.yml` exitoso en main/develop
- Manual `workflow_dispatch` con release tag

**¿Qué hace?**
1. Verifica preparedness servidor staging (espacio disco, directorios)
2. Descarga artifact de GitHub releases
3. Verifica integridad checksum
4. Extrae a nuevo directorio `/releases/{timestamp}/`
5. Enlaza recursos compartidos (`.env`, `storage`)
6. Limpia caches de aplicación
7. Ejecuta migraciones BD con `--force`
8. **Switch atómico de symlink**: `/current → /releases/{timestamp}/`
9. Recarga web server (Nginx + PHP-FPM)
10. Health checks con 3 reintentos
11. Limpia despliegues antiguos (mantiene últimos 5)

**Comandos SSH usados:**
- `mkdir`, `tar`, `ln -sfn` (switch atómico)
- `php artisan migrate --force`
- `sudo systemctl reload`

**Health Check:**
- Endpoint: `/api/health`
- Esperado: HTTP 200
- Timeout: 30 segundos
- Reintentos: 3 (cada 5 segundos)

**Duración:** ~5-7 minutos

**En Fallo:**
- Symlink anterior no se cambia
- Servidor continúa ejecutando versión anterior
- Investigación manual requerida

---

### 3️⃣ Desplegar a Producción (`deploy-production.yml`)

**Desencadenadores:**
- Manual `workflow_dispatch` con release tag
- O automático después despliegue staging (requiere aprobación)

**Requiere:**
- ✅ Aprobación manual vía GitHub Environment
- ✅ Reconocimiento de revisor asignado

**¿Qué hace?**
1. Verifica despliegue a staging fue exitoso
2. Obtiene release tag de input o último release
3. **MODO MANTENIMIENTO ON** (maneja requests en vuelo)
4. Descarga y verifica artifact
5. Checks pre-deploy (espacio disco, directorios)
6. Extrae a nuevo directorio `/releases/{timestamp}/`
7. **Crea backup de base de datos** antes de migraciones
8. Ejecuta migraciones con `--force`
9. **Switch atómico de symlink**
10. Guarda metadata despliegue (quién, cuándo, versión, backup)
11. **MODO MANTENIMIENTO OFF**
12. Health checks con 5 reintentos
13. **Rollback automático en fallo**
14. Limpia despliegues antiguos (mantiene últimos 3)

**Health Check (Producción):**
- Endpoint: `/api/health`
- Esperado: HTTP 200
- Timeout: 60 segundos
- Reintentos: 5 (cada 10 segundos)

**Backup de Base de Datos:**
- Ruta: `/shared/backups/pre-{timestamp}.sql.gz`
- Usado para restauración manual si es necesario
- Soporta MySQL y PostgreSQL

**En Fallo:**
- Rollback automático a despliegue anterior
- Symlink se cambia de vuelta
- Aplicación se restaura a versión anterior
- **SIN intervención manual necesaria**

**Duración:** ~10-12 minutos

---

## 🔐 Configuración de Ambientes

### Secretos de GitHub

Todos los secretos almacenados en configuración del Ambiente de GitHub, no en repositorio.

**Ambos Ambientes:**
```
SSH_HOST
SSH_USER  
SSH_KEY (contenido clave privada)
SSH_PORT
DEPLOY_PATH
URL (para health checks)
```

**Ejemplo:**
```bash
STAGING_HOST = staging.example.com
STAGING_USER = deploy
STAGING_SSH_KEY = -----BEGIN OPENSSH PRIVATE KEY-----
                  ... contenido clave ...
                  -----END OPENSSH PRIVATE KEY-----
STAGING_SSH_PORT = 22
STAGING_PATH = /var/www/sistema-ventas
STAGING_URL = https://staging.example.com
```

---

## 📁 Estructura de Directorios de Despliegue

Después del despliegue, el servidor tiene:

```
/var/www/sistema-ventas/
├── current/ → (symlink al latest release)
├── releases/
│   ├── 20260125-143022/  ← Más reciente
│   │   ├── app/
│   │   ├── bootstrap/
│   │   ├── config/
│   │   ├── database/
│   │   ├── public/
│   │   ├── resources/
│   │   ├── routes/
│   │   ├── vendor/
│   │   ├── storage/ → (symlink a shared/storage)
│   │   ├── .env → (symlink a shared/.env)
│   │   └── artisan
│   ├── 20260124-120000/
│   └── 20260123-100000/
└── shared/
    ├── .env  (configuración)
    ├── .env.example
    ├── .deployment.json (metadata del último deploy)
    ├── .previous_release (ruta para rollback)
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

## 🔐 Switch Atómico de Symlink

La clave para despliegues sin downtime:

```bash
# ANTIGUO (no-atómico):
rm /var/www/current
ln -s /var/www/releases/nuevo_release /var/www/current
# ❌ Ventana de downtime: rm completa antes que ln completa

# NUEVO (atómico):
ln -sfn /var/www/releases/nuevo_release /var/www/current
# ✅ Operación atómica: symlink se cambia instantáneamente
```

La flag `-f` fuerza overwrite, `-n` trata symlink como target.

---

## 📊 Metadata de Despliegue

Cada despliegue guarda metadata en `shared/.deployment.json`:

```json
{
  "release": "v1.0.0-20260125-143022",
  "deployed_at": "2026-01-25T14:30:22+00:00",
  "deployed_by": "username-github",
  "workflow_run_id": "12345678901",
  "commit": "abc123def456...",
  "branch": "main",
  "backup": "pre-20260125-143022.sql.gz",
  "previous_release": "/var/www/sistema-ventas/releases/20260124-120000"
}
```

**Usado por:**
- Audit logging (seguimiento de versión)
- Health checks (muestra versión actual)
- Procedimientos rollback
- Rastreo de responsabilidad

---

## 🏥 Endpoint Health Check

Ubicado en `/api/health`, retorna:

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

**HTTP 200:** Todos los sistemas saludables  
**HTTP 503:** Sistema degradado/no saludable

---

## 🔄 Escenarios de Rollback

### Rollback Automático (Producción)

Desencadenado por:
- Fallo health check después despliegue
- Fallo migración
- Cualquier error durante pasos despliegue

**Proceso:**
1. Detecta fallo
2. Lee `.previous_release` de directorio shared
3. Cambia symlink: `ln -sfn /release/anterior /current`
4. Recarga web server
5. Registra evento rollback

**Resultado:** Aplicación revierte instantáneamente a versión anterior

### Rollback Manual

```bash
# 1. SSH al servidor
ssh deploy@prod.example.com

# 2. Listar despliegues disponibles
cd /var/www/sistema-ventas/releases
ls -lt  # Muestra releases, más reciente primero

# 3. Verificar cuál estaba ejecutando antes
cat /var/www/sistema-ventas/shared/.deployment.json

# 4. Cambiar a anterior (ej. 20260124-120000)
ln -sfn /var/www/sistema-ventas/releases/20260124-120000 /var/www/sistema-ventas/current

# 5. Recargar web server
sudo systemctl reload nginx
sudo systemctl reload php8.2-fpm

# 6. Verificar
curl https://app.example.com/api/health
```

### Rollback de Base de Datos

```bash
# 1. Encontrar archivo backup
ls /var/www/sistema-ventas/shared/backups/

# 2. Restaurar (MySQL)
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260125-143022.sql.gz | \
  mysql -h localhost -u user -p database_name

# 3. Verificar
# Probar funcionalidad de aplicación
```

---

## 📝 Audit Logging

Todas las operaciones registradas con contexto:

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

Registrado a: `/var/www/sistema-ventas/current/storage/logs/laravel.log`

---

## 🚨 Problemas Comunes & Soluciones

### Problema: "Artifact no encontrado"

**Causa:** Descarga de GitHub Release falló  
**Solución:**
1. Verificar release existe en GitHub
2. Verificar nombre de artifact coincide
3. Verificar GitHub token en secretos

### Problema: "Health check failed después del despliegue"

**Causa:** Aplicación no arranca, problema BD, o conectividad  
**Solución:**
1. Verificar logs de aplicación: `tail -f storage/logs/laravel.log`
2. Verificar conexión BD en `.env`
3. Verificar migraciones corrieron: `php artisan migrate:status`
4. Rollback manual si es necesario

### Problema: "Espacio en disco insuficiente"

**Causa:** Despliegues antiguos y backups usan espacio  
**Solución:**
```bash
# Limpieza manual
cd /var/www/sistema-ventas/releases
du -sh *  # Mostrar tamaños
ls -t | tail -n +4 | xargs rm -rf  # Mantener últimos 3
```

### Problema: "SSH connection refused"

**Causa:** Clave SSH no autorizada, puerto incorrecto, o firewall  
**Solución:**
```bash
# Probar SSH localmente
ssh -i github_deploy.pub deploy@prod.example.com

# Verificar clave en authorized_keys
cat ~/.ssh/authorized_keys | grep github

# Verificar puerto SSH
grep '^Port' /etc/ssh/sshd_config
```

---

## 📊 Comandos de Monitoreo

```bash
# Ver despliegue actual
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Verificar symlink actual
ls -l /var/www/sistema-ventas/current

# Ver despliegues recientes
ls -lt /var/www/sistema-ventas/releases | head -5

# Verificar salud de aplicación
curl https://app.example.com/api/health | jq

# Monitorear logs en tiempo real
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log | grep -E 'VENTA|COMPRA|ERROR'

# Verificar uso de disco
df -h /var/www/sistema-ventas
du -sh /var/www/sistema-ventas/releases
```

---

## 🔐 Mejores Prácticas de Seguridad

1. **Nunca commit secretos al repositorio**
   - Usa GitHub Environments exclusivamente
   - Rota claves SSH cada 90 días

2. **Producción requiere aprobación**
   - Agrega miembros del equipo como revisores requeridos
   - Registra todos los despliegues y aprobadores

3. **Backups de BD antes de cada despliegue a producción**
   - Prueba restauraciones periódicamente
   - Almacena en ubicación segura separada

4. **Health checks antes de ir en vivo**
   - Asegura que la aplicación funciona
   - Previene fallos silenciosos

5. **Despliegues atómicos y rollbacks**
   - Despliegues sin downtime
   - Capacidad de rollback instantáneo

---

## 📚 Referencias

- [Despliegue de Laravel](https://laravel.com/docs/11.x/deployment)
- [GitHub Actions](https://docs.github.com/en/actions)
- [Gestión de Claves SSH](https://man.openbsd.org/ssh-keygen)
- [Operaciones Atómicas](https://en.wikipedia.org/wiki/Atomicity_(database_systems))

---

**Última Actualización:** 2026-01-25  
**Versión:** 1.0.0
