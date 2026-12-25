-- ============================================================================
-- PROYECTO: PROY-PANOL-VOZ-DB-001 - Smart Pañol: Asistente con Trazabilidad por Voz
-- ARCHIVO: 03_poblado_hechos.sql (Versión Blindada para AlwaysData)
-- MOTOR: MySQL 8.0+ / MariaDB (phpMyAdmin compatible)
-- TIPO DE SISTEMA: Data Warehouse Dimensional (Poblado de Tablas de Hechos)
-- AUTOR: Rol B - Data Engineer & DBA (Reinaldo)
-- DESCRIPCIÓN: Script de carga para las 2 tablas de hechos (Movimientos y Taller).
--              Garantiza estricta coherencia de negocio:
--              1. Cero solapamiento temporal de préstamos sobre la misma máquina.
--              2. Despacho exclusivo a operarios con ART HABILITADO.
--              3. Inyección controlada de las 5 anomalías operativas (AN-01 a AN-05).
--              4. Soporte para los 3 ejes analíticos: Picos matutinos (07:30-08:30)
--                 y vespertinos (16:30-17:30), severidades (Leve a Crítica),
--                 herramientas dormidas (>72h) y balance de horómetros (>100h).
-- ============================================================================

-- ⚠️ PREVENTIVO: Se eliminó USE (ya estás en la BD correcta)
-- ⚠️ PREVENTIVO: Se eliminó SET time_zone (falla en AlwaysData)

SET FOREIGN_KEY_CHECKS = 0;
SET NAMES utf8mb4;

-- ----------------------------------------------------------------------------
-- LIMPIEZA SEGURA (DELETE en lugar de TRUNCATE para evitar error #1701)
-- ----------------------------------------------------------------------------
DELETE FROM `fact_prestamos_movimientos`;
DELETE FROM `fact_mantenimiento_taller`;

ALTER TABLE `fact_prestamos_movimientos` AUTO_INCREMENT = 1;
ALTER TABLE `fact_mantenimiento_taller` AUTO_INCREMENT = 1;

-- ============================================================================
-- 1. POBLADO: fact_prestamos_movimientos (Hecho Granular de Salidas y Entradas)
-- ============================================================================
-- Reglas de Negocio:
--  - Operario 5 (Raúl Benítez, legajo 1015) NO tiene préstamos activos (AN-02: SUSPENDIDO_MEDICO).
--  - Herramienta 16 (NIV-01) enciende AN-05 (Ociosa > 72 hs en Torre A).
--  - Hora pico matutina: 07:30-08:30 (sk_hora entre 730 y 830).
--  - Hora pico de devoluciones vespertinas: 16:30-17:30 (sk_hora entre 1630 y 1730).
-- ----------------------------------------------------------------------------

INSERT INTO `fact_prestamos_movimientos` (
    `sk_movimiento`, `sk_fecha_salida`, `sk_hora_salida`, `sk_fecha_devolucion`, `sk_hora_devolucion`,
    `sk_herramienta`, `sk_operario`, `sk_sector`, `sk_fase`,
    `horas_prestamo_total`, `horas_en_uso_estimadas`, `horas_ociosas_en_sector`, `demora_devolucion_horas`,
    `duracion_audio_segundos`, `confianza_asr_pct`,
    `costo_amortizacion_equipo_ars`,
    `estado_movimiento`, `es_devolucion_tardia`, `es_herramienta_ociosa`
) VALUES
-- HISTÓRICO SEMANA 1 (13 al 17 Octubre 2026 - Concluidos con éxito)
(1,  20261013, 730, 20261013, 1630, 1,  3, 2, 2,  9.00,  8.00, 1.00, 0.00, 2.50, 98.70, 2910.00, 'CERRADO', 0, 0),
(2,  20261013, 745, 20261013, 1645, 4,  4, 2, 2,  9.00,  8.00, 1.00, 0.00, 3.10, 97.40, 6075.00, 'CERRADO', 0, 0),
(3,  20261013, 800, 20261013, 1700, 6,  7, 4, 3,  9.00,  8.00, 1.00, 0.00, 2.15, 99.10, 1387.50, 'CERRADO', 0, 0),
(4,  20261014, 735, 20261014, 1630, 8,  8, 4, 3,  8.92,  8.00, 0.92, 0.00, 2.45, 96.50, 2170.52, 'CERRADO', 0, 0),
(5,  20261014, 750, 20261014, 1700, 14, 3, 2, 2,  9.17,  8.00, 1.17, 0.00, 2.80, 98.10, 3005.10, 'CERRADO', 0, 0),
(6,  20261014, 815, 20261014, 1730, 19, 12, 6, 5, 9.25,  8.00, 1.25, 0.25, 2.90, 97.80, 2146.00, 'CERRADO', 1, 0),
(7,  20261015, 730, 20261015, 1645, 1,  4, 2, 2,  9.25,  8.00, 1.25, 0.00, 2.30, 98.90, 2991.00, 'CERRADO', 0, 0),
(8,  20261015, 740, 20261015, 1700, 7,  7, 3, 4,  9.33,  8.00, 1.33, 0.00, 2.70, 96.90, 1438.38, 'CERRADO', 0, 0),
(9,  20261015, 805, 20261015, 1630, 11, 10, 5, 5, 8.42,  8.00, 0.42, 0.00, 3.40, 95.80, 2610.20, 'CERRADO', 0, 0),
(10, 20261016, 730, 20261016, 1700, 2,  3, 3, 2,  9.50,  8.00, 1.50, 0.00, 2.40, 98.20, 3072.00, 'CERRADO', 0, 0),
(11, 20261016, 810, 20261016, 1645, 17, 8, 4, 4,  8.58,  8.00, 0.58, 0.00, 2.60, 97.30,  886.60, 'CERRADO', 0, 0),

-- HISTÓRICO SEMANA 2 (20 al 24 Octubre 2026 - Con Incidente Crítico AN-03)
(12, 20261020, 745, 20261020, 1650, 1,  3, 2, 2,  9.08,  8.00, 1.08, 0.00, 2.85, 98.40, 2936.00, 'CERRADO', 0, 0),
(13, 20261020, 810, 20261020, 1705, 3,  7, 4, 4,  8.92,  8.00, 0.92, 0.05, 2.40, 96.80, 2884.00, 'CERRADO', 1, 0),
(14, 20261021, 735, 20261021, 1625, 6,  6, 4, 4,  8.83,  8.00, 0.83, 0.00, 2.20, 99.00, 1361.30, 'CERRADO', 0, 0),
(15, 20261021, 800, 20261021, 1530, 10, 10, 6, 5, 7.50,  8.00, 0.00, 0.00, 3.60, 99.10, 2325.00, 'CERRADO', 0, 0),
(16, 20261021, 820, 20261021, 1700, 14, 4, 2, 2,  8.67,  8.00, 0.67, 0.00, 2.50, 97.60, 2841.00, 'CERRADO', 0, 0),

-- PRÉSTAMO ANOMALÍA AN-05 (22 de Octubre: NIV-01 despachado a Torre A, nunca devuelto > 72 hs)
(17, 20261022, 800, NULL,     NULL, 16, 8, 5, 4, 72.00,  8.00, 64.00, 64.00, 2.65, 96.20, 18720.00, 'VENCIDO', 1, 1),

-- ESTADO ACTUAL OPERATIVO (Semana Activa: 25 Octubre 2026)
(18, 20261025, 740, NULL,     NULL, 2,  3, 3, 2,  8.00,  8.00, 0.00, 0.00, 2.10, 97.90, 2586.67, 'ABIERTO', 0, 0),
(19, 20261025, 805, NULL,     NULL, 5,  4, 2, 2,  7.50,  8.00, 0.00, 0.00, 2.45, 98.30, 5062.50, 'ABIERTO', 0, 0),
(20, 20261025, 815, NULL,     NULL, 9,  7, 4, 3,  7.30,  8.00, 0.00, 0.00, 2.25, 97.10, 1776.33, 'ABIERTO', 0, 0),
(21, 20261025, 750, NULL,     NULL, 12, 3, 2, 2,  8.00,  8.00, 0.00, 0.00, 2.65, 98.20, 1344.00, 'ABIERTO', 0, 0),
(22, 20261025, 820, NULL,     NULL, 15, 4, 2, 2,  7.20,  8.00, 0.00, 0.00, 2.70, 97.50, 2360.00, 'ABIERTO', 0, 0),
(23, 20261025, 830, NULL,     NULL, 19, 12, 6, 6,  7.00,  8.00, 0.00, 0.00, 2.90, 98.80, 1624.00, 'ABIERTO', 0, 0),

-- PRÉSTAMOS ADICIONALES DE CIERRE REGULAR (Octubre 26 y 27)
(24, 20261026, 735, 20261026, 1640, 1,  3, 2, 2,  9.08,  8.00, 1.08, 0.00, 2.35, 98.60, 2936.00, 'CERRADO', 0, 0),
(25, 20261026, 745, 20261026, 1715, 7,  6, 3, 4,  9.50,  8.00, 1.50, 0.25, 2.50, 97.20, 1464.58, 'CERRADO', 1, 0),
(26, 20261027, 800, 20261027, 1630, 8,  7, 4, 3,  8.50,  8.00, 0.50, 0.00, 2.40, 96.90, 2068.33, 'CERRADO', 0, 0),
(27, 20261027, 810, 20261027, 1700, 14, 4, 2, 2,  8.83,  8.00, 0.83, 0.00, 2.60, 98.40, 2893.41, 'CERRADO', 0, 0);

-- ============================================================================
-- 2. POBLADO: fact_mantenimiento_taller (Hecho de Averías, Desgaste y Costos)
-- ============================================================================
-- Contiene las 5 severidades técnicas requeridas para el Gráfico de Dona (Pregunta 3.2):
--  - Orden 1: AN-03 Avería Crítica de Sensitiva MAKITA SEN-01 (Severidad CRITICA)
--  - Orden 2: Mecánica / Rotura de engranaje en Demoledor DeWalt DEM-01 (Severidad GRAVE)
--  - Orden 3: Desgaste Normal / Carbones y engrase en Amoladora DeWalt AMO-02 (Severidad MODERADA)
--  - Orden 4: Desgaste Preventivo de tambor en Hormigonera Menegotti HOR-02 (Severidad MODERADA)
--  - Orden 5: Calibración óptica de prisma en Nivel Láser DeWalt NIV-02 (Severidad LEVE)
-- ----------------------------------------------------------------------------

INSERT INTO `fact_mantenimiento_taller` (
    `sk_orden_mantenimiento`, `sk_fecha_ingreso`, `sk_fecha_egreso`,
    `sk_herramienta`, `sk_operario_informante`, `sk_sector_incidente`, `sk_tipo_falla`,
    `horas_acumuladas_al_fallar`, `tiempo_inmovilizada_taller_horas`,
    `costo_repuestos_ars`, `costo_mano_obra_mecanico_ars`, `costo_total_reparacion_ars`,
    `tipo_intervencion`, `fue_falla_critica`, `fue_preventivo_horometro`, `resolucion_reparacion`
) VALUES
-- 1. Falla CRÍTICA (AN-03): Sensitiva SEN-01 quemada por chispas colectores (En taller esperando repuestos)
(1, 20261021, NULL,     10, 10, 6, 1, 95.00,  96.00, 68500.00, 25000.00, 93500.00, 'CORRECTIVO_AVERIA', 1, 0, 'ESPERANDO_REPUESTOS'),

-- 2. Falla GRAVE: Demoledor DEM-01 engranaje de impacto desgastado
(2, 20260905, 20260908, 4,  4,  2, 2, 70.00,  72.00, 45000.00, 20000.00, 65000.00, 'CORRECTIVO_MECANICO', 0, 0, 'FINALIZADA_ALTA'),

-- 3. Falla MODERADA: Amoladora AMO-02 cambio preventivo de carbones y rodamientos
(3, 20260918, 20260919, 7,  7,  3, 3, 85.00,  24.00, 18000.00, 12000.00, 30000.00, 'PREVENTIVO_PROGRAMADO', 0, 1, 'FINALIZADA_ALTA'),

-- 4. Falla MODERADA: Hormigonera HOR-02 ajuste de correa y corona dentada
(4, 20260812, 20260814, 13, 3,  2, 4, 90.00,  48.00, 15000.00, 10000.00, 25000.00, 'PREVENTIVO_PROGRAMADO', 0, 1, 'FINALIZADA_ALTA'),

-- 5. Falla LEVE: Nivel Láser NIV-02 calibración de sensor autonivelante
(5, 20260925, 20260926, 17, 8,  4, 5, 20.00,  24.00,  8000.00,  7000.00, 15000.00, 'CALIBRACION_OPTICA', 0, 0, 'FINALIZADA_ALTA');

-- ============================================================================
-- CIERRE Y VERIFICACIÓN SEGURA
-- ============================================================================
SET FOREIGN_KEY_CHECKS = 1;

-- Verificación final (sin information_schema)
SELECT 'fact_prestamos_movimientos' AS tabla, COUNT(*) AS registros FROM `fact_prestamos_movimientos`
UNION ALL SELECT 'fact_mantenimiento_taller', COUNT(*) FROM `fact_mantenimiento_taller`;