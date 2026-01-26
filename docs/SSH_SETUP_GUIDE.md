# Guía de Configuración SSH para CI/CD

Esta guía te ayudará a configurar la conectividad SSH entre tu **GitHub Self-Hosted Runner** (192.168.1.5) y tu **Servidor Staging** (192.168.1.6).

## Prerequisitos

✅ Servidor staging ya configurado con `scripts/setup-staging-server.sh`  
✅ Usuario `ariel` con permisos sudo configurado  
✅ Estructura de directorios en `/var/www/ventas-staging`  
✅ GitHub Self-Hosted Runner configurado en 192.168.1.5  

## Configuración SSH

### Paso 1: Generar Par de Claves SSH en el Runner

Conéctate al runner (192.168.1.5):

```bash
ssh your_user@192.168.1.5
```

Identifica el usuario que ejecuta el runner de GitHub:

```bash
ps aux | grep runner
# O revisa el servicio
sudo systemctl status actions.runner.*
```

Cambia al usuario del runner (ejemplo: si es `runner`):

```bash
sudo su - runner
```

Genera un par de claves SSH **sin passphrase** para automation:

```bash
ssh-keygen -t ed25519 -C "github-runner-to-staging" -f ~/.ssh/id_rsa
```

**Importante**: Cuando pregunte por passphrase, presiona Enter dos veces (sin passphrase).

Verifica que se crearon las claves:

```bash
ls -la ~/.ssh/id_rsa*
```

Deberías ver:
- `id_rsa` (clave privada)
- `id_rsa.pub` (clave pública)

### Paso 2: Copiar Clave Pública al Servidor Staging

Visualiza la clave pública:

```bash
cat ~/.ssh/id_rsa.pub
```

Copia el contenido completo (empieza con `ssh-ed25519` o `ssh-rsa`).

Ahora conéctate al servidor staging como usuario `ariel`:

```bash
ssh ariel@192.168.1.6
```

Crea el directorio .ssh y archivo authorized_keys (si no existen):

```bash
mkdir -p ~/.ssh
chmod 700 ~/.ssh
touch ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

Edita el archivo authorized_keys:

```bash
nano ~/.ssh/authorized_keys
```

Pega la clave pública que copiaste anteriormente. Si ya hay otras claves, agrégala en una nueva línea.

Guarda y cierra (Ctrl+X, Y, Enter).

### Paso 3: Probar Conexión SSH desde Runner

Vuelve al runner (192.168.1.5) como usuario del runner:

```bash
# Desde el runner
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6
```

La primera vez te preguntará si confías en el host:

```
The authenticity of host '192.168.1.6 (192.168.1.6)' can't be established.
ED25519 key fingerprint is SHA256:...
Are you sure you want to continue connecting (yes/no/[fingerprint])?
```

Escribe `yes` y presiona Enter.

Si todo está bien, deberías conectarte **sin pedir password**.

Prueba ejecutar algunos comandos:

```bash
# Test conexión SSH
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "echo 'SSH funciona correctamente'"

# Test permisos de escritura
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "touch /var/www/ventas-staging/test.txt && rm /var/www/ventas-staging/test.txt"
```

### Paso 3b: Verificar y Configurar Permisos Sudo

El workflow necesita poder recargar servicios sin password. Verificar configuración:

```bash
# Conectar al staging
ssh ariel@192.168.1.6

# Verificar archivo sudoers
sudo cat /etc/sudoers.d/deploy-staging
```

**Si el archivo no existe o pide password**, configurarlo:

```bash
# Crear configuración de sudoers
sudo tee /etc/sudoers.d/deploy-staging > /dev/null << 'EOF'
# Permitir reload de servicios para despliegues - Usuario ariel
ariel ALL=(ALL) NOPASSWD: /bin/systemctl reload nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl restart nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.3-fpm
ariel ALL=(ALL) NOPASSWD: /bin/systemctl restart php8.3-fpm
ariel ALL=(ALL) NOPASSWD: /bin/systemctl status nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl status php8.3-fpm
EOF

# IMPORTANTE: Establecer permisos correctos
sudo chmod 0440 /etc/sudoers.d/deploy-staging

# Verificar sintaxis
sudo visudo -c
```

Ahora prueba los comandos sudo desde el runner:

```bash
# Test sudo para nginx (desde runner)
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "sudo systemctl status nginx"

# Test sudo para PHP-FPM (desde runner)
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "sudo systemctl status php8.3-fpm"
```

Si todos estos comandos funcionan **sin pedir password**, ¡estás listo!

### Paso 4: Configurar SSH Config en el Runner (Opcional)

Para simplificar la conexión, puedes crear un archivo de configuración SSH:

```bash
# Como usuario del runner en 192.168.1.5
nano ~/.ssh/config
```

Agrega:

```
Host staging-server
    HostName 192.168.1.6
    User ariel
    Port 22
    IdentityFile ~/.ssh/id_rsa
    StrictHostKeyChecking no
```

Guarda y cierra. Cambia permisos:

```bash
chmod 600 ~/.ssh/config
```

Ahora puedes conectar simplemente con:

```bash
ssh staging-server
```

## Configurar GitHub Secrets

### Environment Secrets (Settings → Environments → staging)

Crea el environment "staging" si no existe, luego agrega estos secrets:

| Secret Name | Value | Descripción |
|-------------|-------|-------------|
| `STAGING_HOST` | `192.168.1.6` | IP del servidor staging |
| `STAGING_USER` | `ariel` | Usuario SSH (tu usuario existente) |
| `STAGING_SSH_KEY` | `<no necesaria>` | **NO REQUERIDA** si usas SSH keys en runner |
| `STAGING_SSH_PORT` | `22` | Puerto SSH |
| `STAGING_PATH` | `/var/www/ventas-staging` | Path configurado por tu script |
| `STAGING_URL` | `http://192.168.1.6` | URL de staging |
| `STAGING_DB_HOST` | `127.0.0.1` | Host de MySQL (local) |
| `STAGING_DB_PORT` | `3306` | Puerto MySQL |
| `STAGING_DB_NAME` | `laravel` | Según tu script |
| `STAGING_DB_USER` | `ventas_staging` | Según tu script |
| `STAGING_DB_PASSWORD` | `St4g1ng_V3nt4s_2026!` | Según tu script |

> [!NOTE]
> **Importante**: Como el runner usa SSH keys almacenadas localmente (`~/.ssh/id_rsa`), **NO necesitas agregar** `STAGING_SSH_KEY` a GitHub Secrets. El workflow usa la clave del runner directamente.

## Verificar Estructura de Directorios

Tu script `setup-staging-server.sh` ya creó esta estructura:

```
/var/www/ventas-staging/
├── releases/          # Aquí se crearán releases timestamped
├── shared/
│   ├── .env          # ✅ Ya existe (creado por script)
│   └── storage/      # ✅ Ya existe
│       ├── app/
│       ├── framework/
│       └── logs/
└── current → releases/YYYYMMDD-HHMMSS/  # Se creará en primer deployment
```

Verifica que todo existe:

```bash
ssh ariel@192.168.1.6
ls -la /var/www/ventas-staging/
cat /var/www/ventas-staging/shared/.env
```

## Actualizar .env si es Necesario

Si necesitas agregar `APP_VERSION`:

```bash
ssh ariel@192.168.1.6
nano /var/www/ventas-staging/shared/.env
```

Agrega:

```
APP_VERSION=dev
```

Esto se actualizará automáticamente en cada deployment.

## Troubleshooting

### Error: Permission denied (publickey)

**Problema**: No puede conectar vía SSH.

**Solución**:
1. Verifica que la clave pública esté en `~/.ssh/authorized_keys` del usuario ariel
2. Verifica permisos: `chmod 700 ~/.ssh` y `chmod 600 ~/.ssh/authorized_keys`
3. Desde el runner, usa: `ssh -i ~/.ssh/id_rsa -v ariel@192.168.1.6` para ver detalles

### Error: sudo: a password is required

**Problema**: Sudo pide password al ejecutar comandos remotamente.

**Causa**: El archivo `/etc/sudoers.d/deploy-staging` no existe, tiene permisos incorrectos, o sintaxis incorrecta.

**Solución**:

```bash
# Conectar al servidor staging
ssh ariel@192.168.1.6

# Crear/actualizar configuración sudoers
sudo tee /etc/sudoers.d/deploy-staging > /dev/null << 'EOF'
# Permitir reload de servicios para despliegues - Usuario ariel
ariel ALL=(ALL) NOPASSWD: /bin/systemctl reload nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl restart nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.3-fpm
ariel ALL=(ALL) NOPASSWD: /bin/systemctl restart php8.3-fpm
ariel ALL=(ALL) NOPASSWD: /bin/systemctl status nginx
ariel ALL=(ALL) NOPASSWD: /bin/systemctl status php8.3-fpm
EOF

# CRÍTICO: Establecer permisos correctos
sudo chmod 0440 /etc/sudoers.d/deploy-staging

# Verificar sintaxis
sudo visudo -c

# Test desde runner
exit
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "sudo systemctl status nginx"
# Debe funcionar SIN pedir password
```

### Error: Host key verification failed

**Problema**: El runner no confía en el servidor staging.

**Solución**:
```bash
# Como usuario runner en 192.168.1.5
ssh-keyscan -H 192.168.1.6 >> ~/.ssh/known_hosts
```

## Generar APP_KEY en .env

El `.env` creado por el script no tiene `APP_KEY`. Generarlo:

```bash
ssh ariel@192.168.1.6
cd /var/www/ventas-staging/shared
php -r "echo 'APP_KEY=base64:' . base64_encode(random_bytes(32)) . PHP_EOL;" >> .env
```

O esperar al primer deployment (el workflow lo generará automáticamente).

## Próximos Pasos

Una vez completada la configuración SSH:

1. ✅ Configurar GitHub Environment "staging" con secrets
2. ✅ Crear rama `staging` si no existe
3. ✅ Push a rama staging para ejecutar primer deployment
4. ✅ Verificar deployment en GitHub Actions
5. ✅ Verificar aplicación en `http://192.168.1.6`

---

**Resumen de Comandos Rápidos**:

```bash
# En runner (192.168.1.5) como usuario runner
ssh-keygen -t ed25519 -f ~/.ssh/id_rsa
cat ~/.ssh/id_rsa.pub   # Copiar esta clave

# En staging (192.168.1.6) como usuario ariel
mkdir -p ~/.ssh && chmod 700 ~/.ssh
nano ~/.ssh/authorized_keys  # Pegar clave pública
chmod 600 ~/.ssh/authorized_keys

# Test desde runner
ssh -i ~/.ssh/id_rsa ariel@192.168.1.6 "echo 'SSH OK'"
```

---

**Nota**: Esta guía asume que ya ejecutaste `scripts/setup-staging-server.sh` en el servidor 192.168.1.6.
