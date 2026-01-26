# 🔐 Guía de Configuración de GitHub CI/CD

Instrucciones completas para configurar GitHub Actions, ambientes y secretos para Sistema de Ventas.

## 📋 Tabla de Contenidos

1. [Secretos del Repositorio](#secretos-del-repositorio)
2. [Ambientes de GitHub](#ambientes-de-github)
3. [Configuración de SSH](#configuración-de-ssh)
4. [Preparación del Servidor](#preparación-del-servidor)
5. [Resumen del Pipeline](#resumen-del-pipeline)
6. [Health Checks](#health-checks)
7. [Procedimientos de Rollback](#procedimientos-de-rollback)

---

## 🔐 Secretos del Repositorio

Los secretos de GitHub se configuran en **Configuración → Secretos y variables → Acciones → Secretos**.

### Secretos Globales (Requeridos)
```
GITHUB_TOKEN: (disponible automáticamente)
```

---

## 🌍 Ambientes de GitHub

Crea **dos ambientes** en tu repositorio de GitHub:
- **Configuración → Ambientes → Nuevo ambiente**

### 1️⃣ Ambiente Staging

**Nombre del ambiente:** `staging`

**Ramas de despliegue:**
- Disparo automático en: `main`, `develop`

**Secretos a agregar:**

| Secreto | Valor | Descripción |
|---------|-------|-------------|
| `STAGING_HOST` | `staging.example.com` | Nombre de host/IP del servidor staging |
| `STAGING_USER` | `deploy` | Usuario SSH para despliegue |
| `STAGING_SSH_KEY` | (clave privada) | Clave SSH privada para autenticación |
| `STAGING_SSH_PORT` | `22` | Puerto SSH (default: 22) |
| `STAGING_PATH` | `/var/www/sistema-ventas` | Ruta raíz de despliegue |
| `STAGING_URL` | `https://staging.example.com` | URL pública para health checks |

**Cómo generar clave SSH:**
```bash
# Generar par de claves SSH
ssh-keygen -t ed25519 -f deploy_key -C "github-actions" -N ""

# Copiar clave privada a GitHub (STAGING_SSH_KEY)
cat deploy_key

# Agregar clave pública a authorized_keys del servidor
cat deploy_key.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

---

### 2️⃣ Ambiente Producción

**Nombre del ambiente:** `production`

**Protección de despliegue:**
- ✅ **Habilitar "Revisores requeridos"**
- Agregar miembros del equipo o usuarios específicos como revisores
- Requerir aprobación antes de despliegue

**Secretos a agregar:**

| Secreto | Valor | Descripción |
|---------|-------|-------------|
| `PROD_HOST` | `prod.example.com` | Nombre de host/IP del servidor producción |
| `PROD_USER` | `deploy` | Usuario SSH para despliegue |
| `PROD_SSH_KEY` | (clave privada) | Clave SSH privada para autenticación |
| `PROD_SSH_PORT` | `22` | Puerto SSH (default: 22) |
| `PROD_PATH` | `/var/www/sistema-ventas` | Ruta raíz de despliegue |
| `PROD_URL` | `https://app.example.com` | URL pública para health checks |

---

## 🔑 Configuración de SSH

### Opción 1: Clave de Despliegue Única (Recomendada)

Genera una vez, úsala para staging y producción:

```bash
# Generar clave
ssh-keygen -t ed25519 -f github_deploy -C "github-actions" -N ""

# Guardar en Secretos de GitHub (ambos ambientes)
# STAGING_SSH_KEY = contenido de github_deploy
# PROD_SSH_KEY = contenido de github_deploy

# Agregar clave pública a ambos servidores
ssh-copy-id -i github_deploy.pub -p 22 deploy@staging.example.com
ssh-copy-id -i github_deploy.pub -p 22 deploy@prod.example.com
```

### Opción 2: Claves Separadas por Ambiente

```bash
# Clave Staging
ssh-keygen -t ed25519 -f staging_deploy -C "github-staging" -N ""
ssh-copy-id -i staging_deploy.pub deploy@staging.example.com

# Clave Producción
ssh-keygen -t ed25519 -f prod_deploy -C "github-production" -N ""
ssh-copy-id -i prod_deploy.pub deploy@prod.example.com
```

### Mejores Prácticas de Seguridad

1. **Nunca commits claves SSH al repositorio**
2. **Rota claves cada 90 días**
3. **Usa claves ed25519** (más seguras que RSA)
4. **Restringe permisos de claves en el servidor:**
   ```bash
   chmod 700 ~/.ssh
   chmod 600 ~/.ssh/authorized_keys
   ```
5. **Usa usuario deploy** (no root):
   ```bash
   sudo useradd -m -s /bin/bash deploy
   sudo usermod -aG www-data deploy
   ```

---

## 🖥️ Preparación del Servidor

### Prerrequisitos en Staging y Producción

```bash
# Actualizar sistema
sudo apt update && sudo apt upgrade -y

# Instalar dependencias
sudo apt install -y \
  php8.2-fpm php8.2-cli php8.2-mysql php8.2-pgsql \
  php8.2-mbstring php8.2-xml php8.2-zip php8.2-intl \
  mysql-client postgresql-client \
  nginx curl git
```

### Estructura de Directorios

Crea estructura base de directorios:

```bash
# Como usuario deploy
mkdir -p /var/www/sistema-ventas/{releases,shared}

# Recursos compartidos
mkdir -p /var/www/sistema-ventas/shared/{storage,backups}

# Archivo .env (copia desde desarrollo)
cp .env.example /var/www/sistema-ventas/shared/.env

# Establecer permisos
chmod 775 /var/www/sistema-ventas/shared/storage
chmod 644 /var/www/sistema-ventas/shared/.env
```

### Symlinks Iniciales

```bash
cd /var/www/sistema-ventas

# Crear symlink inicial (apuntará a primer despliegue)
ln -s releases/initial current

# Esto se actualiza de forma atómica en cada despliegue
```

### Configuración de Nginx

```nginx
# /etc/nginx/sites-available/sistema-ventas
server {
    listen 80;
    listen [::]:80;
    server_name staging.example.com;
    
    # Redirigir a HTTPS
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
    
    # Endpoint health check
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

Habilitar y recargar:
```bash
sudo ln -s /etc/nginx/sites-available/sistema-ventas /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

### Configuración de PHP-FPM

```ini
# /etc/php/8.2/fpm/pool.d/www.conf
[www]
user = www-data
group = www-data
listen = /run/php/php8.2-fpm.sock
listen.owner = www-data
listen.group = www-data

; Permitir que usuario deploy recargue PHP-FPM
; Agregar a sudoers: deploy ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.2-fpm
```

### Configuración de Sudoers

Permite que el usuario deploy ejecute comandos necesarios sin contraseña:

```bash
sudo visudo
# Agregar líneas:
deploy ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.2-fpm
deploy ALL=(ALL) NOPASSWD: /bin/systemctl reload nginx
deploy ALL=(ALL) NOPASSWD: /usr/bin/supervisorctl restart
deploy ALL=(ALL) NOPASSWD: /bin/chown
deploy ALL=(ALL) NOPASSWD: /bin/find
deploy ALL=(ALL) NOPASSWD: /bin/chmod
```

---

## 🔄 Resumen del Pipeline

### Desencadenadores de Workflow

```
Rama main/develop → Build & Release
                           ↓
                  Crear GitHub Release
                  (artifact + metadata)
                           ↓
                 ┌─────────┴─────────┐
                 ↓                   ↓
           Deploy a Staging   (disponible)
                 ↓
        Health Checks (3 intentos)
                 ↓
       Disponible para Despliegue a Producción
                (aprobación manual requerida)
```

### Proceso de Build

1. **Pre-build quality gates**
   - Laravel Pint (formateo)
   - PHPStan (análisis estático)
   - ESLint (linting frontend)

2. **Build & Release**
   - Compilación única (reutilizada para todos ambientes)
   - Crear artifact tar.gz con:
     - Código PHP (vendor incluido)
     - Assets JavaScript (compilados con Vite)
     - Archivos de configuración
     - Metadata de versión

3. **GitHub Release**
   - Tag: `v1.0.0-YYYYMMDD-HHMMSS`
   - Artifact: `sistema-ventas-{tag}.tar.gz`
   - Checksum: archivo `.sha256`
   - Metadata: `.meta.json`

### Despliegue a Staging

**Desencadenador:** Automático después de build exitoso
- Descarga artifact
- Verifica integridad (checksum)
- Extrae a `/releases/{timestamp}/`
- Enlaza recursos compartidos (`.env`, `storage`)
- Ejecuta migraciones
- Optimiza aplicación
- **Switch atómico de symlink**: `/current → /releases/{timestamp}/`
- Health checks con reintentos
- Limpia despliegues antiguos (mantiene últimos 5)

### Despliegue a Producción

**Desencadenador:** Manual (requiere aprobación de ambiente)
- Mismo pasos que staging
- Habilita modo mantenimiento antes de desplegar
- Crea backup de base de datos
- Health checks con más reintentos (5 en lugar de 3)
- Rollback automático en fallo
- Deshabilita modo mantenimiento en éxito
- Limpia despliegues antiguos (mantiene últimos 3 para producción)

---

## 🏥 Health Checks

### Endpoint Health Check

La aplicación debe tener un endpoint `/api/health` que retorne `200 OK`:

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

### Health Check Staging
- URL: `$STAGING_URL/api/health`
- Timeout: 30 segundos
- Reintentos: 3
- Intervalo: 5 segundos entre reintentos

### Health Check Producción
- URL: `$PROD_URL/api/health`
- Timeout: 60 segundos
- Reintentos: 5
- Intervalo: 10 segundos entre reintentos

---

## 🔙 Procedimientos de Rollback

### Rollback Automático (en fallo de despliegue)

El despliegue a producción automaticamente hace rollback si:
- Health checks fallan
- Migraciones fallan
- Cualquier paso falla durante el despliegue

Proceso:
1. Guarda ruta de despliegue anterior antes de desplegar
2. En fallo, cambia symlink de vuelta al despliegue anterior
3. Recarga web server
4. Registra rollback en metadata de despliegue

### Rollback Manual

```bash
# SSH al servidor
ssh deploy@prod.example.com

# Listar despliegues
cd /var/www/sistema-ventas/releases
ls -lt

# Cambiar al despliegue anterior
ln -sfn /var/www/sistema-ventas/releases/20260124-153022 /var/www/sistema-ventas/current

# Recargar web server
sudo systemctl reload nginx
sudo systemctl reload php8.2-fpm

# Verificar
curl https://app.example.com/api/health
```

### Restaurar desde Backup de Base de Datos

Se crean backups antes de cada despliegue a producción:

```bash
# Listar backups
ls -lt /var/www/sistema-ventas/shared/backups/

# Restaurar (ejemplo MySQL)
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260124-153022.sql.gz | \
  mysql -h DB_HOST -u DB_USER -p DB_NAME

# Para PostgreSQL
gunzip -c /var/www/sistema-ventas/shared/backups/pre-20260124-153022.sql.gz | \
  psql -h DB_HOST -U DB_USER DB_NAME
```

---

## 📊 Metadata de Despliegue

Cada despliegue guarda metadata en `/shared/.deployment.json`:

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

Úsalo para:
- Audit logging
- Seguimiento de despliegues
- Debugging
- Responsabilidad

---

## 🔍 Monitoreo y Logs

### Logs de GitHub Actions

Ver logs de despliegue en el repositorio:
- **Pestaña Actions** → Selecciona workflow → Haz clic en ejecución
- Muestra todos los pasos con timestamps
- Salida en tiempo real durante despliegue

### Logs de Aplicación del Servidor

```bash
# Logs de aplicación Laravel
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log

# Logs de acceso/error de Nginx
tail -f /var/log/nginx/access.log
tail -f /var/log/nginx/error.log

# Logs de PHP-FPM
tail -f /var/log/php8.2-fpm.log

# Metadata de despliegue
cat /var/www/sistema-ventas/shared/.deployment.json | jq
```

### Métricas Clave para Monitorear

1. **Duración del Despliegue**
   - Build: ~5-10 minutos
   - Despliegue Staging: ~5 minutos
   - Despliegue Prod: ~10 minutos

2. **Tasa de Éxito de Health Check**
   - Objetivo: 100%
   - Fallos indican problemas en la aplicación

3. **Espacio de Almacenamiento**
   - Crecimiento de directorio releases
   - Retención de backups

4. **Tiempo de Migración de BD**
   - Crítico en bases de datos grandes
   - Monitorea queries lentas

---

## 🚨 Solución de Problemas

### El Despliegue Falla: "SSH connection refused"

- **Verifica:** Nombre de host del servidor y puerto SSH
- **Verifica:** La clave SSH está agregada a authorized_keys
- **Verifica:** El firewall permite puerto SSH
- **Arreglar:** `ssh-copy-id -i key.pub deploy@host`

### El Despliegue Falla: "Espacio en disco insuficiente"

- **Staging requiere:** 2 GB libres
- **Producción requiere:** 3 GB libres
- **Arreglar:** Limpia despliegues antiguos o incrementa almacenamiento
  ```bash
  cd /var/www/sistema-ventas/releases
  ls -t | tail -n +4 | xargs rm -rf  # Mantiene últimos 3
  ```

### Health Check Falla

- **Verifica:** Endpoint `/api/health` existe
- **Verifica:** La aplicación realmente está ejecutándose
- **Verifica:** Conexión a base de datos funciona
- **Debug:** `curl -v https://staging.example.com/api/health`

### Las Migraciones de BD Fallan

- **Verifica:** Sintaxis de archivos de migración
- **Verifica:** Permisos de base de datos
- **Verifica:** Espacio en disco suficiente en base de datos
- **Rollback:** Automático (symlink se cambia de vuelta)

### Modo de Mantenimiento Atascado

```bash
# Elimina archivo de mantenimiento
rm -f /var/www/sistema-ventas/current/storage/framework/down

# O usa Artisan
/var/www/sistema-ventas/current/artisan up
```

---

## 📝 Lista de Verificación: Primer Despliegue

- [ ] Claves SSH generadas y agregadas a servidores
- [ ] Ambiente GitHub "staging" creado con secretos
- [ ] Ambiente GitHub "production" creado con secretos
- [ ] Directorios del servidor creados (`/releases`, `/shared`)
- [ ] Archivo `.env` copiado a `/shared/.env`
- [ ] Nginx configurado y symlink apuntando a releases
- [ ] PHP-FPM configurado y sudoers establecido
- [ ] Symlink inicial creado en `/var/www/sistema-ventas/current`
- [ ] Endpoint health check implementado (`/api/health`)
- [ ] Base de datos preparada (migraciones al día)
- [ ] Primer despliegue: activación manual `workflow_dispatch`
- [ ] Health checks pasan
- [ ] Aplicación accesible en ambas URLs

---

## 🔐 Lista de Verificación de Seguridad

- [ ] Claves SSH usan encriptación ed25519
- [ ] Claves SSH nunca committed al repositorio
- [ ] Secretos no visibles en logs
- [ ] Usuario deploy no es root
- [ ] Usuario deploy solo puede ejecutar comandos necesarios (sudoers)
- [ ] Ambiente producción requiere aprobación
- [ ] Revisores asignados al ambiente producción
- [ ] Archivos .env no en repositorio (solo .env.example)
- [ ] Credenciales de base de datos protegidas
- [ ] HTTPS habilitado en ambos ambientes
- [ ] Certificados SSL válidos y auto-renovables
- [ ] Auditorías de seguridad regulares (`composer audit`, `npm audit`)

---

## 📚 Recursos Adicionales

- [Documentación de GitHub Actions](https://docs.github.com/en/actions)
- [Guía de Despliegue de Laravel](https://laravel.com/docs/11.x/deployment)
- [Mejores Prácticas de Gestión de Claves SSH](https://wiki.archlinux.org/title/SSH_keys)
- [Configuración de Nginx](https://nginx.org/en/docs/)

---

**Última Actualización:** 2026-01-25  
**Versión:** 1.0  
**Mantenido por:** Equipo de Desarrollo
