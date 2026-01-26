#!/bin/bash

# ============================================================================
# Script de Configuración Inicial del Servidor de Producción
# ============================================================================
# Este script prepara el servidor Ubuntu 24 para recibir despliegues
# Instala: PHP 8.3, Composer, MySQL 8.0, Nginx
# Configura: Base de datos, estructura de directorios, permisos
# ============================================================================

set -e  # Detener en caso de error

echo "================================================"
echo "🚀 Configuración Inicial del Servidor de Producción"
echo "================================================"

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Variables de configuración
DEPLOY_PATH="/var/www/ventas-production"
DEPLOY_USER="luffy"
DB_NAME="db_ventas_production"
DB_USER="ventas_production"
DB_PASSWORD="Pr0d_V3nt4s_2026!"
NGINX_DOMAIN="192.168.1.7"  # Usar IP del servidor

# ============================================================================
# 1. Actualizar sistema
# ============================================================================
echo -e "${YELLOW}📦 Actualizando sistema...${NC}"
sudo apt update
sudo apt upgrade -y

# ============================================================================
# 2. Instalar PHP 8.3 y extensiones
# ============================================================================
echo -e "${YELLOW}🐘 Instalando PHP 8.3 y extensiones...${NC}"
sudo apt install -y software-properties-common
sudo add-apt-repository -y ppa:ondrej/php
sudo apt update

sudo apt install -y \
    php8.3 \
    php8.3-fpm \
    php8.3-cli \
    php8.3-common \
    php8.3-mbstring \
    php8.3-xml \
    php8.3-curl \
    php8.3-zip \
    php8.3-gd \
    php8.3-mysql \
    php8.3-intl \
    php8.3-bcmath \
    php8.3-dom

echo -e "${GREEN}✅ PHP 8.3 instalado${NC}"
php -v

# ============================================================================
# 3. Instalar Composer
# ============================================================================
echo -e "${YELLOW}📦 Instalando Composer...${NC}"
cd /tmp
curl -sS https://getcomposer.org/installer -o composer-setup.php
sudo php composer-setup.php --install-dir=/usr/local/bin --filename=composer
rm composer-setup.php

echo -e "${GREEN}✅ Composer instalado${NC}"
composer --version

# ============================================================================
# 4. Instalar MySQL
# ============================================================================
echo -e "${YELLOW}🗄️ Instalando MySQL 8.0...${NC}"

# Instalar MySQL Server
sudo apt install -y mysql-server

# Iniciar y habilitar MySQL
sudo systemctl start mysql
sudo systemctl enable mysql

echo -e "${GREEN}✅ MySQL instalado${NC}"
mysql --version

# ============================================================================
# 5. Configurar Base de Datos
# ============================================================================
echo -e "${YELLOW}🗄️ Configurando base de datos para producción...${NC}"

# Crear usuario y base de datos
sudo mysql <<EOF
-- Crear usuario si no existe
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASSWORD';

-- Crear base de datos si no existe
CREATE DATABASE IF NOT EXISTS $DB_NAME CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- Otorgar todos los privilegios
GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'localhost';

-- Aplicar cambios
FLUSH PRIVILEGES;
EOF

echo -e "${GREEN}✅ Base de datos configurada${NC}"
echo "   - Base de datos: $DB_NAME"
echo "   - Usuario: $DB_USER"
echo "   - Password: $DB_PASSWORD"

# ============================================================================
# 6. Instalar Nginx
# ============================================================================
echo -e "${YELLOW}🌐 Instalando Nginx...${NC}"
sudo apt install -y nginx

# Iniciar y habilitar Nginx
sudo systemctl start nginx
sudo systemctl enable nginx

echo -e "${GREEN}✅ Nginx instalado${NC}"
nginx -v

# ============================================================================
# 7. Crear estructura de directorios
# ============================================================================
echo -e "${YELLOW}📁 Creando estructura de directorios...${NC}"

# Crear directorios principales
sudo mkdir -p $DEPLOY_PATH/{releases,shared}
sudo mkdir -p $DEPLOY_PATH/shared/storage/{app,framework/{cache,sessions,views},logs}

# Crear archivo de log inicial
sudo touch $DEPLOY_PATH/shared/storage/logs/laravel.log

# Establecer permisos
sudo chown -R $DEPLOY_USER:www-data $DEPLOY_PATH
sudo chmod -R 775 $DEPLOY_PATH/shared/storage

echo -e "${GREEN}✅ Estructura de directorios creada${NC}"
tree -L 3 $DEPLOY_PATH || ls -la $DEPLOY_PATH

# ============================================================================
# 8. Crear archivo .env para producción
# ============================================================================
echo -e "${YELLOW}📝 Creando archivo .env para producción...${NC}"

sudo tee $DEPLOY_PATH/shared/.env > /dev/null <<EOF
APP_NAME="Ventas Production"
APP_ENV=production
APP_KEY=
APP_DEBUG=false
APP_URL=http://$NGINX_DOMAIN

LOG_CHANNEL=stack
LOG_LEVEL=warning

DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=$DB_NAME
DB_USERNAME=$DB_USER
DB_PASSWORD=$DB_PASSWORD

BROADCAST_CONNECTION=log
FILESYSTEM_DISK=local
QUEUE_CONNECTION=database

CACHE_STORE=database
SESSION_DRIVER=database
SESSION_LIFETIME=120

MAIL_MAILER=log
EOF

sudo chown $DEPLOY_USER:www-data $DEPLOY_PATH/shared/.env
sudo chmod 640 $DEPLOY_PATH/shared/.env

echo -e "${GREEN}✅ Archivo .env creado${NC}"
echo -e "${YELLOW}ℹ️  APP_KEY se generará automáticamente en el primer despliegue${NC}"

# ============================================================================
# 9. Configurar Nginx para Laravel
# ============================================================================
echo -e "${YELLOW}🌐 Configurando Nginx para Laravel...${NC}"

sudo tee /etc/nginx/sites-available/ventas-production > /dev/null <<'EOF'
server {
    listen 80;
    listen [::]:80;
    
    server_name 192.168.1.7;
    root /var/www/ventas-production/current/public;

    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-Content-Type-Options "nosniff";

    index index.php;

    charset utf-8;

    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    location = /favicon.ico { access_log off; log_not_found off; }
    location = /robots.txt  { access_log off; log_not_found off; }

    error_page 404 /index.php;

    location ~ \.php$ {
        fastcgi_pass unix:/var/run/php/php8.3-fpm.sock;
        fastcgi_param SCRIPT_FILENAME $realpath_root$fastcgi_script_name;
        include fastcgi_params;
    }

    location ~ /\.(?!well-known).* {
        deny all;
    }
}
EOF

# Habilitar sitio
sudo ln -sf /etc/nginx/sites-available/ventas-production /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default

# Verificar configuración de Nginx
sudo nginx -t

# Recargar Nginx
sudo systemctl reload nginx

echo -e "${GREEN}✅ Nginx configurado${NC}"

# ============================================================================
# 10. Configurar PHP-FPM
# ============================================================================
echo -e "${YELLOW}🐘 Configurando PHP-FPM...${NC}"

# Ajustar configuración de PHP-FPM para mejor rendimiento
sudo sed -i 's/;cgi.fix_pathinfo=1/cgi.fix_pathinfo=0/' /etc/php/8.3/fpm/php.ini

# Configuración optimizada para producción
sudo tee /etc/php/8.3/fpm/pool.d/ventas-production.conf > /dev/null <<'EOF'
[ventas-production]
user = luffy
group = www-data
listen = /var/run/php/php8.3-fpm-ventas.sock
listen.owner = www-data
listen.group = www-data
pm = dynamic
pm.max_children = 50
pm.start_servers = 5
pm.min_spare_servers = 5
pm.max_spare_servers = 35
pm.max_requests = 500
EOF

# Reiniciar PHP-FPM
sudo systemctl restart php8.3-fpm

echo -e "${GREEN}✅ PHP-FPM configurado${NC}"

# ============================================================================
# 11. Configurar permisos de sudo para reload de servicios
# ============================================================================
echo -e "${YELLOW}🔑 Configurando permisos de sudo...${NC}"

# Permitir al usuario reload de nginx y php-fpm sin password
sudo tee /etc/sudoers.d/deploy-production > /dev/null <<EOF
# Permitir reload de servicios para despliegues
$DEPLOY_USER ALL=(ALL) NOPASSWD: /bin/systemctl reload nginx
$DEPLOY_USER ALL=(ALL) NOPASSWD: /bin/systemctl reload php8.3-fpm
$DEPLOY_USER ALL=(ALL) NOPASSWD: /bin/systemctl restart php8.3-fpm
EOF

sudo chmod 0440 /etc/sudoers.d/deploy-production

echo -e "${GREEN}✅ Permisos de sudo configurados${NC}"

# ============================================================================
# 12. Instalar herramientas adicionales
# ============================================================================
echo -e "${YELLOW}🛠️ Instalando herramientas adicionales...${NC}"

sudo apt install -y \
    git \
    curl \
    wget \
    unzip \
    rsync \
    tree \
    htop \
    jq

echo -e "${GREEN}✅ Herramientas adicionales instaladas${NC}"

# ============================================================================
# RESUMEN
# ============================================================================
echo ""
echo "================================================"
echo -e "${GREEN}✅ Configuración completada exitosamente!${NC}"
echo "================================================"
echo ""
echo "📋 Resumen de la configuración:"
echo "   - PHP: $(php -v | head -n 1)"
echo "   - Composer: $(composer --version | head -n 1)"
echo "   - MySQL: $(mysql --version)"
echo "   - Nginx: $(nginx -v 2>&1)"
echo ""
echo "🗄️ Base de datos:"
echo "   - Nombre: $DB_NAME"
echo "   - Usuario: $DB_USER"
echo "   - Password: $DB_PASSWORD"
echo ""
echo "📁 Estructura de directorios:"
echo "   - Deploy path: $DEPLOY_PATH"
echo "   - Releases: $DEPLOY_PATH/releases/"
echo "   - Shared: $DEPLOY_PATH/shared/"
echo "   - Current: $DEPLOY_PATH/current (symlink)"
echo ""
echo "🌐 Nginx:"
echo "   - Config: /etc/nginx/sites-available/ventas-production"
echo "   - URL: http://$NGINX_DOMAIN"
echo ""
echo "🔑 Siguiente paso:"
echo "   1. Agregar clave SSH pública de GitHub Actions a ~/.ssh/authorized_keys"
echo "   2. Configurar GitHub Environment 'production' en el repositorio"
echo "   3. Agregar secrets al environment 'production'"
echo "   4. Hacer merge a la rama 'main' para desplegar (con aprobación manual)"
echo ""
echo "================================================"
