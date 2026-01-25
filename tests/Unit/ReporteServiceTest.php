<?php

namespace Tests\Unit;

use App\Services\ReporteService;
use PHPUnit\Framework\TestCase;

class ReporteServiceTest extends TestCase
{
    private ReporteService $reporteService;

    protected function setUp(): void
    {
        parent::setUp();
        $this->reporteService = new ReporteService;
    }

    public function test_reporte_service_can_be_instantiated(): void
    {
        $this->assertInstanceOf(ReporteService::class, $this->reporteService);
    }

    public function test_has_generate_reporte_method(): void
    {
        $this->assertTrue(method_exists($this->reporteService, 'generateReporte'));
    }

    public function test_has_format_reporte_method(): void
    {
        $this->assertTrue(method_exists($this->reporteService, 'formatReporte'));
    }

    public function test_has_validate_reporte_data_method(): void
    {
        $this->assertTrue(method_exists($this->reporteService, 'validateReporteData'));
    }
}
