# ⚡ Guía de Inicio Rápido - Despliegue CI/CD

Configuración CI/CD completa y profesional para Sistema de Ventas usando GitHub Actions.

## 🎯 Qué Obtendrás

✅ **Build Único, Múltiples Ambientes**
- Compilar una vez (compilar dependencias, assets)
- Desplegar a staging (automático en cada merge)
- Desplegar a producción (aprobación manual)

✅ **Despliegues Sin Downtime**
- Cambios atómicos de symlink
- Capacidad de rollback instantáneo
- Modo mantenimiento durante despliegue

✅ **Prácticas Profesionales**
- Backups de base de datos antes del despliegue
- Health checks después del despliegue
- Audit logging comprehensivo
- Seguimiento de versión en logs
- Rollback automático en fallo

✅ **Seguridad**
- Autenticación basada en clave SSH
- Reglas de protección de Ambiente GitHub
- Producción requiere aprobación manual
- Sin secretos en repositorio
- Sin secretos en logs

---

## 🚀 Configuración Inicial (15 minutos)

### Paso 1: Crear Clave SSH de Despliegue

```bash
# Generar par de claves
ssh-keygen -t ed25519 -f ~/.ssh/github_deploy -N "" -C "github-actions"

# Esto crea:
# ~/.ssh/github_deploy (clave privada)
# ~/.ssh/github_deploy.pub (clave pública)
```

### Paso 2: Agregar Clave a Servidores

```bash
# Staging
ssh-copy-id -i ~/.ssh/github_deploy.pub deploy@staging.example.com

# Producción  
ssh-copy-id -i ~/.ssh/github_deploy.pub deploy@prod.example.com

# Verificar
ssh -i ~/.ssh/github_deploy deploy@staging.example.com
# Debe funcionar sin contraseña
```

### Paso 3: Crear Ambientes de GitHub

**Configuración → Ambientes → Nuevo ambiente**

Crea dos: **staging** y **production**

### Paso 4: Agregar Secretos Staging

**Configuración → Ambientes → staging → Agregar secreto**

```
STAGING_HOST = staging.example.com
STAGING_USER = deploy
STAGING_SSH_KEY = [contenido de ~/.ssh/github_deploy]
STAGING_SSH_PORT = 22
STAGING_PATH = /var/www/sistema-ventas
STAGING_URL = https://staging.example.com
```

### Paso 5: Agregar Secretos Producción

Igual a staging pero con prefijo PROD_ y URLs de producción.

**IMPORTANTE:** Para producción, también:
- Configuración → Ambientes → production
- Haz clic en "Editar" 
- Marca: "Revisores requeridos"
- Agrega miembros del equipo que puedan aprobar despliegues a producción

### Paso 6: Preparar Servidores

```bash
# SSH a staging Y producción servidores
ssh deploy@staging.example.com

# Crear estructura de directorios
mkdir -p /var/www/sistema-ventas/{releases,shared}

# Copiar archivo .env
cp .env.example /var/www/sistema-ventas/shared/.env

# Editar para tu entorno
nano /var/www/sistema-ventas/shared/.env

# Establecer permisos
chmod 775 /var/www/sistema-ventas/shared
chmod 644 /var/www/sistema-ventas/shared/.env

# Repetir para servidor producción
```

### Paso 7: Verificar Endpoint Health Check

La ruta health check debe estar en `routes/api.php`:

```php
Route::get('/health', HealthController::class);
```

Si no está, agrégala:
```php
// routes/api.php
Route::get('/health', \App\Http\Controllers\HealthController::class);
```

### Paso 8: Primer Despliegue

```bash
# Hacer push a rama main
git push origin main

# Ver GitHub Actions → pestaña Actions
# Verás:
# 1. Build & Release (crea artifact)
# 2. Deploy a Staging (automático)
# 3. Deploy a Producción (manual - desencadena notificación de aprobación)

# Para despliegue a producción:
# 1. Ir a Actions → Workflow Despliegue a Producción
# 2. Haz clic en "Revisar despliegues"
# 3. Selecciona ambiente: production
# 4. Aprueba despliegue
```

---

## 📊 Uso Diario

### Desplegar a Staging (Automático)

```bash
# Solo haz push a main o develop
git commit -m "feat: nueva funcionalidad"
git push origin main

# Automáticamente:
# 1. Construye aplicación
# 2. Crea GitHub Release
# 3. Despliega a staging
# 4. Health checks
# 5. Listo para producción

# Ver progreso: pestaña GitHub Actions
```

### Desplegar a Producción (Aprobación Manual)

```bash
# Opción 1: Automático después de staging (requiere aprobación)
# - Espera a que despliegue a staging se complete
# - Ir a: Actions → Deploy to Production
# - Haz clic en "Review deployments"
# - Aprueba

# Opción 2: Activación manual
# - Actions → Deploy to Production
# - Haz clic en "Run workflow"
# - Selecciona release tag (ej. v1.0.0-20260125-143022)
# - Aprueba el despliegue pendiente
```

### Verificar Estado de Despliegue

```bash
# Pestaña GitHub Actions
Actions → Haz clic en workflow → Ver progreso

# O SSH al servidor
ssh deploy@prod.example.com
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Verificar salud
curl https://app.example.com/api/health | jq
```

---

## 🔧 Solución de Problemas

### "SSH connection refused"

```bash
# Verificar clave está autorizada en servidor
ssh -i ~/.ssh/github_deploy deploy@staging.example.com

# Si falla, re-agregar clave
ssh-copy-id -f -i ~/.ssh/github_deploy.pub deploy@staging.example.com
```

### "Health check failed"

```bash
# SSH al servidor
ssh deploy@prod.example.com

# Verificar logs de aplicación
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log | grep -E "ERROR|Exception"

# Verificar conexión a base de datos
curl -v https://prod.example.com/api/health

# Verificar symlink actual apunta a último despliegue
ls -l /var/www/sistema-ventas/current
```

### "Espacio en disco insuficiente"

```bash
# Limpiar despliegues antiguos
ssh deploy@prod.example.com
cd /var/www/sistema-ventas/releases
du -sh *  # Mostrar tamaños
ls -t | tail -n +4 | xargs rm -rf  # Mantener últimos 3
```

### "Despliegue atascado en modo mantenimiento"

```bash
# Eliminar archivo de mantenimiento
ssh deploy@prod.example.com
rm -f /var/www/sistema-ventas/current/storage/framework/down

# Recargar web server
sudo systemctl reload nginx
sudo systemctl reload php8.2-fpm
```

---

## 📝 Archivos Importantes

**Workflows:**
- `.github/workflows/build-release.yml` - Construye & crea release
- `.github/workflows/deploy-staging.yml` - Desplegar a staging
- `.github/workflows/deploy-production.yml` - Desplegar a producción

**Documentación:**
- `GUIA_SETUP_GITHUB.md` - Guía completa de configuración con todos los detalles
- `ARQUITECTURA_CICD.md` - Arquitectura del pipeline & explicación
- `deploy.sh` - Script de despliegue fallback (si Actions no está disponible)

**Código de Aplicación:**
- `app/Services/AuditLogger.php` - Logging con seguimiento de versión
- `app/Http/Controllers/HealthController.php` - Endpoint health check
- `routes/api.php` - Rutas API (incluye health check)

---

## 🔐 Recordatorios de Seguridad

- ✅ Nunca hace commits de archivos `.env`
- ✅ Claves SSH almacenadas solo en Secretos de GitHub
- ✅ Producción requiere aprobación humana
- ✅ Backups de base de datos antes de cada despliegue prod
- ✅ Rollback automático en fallo de despliegue
- ✅ Seguimiento de versión en todos los logs

---

## 📊 Comandos Comunes

### Monitorear Despliegue

```bash
# SSH al servidor
ssh deploy@prod.example.com

# Ver información de despliegue más reciente
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Ver últimas 20 líneas de logs
tail -20 /var/www/sistema-ventas/current/storage/logs/laravel.log

# Verificar estado de salud
curl https://app.example.com/api/health | jq

# Ver despliegues disponibles
ls -lt /var/www/sistema-ventas/releases | head -5

# Verificar qué se está ejecutando ahora
readlink /var/www/sistema-ventas/current
```

### Rollback Manual

```bash
# SSH al servidor
ssh deploy@prod.example.com

# Obtener despliegue anterior de metadata
PREVIOUS=$(cat /var/www/sistema-ventas/shared/.deployment.json | jq -r '.previous_release')

# Cambiar symlink
ln -sfn "$PREVIOUS" /var/www/sistema-ventas/current

# Recargar web server
sudo systemctl reload nginx php8.2-fpm

# Verificar
curl https://app.example.com/api/health
```

### Restauración de Base de Datos

```bash
# Encontrar backup
ssh deploy@prod.example.com
ls /var/www/sistema-ventas/shared/backups/

# Restaurar (ejemplo: MySQL)
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260125-143022.sql.gz | \
  mysql -h localhost -u user -p database_name
```

---

## 📚 Más Información

Para detalles completos, ver:
- **[GUIA_SETUP_GITHUB.md](./GUIA_SETUP_GITHUB.md)** - Guía de configuración completa
- **[ARQUITECTURA_CICD.md](./ARQUITECTURA_CICD.md)** - Detalles de arquitectura del pipeline

---

## ✅ Lista de Verificación

- [ ] Claves SSH generadas y autorizadas en servidores
- [ ] Ambientes de GitHub creados (staging, production)
- [ ] Todos los secretos agregados a Ambientes de GitHub
- [ ] Directorios del servidor creados (/releases, /shared, /backups)
- [ ] Archivo .env en /shared en ambos servidores
- [ ] Nginx configurado con symlink a /current
- [ ] PHP-FPM configurado correctamente
- [ ] Symlink inicial creado: `/current → /releases/initial`
- [ ] Endpoint health check funcionando (`/api/health`)
- [ ] Migraciones de base de datos al día
- [ ] Primer despliegue exitoso
- [ ] Health checks pasando
- [ ] Aplicación accesible en ambas URLs

---

## 🎉 ¡Listo!

Tu pipeline CI/CD está ahora completamente operacional:

1. **Push a main/develop** → Build & Release
2. **Despliegue automático a staging** → Desplegar & Health checks
3. **Despliegue manual a producción** → Aprobación requerida
4. **Rollback instantáneo** → En cualquier fallo

**¿Preguntas?** Revisa las guías detalladas arriba o consulta los logs del workflow en GitHub Actions.

---

**Creado:** 2026-01-25  
**Versión:** 1.0.0  
**Estado:** Listo para Producción ✅
