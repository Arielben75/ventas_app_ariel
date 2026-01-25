<?php

namespace Tests\Unit;

use App\Services\AuditLogger;
use PHPUnit\Framework\TestCase;

class AuditLoggerTest extends TestCase
{
    private AuditLogger $auditLogger;

    protected function setUp(): void
    {
        parent::setUp();
        $this->auditLogger = new AuditLogger;
    }

    public function test_audit_logger_can_be_instantiated(): void
    {
        $this->assertInstanceOf(AuditLogger::class, $this->auditLogger);
    }

    public function test_log_method_exists(): void
    {
        $this->assertTrue(method_exists($this->auditLogger, 'log'));
    }

    public function test_get_logs_returns_array(): void
    {
        $logs = $this->auditLogger->getLogs();
        $this->assertIsArray($logs);
    }

    public function test_clear_logs_returns_void(): void
    {
        $result = $this->auditLogger->clearLogs();
        $this->assertNull($result);
    }
}
