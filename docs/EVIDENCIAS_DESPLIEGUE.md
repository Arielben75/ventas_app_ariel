# Guía de Evidencias de Despliegue (CI/CD)

Este documento sirve como plantilla y guía para documentar la ejecución exitosa del pipeline de despliegue. A continuación, se detallan las capturas necesarias y cómo obtenerlas.

---

## 1. Pipeline Run: Staging
**Objetivo:** Demostrar que el código se integró y desplegó correctamente en el entorno de pruebas.

*   **Qué capturar:** Una imagen de la interfaz de GitHub Actions donde se vea el workflow `CD Pipeline (Staging & Production)` completado con éxito para la rama `staging` o `develop`.
*   **Link:** [Ver ejecuciones aquí](https://github.com/Arielben75/ventas_app_ariel/actions/workflows/cd-staging-prod.yml)
*   **Captura:**
    > ![Captura Staging Success](ruta/a/tu/captura_staging.png)

---

## 2. Pipeline Run: Producción (Pausa + Aprobación)
**Objetivo:** Evidenciar el control de calidad y la pausa manual antes de pasar a producción.

*   **Qué capturar:** Una captura de pantalla de GitHub Actions cuando el job `deploy-production` está en estado "Waiting" o "Pending approval". Se debe ver el botón de **"Review deployments"**.
*   **Explicación:** Esto demuestra que el entorno de producción está protegido y requiere una intervención humana tras validar staging.
*   **Captura:**
    > ![Captura Pausa Producción](ruta/a/tu/captura_aprobacion.png)

---

## 3. Verificación de Symlink (Servidor)
**Objetivo:** Confirmar que el despliegue atómico funcionó correctamente en el servidor.

*   **Cómo obtenerlo:** Conéctate vía SSH al servidor y ejecuta:
    ```bash
    ls -la /var/www/comprasventas
    ```
*   **Qué capturar:** La terminal mostrando que la carpeta `current` es un acceso directo (symlink) apuntando a la carpeta de la última versión dentro de `releases/YYYYMMDDHHMMSS`.
*   **Captura:**
    > ![Captura Symlink](ruta/a/tu/captura_symlink.png)

---

## 4. Rollback (Si aplica)
**Objetivo:** Demostrar la capacidad de volver a una versión anterior en caso de error.

*   **Cómo obtenerlo:** Si realizas un rollback manual cambiando el symlink `current` a una carpeta de release anterior.
*   **Qué capturar:** La terminal ejecutando el comando de cambio de link y verificando el cambio.
*   ```bash
    # Ejemplo de comando de rollback manual
    ln -nfs /var/www/comprasventas/releases/VERSION_ANTERIOR /var/www/comprasventas/current
    ```

---

## 5. Endpoints de Salud (/api/health)
**Objetivo:** Validar que la aplicación responde correctamente en ambos entornos.

*   **Qué capturar:** El navegador o una herramienta como Postman mostrando la respuesta JSON del endpoint de salud.
*   **Staging:** `http://192.168.1.6/api/health`
*   **Producción:** `http://192.168.1.7/api/health`
*   **Captura:**
    > ![Captura Health Check](ruta/a/tu/captura_health.png)

---

## 6. Logs del Backend (Contexto de Release)
**Objetivo:** Verificar que la aplicación está registrando eventos correctamente tras el despliegue.

*   **Cómo obtenerlo:** En el servidor, navega a la carpeta de la release actual y visualiza los logs de Laravel:
    ```bash
    tail -n 50 /var/www/comprasventas/current/storage/logs/laravel.log
    ```
*   **Qué capturar:** La salida de la terminal donde se vean los últimos registros. Es ideal si se ve alguna entrada relacionada con las migraciones o el inicio de la aplicación.
*   **Captura:**
    > ![Captura Logs](ruta/a/tu/captura_logs.png)

---

## Instrucciones para el Desarrollador (Cómo sacar las capturas)

1.  **GitHub Actions:** Usa `Win + Shift + S` (Windows) para recortar solo el área de los jobs del pipeline. Asegúrate de que el nombre del commit y el ID de la ejecución sean visibles.
2.  **Terminal (SSH):** Usa un cliente como PuTTY, PowerShell o la terminal de VS Code. Ejecuta los comandos mencionados arriba y captura la ventana completa para dar contexto de que estás dentro del servidor.
3.  **Navegador:** Abre las URLs de salud. Si no tienes un endpoint `/api/health` creado, puedes usar la página de inicio o crear una ruta simple en `routes/api.php` que devuelva `['status' => 'ok']`.
4.  **Organización:** Guarda todas las imágenes en una carpeta llamada `docs/evidencias/` para mantener el repositorio limpio.
