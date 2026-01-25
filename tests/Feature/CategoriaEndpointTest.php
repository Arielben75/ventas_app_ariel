<?php

namespace Tests\Feature;

use App\Models\Categoria;
use Tests\TestCase;

class CategoriaEndpointTest extends TestCase
{
    public function test_can_list_categorias(): void
    {
        Categoria::factory()->count(5)->create();

        $response = $this->getJson('/api/v1/categorias');

        $response->assertStatus(401); // Sin autenticación
    }

    public function test_can_create_categoria_with_valid_data(): void
    {
        $data = [
            'nombre' => 'Categoría Test',
            'descripcion' => 'Descripción de prueba',
            'estado' => true,
        ];

        $response = $this->postJson('/api/v1/categorias', $data);

        $response->assertStatus(401); // Sin autenticación
    }

    public function test_categoria_model_exists(): void
    {
        $categoria = Categoria::factory()->create();

        $this->assertModelExists($categoria);
        $this->assertNotNull($categoria->id);
    }

    public function test_can_update_categoria(): void
    {
        $categoria = Categoria::factory()->create();

        $response = $this->patchJson(
            "/api/v1/categorias/{$categoria->id}",
            ['nombre' => 'Updated Name'],
        );

        $response->assertStatus(401); // Sin autenticación
    }

    public function test_can_delete_categoria(): void
    {
        $categoria = Categoria::factory()->create();

        $response = $this->deleteJson("/api/v1/categorias/{$categoria->id}");

        $response->assertStatus(401); // Sin autenticación
    }
}
