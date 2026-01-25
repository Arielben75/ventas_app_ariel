<?php

namespace Tests\Feature;

use Tests\TestCase;

class HealthCheckTest extends TestCase
{
    public function test_health_endpoint_returns_ok_status(): void
    {
        $response = $this->getJson('/api/health');

        $response->assertStatus(200)
            ->assertJsonStructure([
                'status',
                'timestamp',
                'app' => [
                    'name',
                    'env',
                    'debug',
                    'version',
                ],
                'checks' => [
                    'db' => ['ok', 'duration_ms'],
                    'cache' => ['ok', 'duration_ms'],
                    'storage' => ['ok', 'duration_ms'],
                    'queue' => ['ok'],
                ],
            ])
            ->assertJson(['status' => 'ok']);
    }

    public function test_health_endpoint_has_timestamp(): void
    {
        $response = $this->getJson('/api/health');

        $response->assertStatus(200);
        $this->assertNotNull($response->json('timestamp'));
    }

    public function test_health_endpoint_includes_version(): void
    {
        $response = $this->getJson('/api/health');

        $response->assertStatus(200)
            ->assertJsonPath('app.version', config('app.version', '1.0.1'));
    }
}
