#!/bin/bash

echo "🚀 Configurando sistema de calidad de código para Laravel..."

# 1. Instalar dependencias
echo "📦 Instalando dependencias PHP..."
composer require --dev laravel/pint nunomaduro/larastan phpstan/extension-installer

echo "📦 Instalando Husky..."
npm install husky --save-dev
npm pkg set scripts.prepare="husky install"
npm run prepare

# 2. Crear archivos de configuración
echo "⚙️  Creando archivos de configuración..."

# Crear pint.json si no existe
if [ ! -f "pint.json" ]; then
    cat > pint.json << 'EOF'
{
    "preset": "laravel",
    "rules": {
        "array_syntax": {
            "syntax": "short"
        },
        "concat_space": {
            "spacing": "one"
        }
    }
}
EOF
    echo "✅ pint.json creado"
fi

# Crear phpstan.neon si no existe
if [ ! -f "phpstan.neon" ]; then
    cat > phpstan.neon << 'EOF'
includes:
    - ./vendor/nunomaduro/larastan/extension.neon

parameters:
    level: 5
    paths:
        - app
        - config
        - database
        - routes
EOF
    echo "✅ phpstan.neon creado"
fi

# 3. Configurar hooks de Git
echo "🔧 Configurando Git hooks..."

# Pre-commit hook
cat > .husky/pre-commit << 'EOF'
#!/usr/bin/env sh
. "$(dirname -- "$0")/_/husky.sh"

echo "🔍 Verificando código PHP..."

STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep -E '\.php$')
if [ -n "$STAGED_FILES" ]; then
    echo "📝 Verificando sintaxis..."
    for file in $STAGED_FILES; do
        php -l "$file" || exit 1
    done

    echo "🎨 Verificando formateo..."
    php ./vendor/bin/pint --test $STAGED_FILES || exit 1
fi
EOF
chmod +x .husky/pre-commit

# Pre-push hook
cat > .husky/pre-push << 'EOF'
#!/usr/bin/env sh
. "$(dirname -- "$0")/_/husky.sh"

echo "🚀 Ejecutando verificaciones antes de push..."
echo "🔬 PHPStan analysis..."
php ./vendor/bin/phpstan analyse --error-format=table || exit 1
EOF
chmod +x .husky/pre-push

# 4. Agregar scripts a composer.json
echo "📝 Actualizando composer.json..."
if [ -f "composer.json" ]; then
    # Usar jq si está disponible, sino manual
    if command -v jq &> /dev/null; then
        jq '.scripts += {
            "format": "pint",
            "format:check": "pint --test",
            "analyse": "phpstan analyse",
            "code:check": ["@php artisan test", "@composer format:check", "@composer analyse"]
        }' composer.json > composer.tmp.json && mv composer.tmp.json composer.json
    else
        echo "⚠️  Instala jq para configuración automática completa"
    fi
fi

echo "🎉 ¡Configuración completada!"
echo ""
echo "📋 Comandos disponibles:"
echo "   composer format      # Formatear código"
echo "   composer format:check # Verificar formateo"
echo "   composer analyse     # Análisis estático"
echo "   composer code:check  # Todas las verificaciones"
echo ""
echo "🔧 Hooks activados:"
echo "   - pre-commit: Verifica sintaxis y formateo"
echo "   - pre-push: Ejecuta PHPStan"
