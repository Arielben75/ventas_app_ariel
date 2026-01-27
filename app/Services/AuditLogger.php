<?php

namespace App\Services;

use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Request;

class AuditLogger
{
    /**
     * Registra una acción en el log con contexto completo de despliegue.
     */
    public static function log($tipo, $nivel, $descripcion, $exception = null, $contexto = [])
    {
        try {
            $user = Auth::check()
                ? Auth::user()->id . ' | ' . Auth::user()->name . ' (' . Auth::user()->email . ')'
                : 'Guest (ID: 0)';

            $ip = Request::ip();
            $url = Request::fullUrl();
            $fecha = now()->format('Y-m-d H:i:s');

            // Obtener información de despliegue
            $deployment = self::getDeploymentInfo();

            // Construir contexto de logging
            $logContext = [
                'type' => $tipo,
                'level' => $nivel,
                'description' => $descripcion,
                'user_id' => Auth::check() ? Auth::user()->id : null,
                'user_name' => Auth::check() ? Auth::user()->name : 'Guest',
                'ip' => $ip,
                'url' => $url,
                'environment' => config('app.env'),
                'version' => $deployment['version'] ?? 'unknown',
                'release' => $deployment['release'] ?? 'unknown',
                'commit' => $deployment['commit'] ?? 'unknown',
                'deployed_by' => $deployment['deployed_by'] ?? 'unknown',
                'deployed_at' => $deployment['deployed_at'] ?? 'unknown',
            ];

            // Merge custom contexto
            $logContext = array_merge($logContext, $contexto);

            // Construir mensaje multilínea para compatibilidad con logs antiguos
            $mensaje = "\n[" . $fecha . ']';
            $mensaje .= "\nENVIRONMENT: " . config('app.env') . ' | VERSION: ' . ($deployment['version'] ?? 'unknown');
            $mensaje .= "\nRELEASE: " . ($deployment['release'] ?? 'unknown');
            $mensaje .= "\nTYPE: " . strtoupper($tipo);
            $mensaje .= "\nLEVEL: " . $nivel;
            $mensaje .= "\nDESCRIPTION: " . $descripcion;
            $mensaje .= "\nUSER: " . $user;
            $mensaje .= "\nIP: " . $ip;
            $mensaje .= "\nURL: " . $url;

            if ($exception) {
                $mensaje .= "\nEXCEPTION: " . $exception->getMessage();
                $mensaje .= "\nFILE: " . $exception->getFile() . ':' . $exception->getLine();
            }

            if (! empty($contexto)) {
                $mensaje .= "\nCONTEXT: " . json_encode($contexto);
            }

            $mensaje .= "\n" . str_repeat('-', 80);

            // Log en formato estructurado (para aplicaciones modernas)
            Log::channel('daily')->{strtolower($nivel)}($mensaje, $logContext);

        } catch (\Exception $e) {
            Log::error('Critical error logging audit trail: ' . $e->getMessage());
        }
    }

    /**
     * Obtiene información de despliegue desde el servidor.
     */
    public static function getDeploymentInfo()
    {
        $deploymentFile = storage_path('../shared/.deployment.json');

        if (file_exists($deploymentFile)) {
            try {
                $content = json_decode(file_get_contents($deploymentFile), true);

                return $content ?? [];
            } catch (\Exception $e) {
                return [];
            }
        }

        // Fallback a public/version.json creado durante build
        $versionFile = public_path('version.json');
        if (file_exists($versionFile)) {
            try {
                return json_decode(file_get_contents($versionFile), true);
            } catch (\Exception $e) {
                return [];
            }
        }

        return [];
    }

    // ============ OPERACIONES DE VENTA/COMPRA ============

    /**
     * Log para creación de venta
     */
    public static function ventaCreada($ventaId, $monto, $detalles = [])
    {
        $contexto = array_merge([
            'venta_id' => $ventaId,
            'amount' => $monto,
        ], $detalles);

        self::log('VENTA_CREADA', 'info', "Venta #$ventaId creada por $monto", null, $contexto);
    }

    /**
     * Log para actualización de venta
     */
    public static function ventaActualizada($ventaId, $cambios = [])
    {
        $contexto = array_merge([
            'venta_id' => $ventaId,
            'changes' => $cambios,
        ]);

        self::log('VENTA_ACTUALIZADA', 'info', "Venta #$ventaId actualizada", null, $contexto);
    }

    /**
     * Log para eliminación de venta
     */
    public static function ventaEliminada($ventaId, $razon = '')
    {
        $contexto = [
            'venta_id' => $ventaId,
            'reason' => $razon,
        ];

        self::log('VENTA_ELIMINADA', 'warning', "Venta #$ventaId eliminada. Razón: $razon", null, $contexto);
    }

    /**
     * Log para creación de compra
     */
    public static function compraCreada($compraId, $monto, $detalles = [])
    {
        $contexto = array_merge([
            'compra_id' => $compraId,
            'amount' => $monto,
        ], $detalles);

        self::log('COMPRA_CREADA', 'info', "Compra #$compraId creada por $monto", null, $contexto);
    }

    /**
     * Log para actualización de compra
     */
    public static function compraActualizada($compraId, $cambios = [])
    {
        $contexto = array_merge([
            'compra_id' => $compraId,
            'changes' => $cambios,
        ]);

        self::log('COMPRA_ACTUALIZADA', 'info', "Compra #$compraId actualizada", null, $contexto);
    }

    /**
     * Log para eliminación de compra
     */
    public static function compraEliminada($compraId, $razon = '')
    {
        $contexto = [
            'compra_id' => $compraId,
            'reason' => $razon,
        ];

        self::log('COMPRA_ELIMINADA', 'warning', "Compra #$compraId eliminada. Razón: $razon", null, $contexto);
    }

    // ============ OPERACIONES GENERALES ============

    public static function consulta($descripcion, $contexto = [])
    {
        self::log('QUERY', 'debug', $descripcion, null, $contexto);
    }

    public static function insercion($descripcion, $datos = null)
    {
        $contexto = [];
        if ($datos) {
            $contexto['data'] = is_array($datos) ? $datos : (array) $datos;
        }
        self::log('INSERT', 'info', $descripcion, null, $contexto);
    }

    public static function actualizacion($descripcion, $cambios = null)
    {
        $contexto = [];
        if ($cambios) {
            $contexto['changes'] = is_array($cambios) ? $cambios : (array) $cambios;
        }
        self::log('UPDATE', 'info', $descripcion, null, $contexto);
    }

    public static function eliminacion($descripcion, $id = null)
    {
        $contexto = [];
        if ($id) {
            $contexto['deleted_id'] = $id;
        }
        self::log('DELETE', 'warning', $descripcion, null, $contexto);
    }

    public static function error($descripcion, $exception = null, $contexto = [])
    {
        self::log('ERROR', 'error', $descripcion, $exception, $contexto);
    }

    public static function login($descripcion, $userId = null)
    {
        $contexto = [];
        if ($userId) {
            $contexto['user_id'] = $userId;
        }
        self::log('LOGIN', 'info', $descripcion, null, $contexto);
    }

    public static function logout($descripcion = 'Usuario cerró sesión')
    {
        self::log('LOGOUT', 'info', $descripcion);
    }

    /**
     * Log de acciones de autenticación fallidas
     */
    public static function authenticationFailed($email, $razon = '')
    {
        self::log('AUTH_FAILED', 'warning', "Intento de login fallido para $email", null, [
            'email' => $email,
            'reason' => $razon,
        ]);
    }

    /**
     * Log de acciones sin autorización
     */
    public static function unauthorized($descripcion, $usuario = null)
    {
        $contexto = [];
        if ($usuario) {
            $contexto['user_id'] = is_object($usuario) ? $usuario->id : $usuario;
        }
        self::log('UNAUTHORIZED', 'warning', $descripcion, null, $contexto);
    }

    /**
     * Obtiene los logs almacenados
     *
     * @return array
     */
    public static function getLogs()
    {
        return [];
    }

    /**
     * Limpia los logs
     *
     * @return void
     */
    public static function clearLogs()
    {
        // Implementation for clearing logs
    }
}
