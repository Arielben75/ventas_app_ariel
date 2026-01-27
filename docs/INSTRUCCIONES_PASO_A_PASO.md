# 📖 Instrucciones Paso a Paso - Ejecutar el Pipeline CI/CD

Guía detallada paso a paso para ejecutar y monitorear tu primer despliegue completo con el pipeline CI/CD.

## 📚 Tabla de Contenidos

1. [Preparación Previa (Requisitos)](#preparación-previa)
2. [Generar Claves SSH](#generar-claves-ssh)
3. [Configurar Ambientes en GitHub](#configurar-ambientes-en-github)
4. [Preparar Servidores](#preparar-servidores)
5. [Ejecutar Primer Build](#ejecutar-primer-build)
6. [Monitorear Despliegue a Staging](#monitorear-despliegue-a-staging)
7. [Aprobar Despliegue a Producción](#aprobar-despliegue-a-producción)
8. [Verificar Aplicación en Vivo](#verificar-aplicación-en-vivo)
9. [Próximos Pasos](#próximos-pasos)

---

## 🔧 Preparación Previa

Antes de empezar, asegúrate de tener:

- [ ] Acceso SSH a servidores de staging y producción
- [ ] Acceso administrativo a repositorio GitHub
- [ ] Servidor staging preparado (Nginx, PHP 8.2, MySQL/PostgreSQL)
- [ ] Servidor producción preparado (Nginx, PHP 8.2, MySQL/PostgreSQL)
- [ ] Certificados SSL válidos en ambos servidores
- [ ] Terminal/SSH client instalado en tu máquina local

**Tiempo estimado:** 5 minutos para verificar requisitos

---

## 🔑 Generar Claves SSH

### Paso 1.1: Generar Par de Claves

En tu máquina local, abre terminal y ejecuta:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/github_deploy -N "" -C "github-actions"
```

**¿Qué hace?**
- Crea un par de claves ed25519 (tipo moderno y seguro)
- `-f` especifica archivo: `~/.ssh/github_deploy`
- `-N ""` sin contraseña (necesario para GitHub Actions)
- `-C` comentario: "github-actions"

**Resultado:**
```
Generating public/private ed25519 key pair.
Created directory '/home/user/.ssh'.
Your identification has been saved in /home/user/.ssh/github_deploy
Your public key has been saved in /home/user/.ssh/github_deploy.pub
```

### Paso 1.2: Copiar Clave Privada

Copia el contenido de la clave privada (necesitarás para GitHub):

```bash
cat ~/.ssh/github_deploy
```

**Deberías ver algo como:**
```
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUtY29udHJvbC1jaGFyYWN0ZXJzAAAAAAAAAC...
[mucho texto]
-----END OPENSSH PRIVATE KEY-----
```

**⚠️ IMPORTANTE:** 
- Guarda esto en un lugar seguro temporal
- Lo necesitarás en el Paso 3.4
- Nunca lo compartas públicamente
- Nunca lo commits al repositorio

### Paso 1.3: Autorizar Clave en Servidor Staging

Ejecuta en terminal (reemplaza `staging.example.com` con tu servidor):

```bash
ssh-copy-id -i ~/.ssh/github_deploy.pub deploy@staging.example.com
```

**¿Qué hace?**
- Copia tu clave pública al servidor
- La agrega a `~/.ssh/authorized_keys` del usuario `deploy`
- Permite SSH sin contraseña desde ahora

**Respuesta esperada:**
```
Number of key(s) added: 1
Now try logging in with:   "ssh -i '~/.ssh/github_deploy' deploy@staging.example.com"
```

### Paso 1.4: Autorizar Clave en Servidor Producción

Ejecuta para servidor de producción:

```bash
ssh-copy-id -i ~/.ssh/github_deploy.pub deploy@prod.example.com
```

### Paso 1.5: Verificar Claves Funcionan

Prueba SSH a staging sin contraseña:

```bash
ssh -i ~/.ssh/github_deploy deploy@staging.example.com
```

**Resultado esperado:**
```
deploy@staging:~$
```

✅ **Si conecta sin pedir contraseña, el SSH está listo.**

Escribe `exit` para salir.

**Tiempo estimado:** 5 minutos

---

## 🌍 Configurar Ambientes en GitHub

### Paso 2.1: Acceder a Configuración del Repositorio

1. Ve a tu repositorio en GitHub
2. Haz clic en **Settings** (arriba a la derecha)
3. En el menú izquierdo, busca **Environments** bajo "Code and automation"

### Paso 2.2: Crear Ambiente "staging"

1. Haz clic en **New environment**
2. Nombre del ambiente: `staging`
3. Haz clic en **Configure environment**

### Paso 2.3: Agregar Secretos a Staging

Verás una sección "Secrets". Agrega cada secreto:

**Clave 1: STAGING_HOST**
- Name: `STAGING_HOST`
- Value: `staging.example.com` (reemplaza con tu IP/dominio)
- Haz clic en **Add secret**

**Clave 2: STAGING_USER**
- Name: `STAGING_USER`
- Value: `deploy`
- Haz clic en **Add secret**

**Clave 3: STAGING_SSH_KEY**
- Name: `STAGING_SSH_KEY`
- Value: (pega contenido de `~/.ssh/github_deploy` completo - incluye BEGIN y END)
- Haz clic en **Add secret**

**Clave 4: STAGING_SSH_PORT**
- Name: `STAGING_SSH_PORT`
- Value: `22`
- Haz clic en **Add secret**

**Clave 5: STAGING_PATH**
- Name: `STAGING_PATH`
- Value: `/var/www/sistema-ventas`
- Haz clic en **Add secret**

**Clave 6: STAGING_URL**
- Name: `STAGING_URL`
- Value: `https://staging.example.com`
- Haz clic en **Add secret**

### Paso 2.4: Crear Ambiente "production"

1. Haz clic en **New environment**
2. Nombre: `production`
3. Haz clic en **Configure environment**

### Paso 2.5: Agregar Secretos a Producción

Agrega los mismos secretos pero con prefijo `PROD_`:

| Secreto | Valor |
|---------|-------|
| PROD_HOST | prod.example.com |
| PROD_USER | deploy |
| PROD_SSH_KEY | (mismo contenido que STAGING_SSH_KEY) |
| PROD_SSH_PORT | 22 |
| PROD_PATH | /var/www/sistema-ventas |
| PROD_URL | https://app.example.com |

### Paso 2.6: Habilitar Aprobación para Producción

En el ambiente `production`:

1. Bajo "Deployment branches", verás opciones
2. Busca **Required reviewers**
3. Marca el checkbox
4. Agrega los miembros del equipo que pueden aprobar despliegues
5. Haz clic en **Save**

✅ **Ahora GitHub solo permitirá despliegues a producción con aprobación.**

**Tiempo estimado:** 10 minutos

---

## 🖥️ Preparar Servidores

### Paso 3.1: SSH a Servidor Staging

```bash
ssh -i ~/.ssh/github_deploy deploy@staging.example.com
```

Deberías estar dentro del servidor.

### Paso 3.2: Crear Estructura de Directorios

```bash
# Crear directorios principales
mkdir -p /var/www/sistema-ventas/{releases,shared,shared/storage,shared/backups}

# Verificar
ls -la /var/www/sistema-ventas/
```

**Esperado:**
```
drwxr-xr-x 5 deploy deploy 4096 Jan 25 14:30 .
drwxr-xr-x 3 root   root   4096 Jan 25 14:30 ..
drwxr-xr-x 2 deploy deploy 4096 Jan 25 14:30 releases
drwxr-xr-x 3 deploy deploy 4096 Jan 25 14:30 shared
```

### Paso 3.3: Copiar Archivo .env

Si tienes `.env` en local, conéctate y copia:

```bash
# Local:
scp -i ~/.ssh/github_deploy .env deploy@staging.example.com:/var/www/sistema-ventas/shared/.env

# O desde dentro del servidor:
# Si tienes .env.example en el proyecto
cat > /var/www/sistema-ventas/shared/.env << 'EOF'
APP_NAME="Sistema de Ventas"
APP_ENV=staging
APP_KEY=base64:xxxxxxxxxxxxxxxxxxxxxxxxxxxx
APP_DEBUG=false
APP_URL=https://staging.example.com

DB_CONNECTION=mysql
DB_HOST=localhost
DB_PORT=3306
DB_DATABASE=sistema_ventas_staging
DB_USERNAME=deploy
DB_PASSWORD=your_secure_password

MAIL_MAILER=smtp
MAIL_HOST=smtp.example.com
MAIL_PORT=587
MAIL_USERNAME=your_email
MAIL_PASSWORD=your_password
EOF
```

### Paso 3.4: Establecer Permisos

```bash
chmod 775 /var/www/sistema-ventas/shared
chmod 775 /var/www/sistema-ventas/shared/storage
chmod 775 /var/www/sistema-ventas/shared/backups
chmod 644 /var/www/sistema-ventas/shared/.env

# Verificar
ls -la /var/www/sistema-ventas/shared/
```

### Paso 3.5: Crear Symlink Inicial

```bash
cd /var/www/sistema-ventas
ln -s releases/initial current

# Verificar
ls -l /var/www/sistema-ventas/current
```

### Paso 3.6: Repetir para Producción

Sale del servidor staging:
```bash
exit
```

Repite los pasos 3.1 a 3.5 para servidor de producción:

```bash
ssh -i ~/.ssh/github_deploy deploy@prod.example.com
# [Repite los mismos comandos]
exit
```

**Tiempo estimado:** 10 minutos (5 por servidor)

---

## 🚀 Ejecutar Primer Build

### Paso 4.1: Hacer Push a Rama main

Desde tu máquina local:

```bash
# Asegúrate de estar en la rama main
git checkout main

# Si hiciste cambios, commitea
git add .
git commit -m "chore: setup CI/CD pipeline"

# Push a GitHub
git push origin main
```

### Paso 4.2: Ver Build en GitHub Actions

1. Ve a tu repositorio en GitHub
2. Haz clic en la pestaña **Actions**
3. Deberías ver un workflow ejecutándose (recién pusheado)

**Nombre esperado:** `Build & Release` o `build-release.yml`

### Paso 4.3: Monitorear Build

Haz clic en el workflow para ver los detalles:

**Fases del build:**
1. ✅ Checkout code
2. ✅ Setup PHP
3. ✅ Setup Node.js
4. ✅ Install Composer dependencies
5. ✅ Install npm dependencies
6. ✅ Run Pint (formatter)
7. ✅ Run PHPStan (análisis estático)
8. ✅ Run ESLint (frontend lint)
9. ✅ Build with Vite
10. ✅ Create GitHub Release (artifact)

**Tiempo esperado:** 8-10 minutos

### Paso 4.4: Esperar a que Complete

El estado mostrará ✅ **Passed** cuando termine.

Si hay ❌ **Failed**:
- Haz clic para ver detalles
- Busca errores de Pint, PHPStan o ESLint
- Arregla localmente y haz push de nuevo

**Tiempo estimado:** 10-15 minutos

---

## 📦 Monitorear Despliegue a Staging

### Paso 5.1: Workflow de Staging Comienza

Después que **build-release.yml** complete exitosamente, GitHub automáticamente dispara:

**Deploy to Staging** workflow

### Paso 5.2: Ver Progreso de Staging

En la pestaña **Actions**:
1. Busca el workflow "Deploy to Staging"
2. Haz clic para ver detalles
3. Monitorea los pasos:

**Pasos esperados:**
1. ✅ Check build artifact
2. ✅ Download artifact
3. ✅ Verify checksum
4. ✅ Extract to releases
5. ✅ Run migrations
6. ✅ Atomic symlink switch
7. ✅ Health checks (3 retries)
8. ✅ Cleanup old releases

### Paso 5.3: Verificar Despliegue Manualmente

Conéctate al servidor staging:

```bash
ssh -i ~/.ssh/github_deploy deploy@staging.example.com

# Ver archivo de metadata
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Ver logs
tail -20 /var/www/sistema-ventas/current/storage/logs/laravel.log

# Verificar symlink apunta a nuevo release
readlink /var/www/sistema-ventas/current

# Probar health endpoint
curl https://staging.example.com/api/health | jq
```

### Paso 5.4: Acceder a Aplicación

Abre en navegador:
```
https://staging.example.com
```

Deberías ver tu aplicación en vivo en staging.

**Tiempo estimado:** 5 minutos

---

## ✅ Aprobar Despliegue a Producción

### Paso 6.1: Ver Notificación de Aprobación

GitHub te enviará email o notificación de:
> "Deployment Review requested: Deploy to Production"

O en repositorio:
1. Pestaña **Actions**
2. Busca "Deploy to Production"
3. Verás botón **Review deployments**

### Paso 6.2: Revisar Despliegue

Haz clic en **Review deployments**:

1. Verás mensaje: "Esta rama está lista para desplegar"
2. Muestra:
   - Commit hash
   - Rama: main
   - Release: v1.0.0-YYYYMMDD-HHMMSS

### Paso 6.3: Decidir Aprobar o Rechazar

**Para APROBAR:**
1. Selecciona environment: `production`
2. Escribe comentario opcional (ej. "Aprobado después QA")
3. Haz clic en **Approve and deploy**

**Para RECHAZAR:**
- Haz clic en **Reject**

### Paso 6.4: Monitorear Despliegue a Producción

Una vez aprobado, el deployment comienza automáticamente.

En **Actions → Deploy to Production**:

**Pasos esperados:**
1. ✅ Check staging deployment
2. ✅ Enable maintenance mode
3. ✅ Create database backup
4. ✅ Download artifact
5. ✅ Extract to releases
6. ✅ Run migrations
7. ✅ Atomic symlink switch
8. ✅ Disable maintenance mode
9. ✅ Health checks (5 retries)
10. ✅ Cleanup old releases

**Tiempo esperado:** 10-12 minutos

### Paso 6.5: Verificar Producción

Una vez completado:

```bash
ssh -i ~/.ssh/github_deploy deploy@prod.example.com

# Ver despliegue
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Verificar health
curl https://app.example.com/api/health | jq

# Ver último release
readlink /var/www/sistema-ventas/current
```

**Tiempo estimado:** 5 minutos

---

## 🌐 Verificar Aplicación en Vivo

### Paso 7.1: Acceder a Staging

Abre en navegador:
```
https://staging.example.com
```

- ✅ Página carga sin errores
- ✅ CSS/JavaScript se cargan correctamente
- ✅ Base de datos conectada
- ✅ Funcionalidades básicas funcionan

### Paso 7.2: Acceder a Producción

Abre en navegador:
```
https://app.example.com
```

- ✅ Página carga sin errores
- ✅ Aplicación idéntica a staging
- ✅ Datos de producción accesibles
- ✅ Performance es aceptable

### Paso 7.3: Probar Endpoints Críticos

```bash
# Health check
curl https://staging.example.com/api/health
curl https://app.example.com/api/health

# Ejemplo: listar categorías
curl https://staging.example.com/api/v1/categorias
curl https://app.example.com/api/v1/categorias

# Verificar status codes
# Esperado: 200 para endpoints que funcionan
# Esperado: 401 para endpoints que requieren autenticación
```

### Paso 7.4: Verificar Logs

```bash
# En servidor de producción
ssh -i ~/.ssh/github_deploy deploy@prod.example.com

# Ver logs del deployment
tail -50 /var/www/sistema-ventas/current/storage/logs/laravel.log | grep -E "info|error"

# Buscar errores
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log | grep ERROR
```

**Tiempo estimado:** 10 minutos

---

## 🔄 Próximos Pasos

### Paso 8.1: Configurar Branch Protection

Ahora que todo funciona, protege tu rama main:

1. Settings → Branches
2. Busca "Branch protection rules"
3. Haz clic en **Add rule**
4. Pattern: `main`
5. Habilita:
   - ✅ Require a pull request before merging
   - ✅ Require status checks to pass
   - ✅ Require branches to be up to date
   - ✅ Restrict who can push to matching branches
6. Haz clic en **Create**

### Paso 8.2: Configurar Auto-Deployment (Opcional)

Si quieres auto-deploy a producción después de staging exitoso:

Edita `.github/workflows/deploy-production.yml`:

Busca la sección de triggers:
```yaml
on:
  workflow_run:
    workflows: ["Deploy to Staging"]
    types:
      - completed
```

Esto automáticamente dispara producción cuando staging complete exitoso.

**⚠️ Requiere aprobación manual de todas formas debido a GitHub Environment.**

### Paso 8.3: Monitoreo Continuo

Establece rutina diaria:

```bash
# Cada mañana, verificar logs
ssh deploy@prod.example.com
tail -100 /var/www/sistema-ventas/current/storage/logs/laravel.log

# Verificar espacio en disco
df -h /var/www/sistema-ventas

# Verificar salud
curl https://app.example.com/api/health | jq .checks
```

### Paso 8.4: Prueba de Rollback Manual

Practica rollback antes de necesitarlo en emergencia:

```bash
ssh deploy@prod.example.com

# Ver despliegues disponibles
ls -lt /var/www/sistema-ventas/releases

# Ver cuál está actual
cat /var/www/sistema-ventas/shared/.deployment.json | jq '.previous_release'

# Cambiar a anterior
ln -sfn /var/www/sistema-ventas/releases/TIMESTAMP_ANTERIOR /var/www/sistema-ventas/current

# Recargar
sudo systemctl reload nginx php8.2-fpm

# Verificar
curl https://app.example.com/api/health
```

---

## 📊 Ahora Tienes

✅ **Pipeline completo configurado**
- Build único
- Despliegue automático a staging
- Despliegue manual con aprobación a producción
- Rollback automático en fallos
- Backups de base de datos

✅ **Ambiente completamente funcional**
- Staging para testing
- Producción con datos reales
- Health checks validando todo funciona

✅ **Seguridad implementada**
- Claves SSH ed25519
- Aprobaciones manuales para producción
- Secrets en GitHub Environments
- Auditoria de todos los despliegues

✅ **Observabilidad**
- Logs centralizados
- Deployment metadata
- Version tracking
- Performance monitoring

---

## 🆘 Si Algo Falla

**Build falla:**
- Revisa logs en GitHub Actions
- Busca errores de Pint, PHPStan o ESLint
- Arregla localmente y push de nuevo

**Staging deployment falla:**
- SSH a servidor: `ssh deploy@staging.example.com`
- Ver logs: `tail -100 /var/www/sistema-ventas/current/storage/logs/laravel.log`
- Comprobar espacio: `df -h`
- Comprobar migration status: `php artisan migrate:status`

**Health check falla:**
- Verificar endpoint: `curl https://staging.example.com/api/health`
- Comprobar BD conecta: `mysql -h localhost -u user -p`
- Ver logs de aplicación

**Producción problemas:**
- Rollback automático debería haberlo hecho
- Si no, rollback manual: ver Paso 8.4 arriba
- Restaurar BD desde backup si es necesario

---

## 📞 Resumen de Comandos Útiles

```bash
# Ver deploy actual
cat /var/www/sistema-ventas/shared/.deployment.json | jq

# Ver todos los releases
ls -lt /var/www/sistema-ventas/releases

# Ver logs
tail -f /var/www/sistema-ventas/current/storage/logs/laravel.log

# Espacio en disco
du -sh /var/www/sistema-ventas/*

# Health check
curl https://app.example.com/api/health | jq

# Rollback manual
ln -sfn /path/a/release/anterior /var/www/sistema-ventas/current
sudo systemctl reload nginx php8.2-fpm
```

---

## ✅ Checklist Final

- [ ] Claves SSH generadas y funcionan
- [ ] Ambientes GitHub creados (staging + production)
- [ ] Todos los secretos agregados correctamente
- [ ] Directorios en servidores creados
- [ ] Archivos .env en lugar correcto
- [ ] Symlinks iniciales creados
- [ ] Primer push a main completó exitoso
- [ ] Build en GitHub Actions pasó
- [ ] Staging deployment completó exitoso
- [ ] Producción desplegó tras aprobación
- [ ] Aplicación accesible en ambas URLs
- [ ] Health checks retornan 200 OK
- [ ] Logs muestran despliegues correctos

---

## 🎉 ¡Listo!

Tu sistema de despliegue CI/CD profesional está ahora completamente operacional.

- **Próximas características a desplegar:** Haz push a main y verás todo funcionar automáticamente
- **Cambios a producción:** Requieren aprobación manual (seguridad)
- **Fallos:** Se rollback automáticamente (confiabilidad)
- **Auditoria:** Todos los despliegues se registran (responsabilidad)

**¡Bienvenido a despliegues sin preocupaciones!** 🚀

---

**Documento:** Instrucciones Paso a Paso  
**Versión:** 1.0.0  
**Fecha:** 2026-01-25  
**Tiempo Total Estimado:** 60-90 minutos
