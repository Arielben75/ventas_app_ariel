<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpFoundation\Response;

class LogContext
{
    /**
     * Handle an incoming request and add context to all logs.
     *
     * @param  \Closure(\Illuminate\Http\Request): (\Symfony\Component\HttpFoundation\Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        // Get deployment version from config or environment
        $version = config('app.version', env('APP_VERSION', 'unknown'));

        // Get environment (staging, production, local)
        $environment = config('app.env', 'unknown');

        // Get authenticated user ID if available
        $userId = $request->user()?->id ?? 'guest';

        // Add global log context
        Log::shareContext([
            'version' => $version,
            'environment' => $environment,
            'user_id' => $userId,
            'request_id' => $request->header('X-Request-ID', uniqid('req_', true)),
            'ip' => $request->ip(),
            'url' => $request->fullUrl(),
            'method' => $request->method(),
        ]);

        return $next($request);
    }
}
