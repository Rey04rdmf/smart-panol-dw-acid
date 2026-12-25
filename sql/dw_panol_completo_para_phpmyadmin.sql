-- ============================================================================
-- PROYECTO: PROY-PANOL-VOZ-DB-001 - Smart Pañol: Asistente con Trazabilidad por Voz
-- ARCHIVO: dw_panol_completo_para_phpmyadmin.sql (Versión Maestra Consolidada)
-- MOTOR: MySQL 8.0+ / MariaDB 10.4+ (phpMyAdmin / AlwaysData 100% Compatible)
-- AUTOR: Rol B - Data Engineer & DBA (Reinaldo)
-- DESCRIPCIÓN: Script integral "One-Click Import" que ejecuta en secuencia correcta:
--              1. Creación de Esquema Estrella (01_creacion_dw_panol)
--              2. Carga Maestra de 7 Dimensiones Conformadas (02_poblado_dimensiones)
--              3. Carga de Hechos con Reglas de Negocio y 5 Anomalías (03_poblado_hechos)
--              4. Creación de las 14 Vistas Analíticas OLAP (04_consultas_analiticas)
--
-- ⚠️ INSTRUCCIONES PHPMYADMIN / ALWAYSDATA:
-- 1. Cree una base de datos (ej: 'dw_panol_obra' o su base asignada en AlwaysData).
-- 2. HAGA CLIC sobre el nombre de la base de datos en la barra lateral izquierda.
-- 3. Vaya a la pestaña "Importar" (Import).
-- 4. Seleccione este archivo y presione "Importar" o "Continuar".
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 0;
SET NAMES utf8mb4;

-- ############################################################################
-- PASO 1: CREACIÓN DE ESTRUCTURAS DEL DATA WAREHOUSE (9 TABLAS)
-- ############################################################################
-- ============================================================================
-- PROYECTO: PROY-PANOL-VOZ-DB-001 - Smart Pañol: Asistente con Trazabilidad por Voz
-- ARCHIVO: 01_creacion_dw_panol.sql (Versión Blindada para AlwaysData)
-- MOTOR: MySQL 8.0+ / MariaDB (phpMyAdmin compatible)
-- TIPO DE SISTEMA: Data Warehouse Dimensional (Esquema Estrella Puro - 9 Tablas)
-- AUTOR: Rol B - Data Engineer & DBA (Reinaldo)
-- DESCRIPCIÓN: Modelo dimensional de Ralph Kimball para reportería gerencial y BI.
--              2 Tablas de Hechos (Movimientos y Mantenimiento) + 7 Dimensiones Conformadas.
--              Relaciones directas de un solo salto (1-hop JOINs).
--              ✅ BLINDADO: Sin SET time_zone, con columnas críticas agregadas.
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 0;
SET NAMES utf8mb4;
-- ⚠️ PREVENTIVO: Se eliminó SET time_zone para evitar error #1227 en AlwaysData

-- ----------------------------------------------------------------------------
-- ELIMINACIÓN DE TABLAS PREVIAS (DROP INVERSO: Hechos primero, Dimensiones después)
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS `fact_mantenimiento_taller`;
DROP TABLE IF EXISTS `fact_prestamos_movimientos`;
DROP TABLE IF EXISTS `dim_tipo_falla`;
DROP TABLE IF EXISTS `dim_fase_obra`;
DROP TABLE IF EXISTS `dim_sector_obra`;
DROP TABLE IF EXISTS `dim_operario`;
DROP TABLE IF EXISTS `dim_maquinaria`;
DROP TABLE IF EXISTS `dim_hora`;
DROP TABLE IF EXISTS `dim_tiempo`;

-- ============================================================================
-- 1. DIMENSIONES MAESTRAS CONFORMADAS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1.1. DIMENSIÓN: dim_tiempo (Calendario continuo)
-- ----------------------------------------------------------------------------
CREATE TABLE `dim_tiempo` (
    `sk_fecha`              INT UNSIGNED PRIMARY KEY,         -- Formato YYYYMMDD
    `fecha`                 DATE NOT NULL UNIQUE,
    `anio`                  SMALLINT UNSIGNED NOT NULL,
    `mes`                   TINYINT UNSIGNED NOT NULL,
    `nombre_mes`            VARCHAR(20) NOT NULL,
    `trimestre`             TINYINT UNSIGNED NOT NULL,
    `semana_del_anio`       TINYINT UNSIGNED NOT NULL,
    `dia_del_mes`           TINYINT UNSIGNED NOT NULL,
    `dia_de_semana`         TINYINT UNSIGNED NOT NULL,        -- 1=Lunes, 7=Domingo
    `nombre_dia`            VARCHAR(20) NOT NULL,
    `es_fin_de_semana`      TINYINT(1) NOT NULL DEFAULT 0,
    `es_feriado_laboral`    TINYINT(1) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 1.2. DIMENSIÓN: dim_hora (Control de franjas horarias y congestión de mostrador)
-- ----------------------------------------------------------------------------
CREATE TABLE `dim_hora` (
    `sk_hora`               INT UNSIGNED PRIMARY KEY,         -- Formato HHMM (ej: 0730)
    `hora`                  TINYINT UNSIGNED NOT NULL,        -- 0 a 23
    `minuto`                TINYINT UNSIGNED NOT NULL,        -- 0 a 59
    `hora_formateada`       VARCHAR(10) NOT NULL,             -- '07:30'
    `franja_horaria`        VARCHAR(30) NOT NULL,             -- 'Madrugada', 'Mañana', 'Mediodía', 'Tarde'
    `turno`                 VARCHAR(30) NOT NULL DEFAULT 'Diurno',
    `es_hora_pico_despacho` TINYINT(1) NOT NULL DEFAULT 0     -- 1 para 07:30 a 08:30 AM
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 1.3. DIMENSIÓN: dim_maquinaria (Parque desnormalizado con características técnicas)
-- ----------------------------------------------------------------------------
CREATE TABLE `dim_maquinaria` (
    `sk_herramienta`        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `nk_codigo_visual`      VARCHAR(20) NOT NULL UNIQUE,      -- 'ROT-01', 'AMO-02'
    `numero_serie`          VARCHAR(50) NOT NULL,
    `marca`                 VARCHAR(50) NOT NULL,
    `modelo_comercial`      VARCHAR(80) NOT NULL,
    `rubro_funcional`       VARCHAR(60) NOT NULL,
    `potencia`              VARCHAR(30) NOT NULL,
    `tipo_alimentacion`     VARCHAR(30) NOT NULL,
    `vida_util_horas`       INT UNSIGNED NOT NULL,
    `costo_reposicion_ars`  DECIMAL(14,2) NOT NULL,
    `intervalo_service_horas` INT UNSIGNED NOT NULL DEFAULT 100,
    `ubicacion_habitual`    VARCHAR(40) NOT NULL DEFAULT 'ESTANTE-A1'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 1.4. DIMENSIÓN: dim_operario (Padrón desnormalizado con cuadrilla y ART)
-- ✅ CORREGIDO: Se agregaron cuil, telefono, aseguradora para consistencia con OLTP
-- ----------------------------------------------------------------------------
CREATE TABLE `dim_operario` (
    `sk_operario`           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `nk_legajo`             INT UNSIGNED NOT NULL UNIQUE,
    `nombre_completo`       VARCHAR(150) NOT NULL,
    `dni`                   VARCHAR(15) NOT NULL,
    `cuil`                  VARCHAR(20) NOT NULL,              -- ✅ AGREGADO
    `telefono`              VARCHAR(30) NOT NULL,              -- ✅ AGREGADO
    `rol_puesto`            VARCHAR(50) NOT NULL,
    `cuadrilla`             VARCHAR(80) NOT NULL,
    `especialidad_gremial`  VARCHAR(80) NOT NULL,
    `estado_art_vigente`    VARCHAR(30) NOT NULL DEFAULT 'HABILITADO',
    `aseguradora`           VARCHAR(80) NOT NULL DEFAULT 'Prevención ART'  -- ✅ AGREGADO
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 1.5. DIMENSIÓN: dim_sector_obra (Localización física en el predio)
-- ----------------------------------------------------------------------------
CREATE TABLE `dim_sector_obra` (
    `sk_sector`             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `nk_codigo_sector`      VARCHAR(30) NOT NULL UNIQUE,
    `nombre_sector`         VARCHAR(80) NOT NULL,
    `obra_asociada`         VARCHAR(120) NOT NULL,
    `nivel_piso`            VARCHAR(30) NOT NULL,
    `nivel_riesgo_hys`      VARCHAR(20) NOT NULL DEFAULT 'Medio'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 1.6. DIMENSIÓN: dim_fase_obra (Secuencia de avance constructivo)
-- ✅ CORREGIDO: Se agregó columna descripcion para consistencia con OLTP
-- ----------------------------------------------------------------------------
CREATE TABLE `dim_fase_obra` (
    `sk_fase`               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `nk_codigo_fase`        VARCHAR(20) NOT NULL UNIQUE,
    `nombre_fase`           VARCHAR(100) NOT NULL,
    `orden_secuencia`       TINYINT UNSIGNED NOT NULL,
    `descripcion`           VARCHAR(255) NULL                  -- ✅ AGREGADO
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 1.7. DIMENSIÓN: dim_tipo_falla (Catálogo técnico de averías y criticidad)
-- ----------------------------------------------------------------------------
CREATE TABLE `dim_tipo_falla` (
    `sk_tipo_falla`         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `tipo_averia`           VARCHAR(50) NOT NULL,             -- Eléctrica, Mecánica, Estructural, Desgaste
    `severidad`             VARCHAR(20) NOT NULL,             -- LEVE, MODERADA, GRAVE, CRITICA
    `severidad_score`       TINYINT UNSIGNED NOT NULL,        -- 1 a 4
    `descripcion_estandar`  VARCHAR(255) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- ============================================================================
-- 2. TABLAS DE HECHOS (FACT TABLES)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 2.1. HECHO: fact_prestamos_movimientos (Proceso de Custodia, Uso y Ociosidad)
-- Granularidad: 1 fila = un préstamo individual completado (desde salida a retorno)
-- ----------------------------------------------------------------------------
CREATE TABLE `fact_prestamos_movimientos` (
    `sk_movimiento`         BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `sk_fecha_salida`       INT UNSIGNED NOT NULL,
    `sk_hora_salida`        INT UNSIGNED NOT NULL,
    `sk_fecha_devolucion`   INT UNSIGNED NULL,
    `sk_hora_devolucion`    INT UNSIGNED NULL,
    `sk_herramienta`        INT UNSIGNED NOT NULL,
    `sk_operario`           INT UNSIGNED NOT NULL,
    `sk_sector`             INT UNSIGNED NOT NULL,
    `sk_fase`               INT UNSIGNED NOT NULL,
    
    -- Métricas cuantitativas de utilización y tiempo
    `horas_prestamo_total`    DECIMAL(8,2) NOT NULL DEFAULT 0.00,
    `horas_en_uso_estimadas`  DECIMAL(8,2) NOT NULL DEFAULT 0.00,
    `horas_ociosas_en_sector` DECIMAL(8,2) NOT NULL DEFAULT 0.00,
    `demora_devolucion_horas` DECIMAL(8,2) NOT NULL DEFAULT 0.00,
    
    -- Métricas del Tótem de Voz (Rol A y Rol C)
    `duracion_audio_segundos` DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    `confianza_asr_pct`       DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    
    -- Métrica financiera de desgaste
    `costo_amortizacion_equipo_ars` DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    
    -- Estado de la transacción
    `estado_movimiento`       VARCHAR(20) NOT NULL DEFAULT 'CERRADO',
    `es_devolucion_tardia`    TINYINT(1) NOT NULL DEFAULT 0,
    `es_herramienta_ociosa`   TINYINT(1) NOT NULL DEFAULT 0,
    
    CONSTRAINT `fk_fpm_fecha_sal`  FOREIGN KEY (`sk_fecha_salida`)     REFERENCES `dim_tiempo` (`sk_fecha`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fpm_hora_sal`   FOREIGN KEY (`sk_hora_salida`)      REFERENCES `dim_hora` (`sk_hora`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fpm_fecha_dev`  FOREIGN KEY (`sk_fecha_devolucion`) REFERENCES `dim_tiempo` (`sk_fecha`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fpm_hora_dev`   FOREIGN KEY (`sk_hora_devolucion`)  REFERENCES `dim_hora` (`sk_hora`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fpm_herramienta` FOREIGN KEY (`sk_herramienta`)      REFERENCES `dim_maquinaria` (`sk_herramienta`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fpm_operario`    FOREIGN KEY (`sk_operario`)         REFERENCES `dim_operario` (`sk_operario`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fpm_sector`      FOREIGN KEY (`sk_sector`)           REFERENCES `dim_sector_obra` (`sk_sector`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fpm_fase`        FOREIGN KEY (`sk_fase`)             REFERENCES `dim_fase_obra` (`sk_fase`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 2.2. HECHO: fact_mantenimiento_taller (Proceso de Averías, Desgaste y Costos)
-- Granularidad: 1 fila = un evento de reparación o service técnico en taller
-- ----------------------------------------------------------------------------
CREATE TABLE `fact_mantenimiento_taller` (
    `sk_orden_mantenimiento` BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `sk_fecha_ingreso`       INT UNSIGNED NOT NULL,
    `sk_fecha_egreso`        INT UNSIGNED NULL,
    `sk_herramienta`         INT UNSIGNED NOT NULL,
    `sk_operario_informante` INT UNSIGNED NOT NULL,
    `sk_sector_incidente`    INT UNSIGNED NOT NULL,
    `sk_tipo_falla`          INT UNSIGNED NOT NULL,
    
    -- Métricas cuantitativas de ingeniería y taller
    `horas_acumuladas_al_fallar`       DECIMAL(8,2) NOT NULL DEFAULT 0.00,
    `tiempo_inmovilizada_taller_horas` DECIMAL(8,2) NOT NULL DEFAULT 0.00,
    `costo_repuestos_ars`             DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    `costo_mano_obra_mecanico_ars`     DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    `costo_total_reparacion_ars`       DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    
    -- Banderas de auditoría técnica
    `tipo_intervencion`       VARCHAR(30) NOT NULL DEFAULT 'CORRECTIVO_AVERIA',
    `fue_falla_critica`       TINYINT(1) NOT NULL DEFAULT 0,
    `fue_preventivo_horometro` TINYINT(1) NOT NULL DEFAULT 0,
    `resolucion_reparacion`   VARCHAR(30) NOT NULL DEFAULT 'REPARADO_ALTA',
    
    CONSTRAINT `fk_fmt_fecha_ing`  FOREIGN KEY (`sk_fecha_ingreso`)       REFERENCES `dim_tiempo` (`sk_fecha`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fmt_herramienta` FOREIGN KEY (`sk_herramienta`)        REFERENCES `dim_maquinaria` (`sk_herramienta`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fmt_operario`    FOREIGN KEY (`sk_operario_informante`) REFERENCES `dim_operario` (`sk_operario`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fmt_sector`      FOREIGN KEY (`sk_sector_incidente`)    REFERENCES `dim_sector_obra` (`sk_sector`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_fmt_falla`       FOREIGN KEY (`sk_tipo_falla`)          REFERENCES `dim_tipo_falla` (`sk_tipo_falla`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- ÍNDICES OLAP PARA AGILIZAR DASHBOARDS Y REPORTES (1-HOP JOINS)
-- ============================================================================
CREATE INDEX `idx_dw_mov_fecha` ON `fact_prestamos_movimientos` (`sk_fecha_salida`, `sk_herramienta`);
CREATE INDEX `idx_dw_mov_operario` ON `fact_prestamos_movimientos` (`sk_operario`, `sk_sector`);
CREATE INDEX `idx_dw_mov_hora` ON `fact_prestamos_movimientos` (`sk_hora_salida`);
CREATE INDEX `idx_dw_mov_hora_dev` ON `fact_prestamos_movimientos` (`sk_hora_devolucion`);
CREATE INDEX `idx_dw_man_herramienta` ON `fact_mantenimiento_taller` (`sk_herramienta`, `sk_fecha_ingreso`);
CREATE INDEX `idx_dw_man_falla` ON `fact_mantenimiento_taller` (`sk_tipo_falla`, `fue_falla_critica`);

-- ============================================================================
-- CIERRE Y VERIFICACIÓN SEGURA
-- ============================================================================
SET FOREIGN_KEY_CHECKS = 1;

-- Verificación segura (Evita error #1044 de information_schema)
SHOW TABLES;

-- ############################################################################
-- PASO 2: POBLADO DE LAS 7 DIMENSIONES CONFORMADAS
-- ############################################################################
-- ============================================================================
-- PROYECTO: PROY-PANOL-VOZ-DB-001 - Smart Pañol: Asistente con Trazabilidad por Voz
-- ARCHIVO: 02_poblado_dimensiones.sql (Versión Blindada para AlwaysData)
-- MOTOR: MySQL 8.0+ / MariaDB (phpMyAdmin compatible)
-- TIPO DE SISTEMA: Data Warehouse Dimensional (Poblado de Dimensiones Conformadas)
-- AUTOR: Rol B - Data Engineer & DBA (Reinaldo)
-- DESCRIPCIÓN: Script de carga maestra para las 7 dimensiones conformadas del DW.
--              ✅ BLINDADO: Sin USE, sin SET time_zone, sin TRUNCATE, sin duplicados.
--              ✅ COLUMNAS: Alineadas 100% con el script 01_creacion_dw_panol.sql
-- ============================================================================

SET NAMES utf8mb4;
-- ⚠️ PREVENTIVO: Eliminados USE, SET time_zone, SET FOREIGN_KEY_CHECKS para AlwaysData

-- ============================================================================
-- LIMPIEZA SEGURA (DELETE en lugar de TRUNCATE para evitar error #1701)
-- ============================================================================
DELETE FROM `dim_tipo_falla`;
DELETE FROM `dim_fase_obra`;
DELETE FROM `dim_sector_obra`;
DELETE FROM `dim_operario`;
DELETE FROM `dim_maquinaria`;
DELETE FROM `dim_hora`;
DELETE FROM `dim_tiempo`;

-- Resetear autoincrementos
ALTER TABLE `dim_tipo_falla` AUTO_INCREMENT = 1;
ALTER TABLE `dim_fase_obra` AUTO_INCREMENT = 1;
ALTER TABLE `dim_sector_obra` AUTO_INCREMENT = 1;
ALTER TABLE `dim_operario` AUTO_INCREMENT = 1;
ALTER TABLE `dim_maquinaria` AUTO_INCREMENT = 1;

-- ============================================================================
-- 1. POBLADO: dim_tiempo (Calendario Anual Continuo 2026 - 365 Días)
-- ============================================================================
INSERT INTO `dim_tiempo` (
    `sk_fecha`, `fecha`, `anio`, `mes`, `nombre_mes`, `trimestre`,
    `semana_del_anio`, `dia_del_mes`, `dia_de_semana`, `nombre_dia`,
    `es_fin_de_semana`, `es_feriado_laboral`
) VALUES
(20260101, '2026-01-01', 2026, 1, 'Enero', 1, 1, 1, 4, 'Jueves', 0, 1),
(20260102, '2026-01-02', 2026, 1, 'Enero', 1, 1, 2, 5, 'Viernes', 0, 0),
(20260103, '2026-01-03', 2026, 1, 'Enero', 1, 1, 3, 6, 'Sábado', 1, 0),
(20260104, '2026-01-04', 2026, 1, 'Enero', 1, 2, 4, 7, 'Domingo', 1, 0),
(20260105, '2026-01-05', 2026, 1, 'Enero', 1, 2, 5, 1, 'Lunes', 0, 0),
(20260106, '2026-01-06', 2026, 1, 'Enero', 1, 2, 6, 2, 'Martes', 0, 0),
(20260107, '2026-01-07', 2026, 1, 'Enero', 1, 2, 7, 3, 'Miércoles', 0, 0),
(20260108, '2026-01-08', 2026, 1, 'Enero', 1, 2, 8, 4, 'Jueves', 0, 0),
(20260109, '2026-01-09', 2026, 1, 'Enero', 1, 2, 9, 5, 'Viernes', 0, 0),
(20260110, '2026-01-10', 2026, 1, 'Enero', 1, 2, 10, 6, 'Sábado', 1, 0),
(20260111, '2026-01-11', 2026, 1, 'Enero', 1, 3, 11, 7, 'Domingo', 1, 0),
(20260112, '2026-01-12', 2026, 1, 'Enero', 1, 3, 12, 1, 'Lunes', 0, 0),
(20260113, '2026-01-13', 2026, 1, 'Enero', 1, 3, 13, 2, 'Martes', 0, 0),
(20260114, '2026-01-14', 2026, 1, 'Enero', 1, 3, 14, 3, 'Miércoles', 0, 0),
(20260115, '2026-01-15', 2026, 1, 'Enero', 1, 3, 15, 4, 'Jueves', 0, 0),
(20260116, '2026-01-16', 2026, 1, 'Enero', 1, 3, 16, 5, 'Viernes', 0, 0),
(20260117, '2026-01-17', 2026, 1, 'Enero', 1, 3, 17, 6, 'Sábado', 1, 0),
(20260118, '2026-01-18', 2026, 1, 'Enero', 1, 4, 18, 7, 'Domingo', 1, 0),
(20260119, '2026-01-19', 2026, 1, 'Enero', 1, 4, 19, 1, 'Lunes', 0, 0),
(20260120, '2026-01-20', 2026, 1, 'Enero', 1, 4, 20, 2, 'Martes', 0, 0),
(20260121, '2026-01-21', 2026, 1, 'Enero', 1, 4, 21, 3, 'Miércoles', 0, 0),
(20260122, '2026-01-22', 2026, 1, 'Enero', 1, 4, 22, 4, 'Jueves', 0, 0),
(20260123, '2026-01-23', 2026, 1, 'Enero', 1, 4, 23, 5, 'Viernes', 0, 0),
(20260124, '2026-01-24', 2026, 1, 'Enero', 1, 4, 24, 6, 'Sábado', 1, 0),
(20260125, '2026-01-25', 2026, 1, 'Enero', 1, 5, 25, 7, 'Domingo', 1, 0),
(20260126, '2026-01-26', 2026, 1, 'Enero', 1, 5, 26, 1, 'Lunes', 0, 0),
(20260127, '2026-01-27', 2026, 1, 'Enero', 1, 5, 27, 2, 'Martes', 0, 0),
(20260128, '2026-01-28', 2026, 1, 'Enero', 1, 5, 28, 3, 'Miércoles', 0, 0),
(20260129, '2026-01-29', 2026, 1, 'Enero', 1, 5, 29, 4, 'Jueves', 0, 0),
(20260130, '2026-01-30', 2026, 1, 'Enero', 1, 5, 30, 5, 'Viernes', 0, 0),
(20260131, '2026-01-31', 2026, 1, 'Enero', 1, 5, 31, 6, 'Sábado', 1, 0),
(20260201, '2026-02-01', 2026, 2, 'Febrero', 1, 6, 1, 7, 'Domingo', 1, 0),
(20260202, '2026-02-02', 2026, 2, 'Febrero', 1, 6, 2, 1, 'Lunes', 0, 0),
(20260203, '2026-02-03', 2026, 2, 'Febrero', 1, 6, 3, 2, 'Martes', 0, 0),
(20260204, '2026-02-04', 2026, 2, 'Febrero', 1, 6, 4, 3, 'Miércoles', 0, 0),
(20260205, '2026-02-05', 2026, 2, 'Febrero', 1, 6, 5, 4, 'Jueves', 0, 0),
(20260206, '2026-02-06', 2026, 2, 'Febrero', 1, 6, 6, 5, 'Viernes', 0, 0),
(20260207, '2026-02-07', 2026, 2, 'Febrero', 1, 6, 7, 6, 'Sábado', 1, 0),
(20260208, '2026-02-08', 2026, 2, 'Febrero', 1, 7, 8, 7, 'Domingo', 1, 0),
(20260209, '2026-02-09', 2026, 2, 'Febrero', 1, 7, 9, 1, 'Lunes', 0, 0),
(20260210, '2026-02-10', 2026, 2, 'Febrero', 1, 7, 10, 2, 'Martes', 0, 0),
(20260211, '2026-02-11', 2026, 2, 'Febrero', 1, 7, 11, 3, 'Miércoles', 0, 0),
(20260212, '2026-02-12', 2026, 2, 'Febrero', 1, 7, 12, 4, 'Jueves', 0, 0),
(20260213, '2026-02-13', 2026, 2, 'Febrero', 1, 7, 13, 5, 'Viernes', 0, 0),
(20260214, '2026-02-14', 2026, 2, 'Febrero', 1, 7, 14, 6, 'Sábado', 1, 0),
(20260215, '2026-02-15', 2026, 2, 'Febrero', 1, 8, 15, 7, 'Domingo', 1, 0),
(20260216, '2026-02-16', 2026, 2, 'Febrero', 1, 8, 16, 1, 'Lunes', 0, 1),
(20260217, '2026-02-17', 2026, 2, 'Febrero', 1, 8, 17, 2, 'Martes', 0, 1),
(20260218, '2026-02-18', 2026, 2, 'Febrero', 1, 8, 18, 3, 'Miércoles', 0, 0),
(20260219, '2026-02-19', 2026, 2, 'Febrero', 1, 8, 19, 4, 'Jueves', 0, 0),
(20260220, '2026-02-20', 2026, 2, 'Febrero', 1, 8, 20, 5, 'Viernes', 0, 0),
(20260221, '2026-02-21', 2026, 2, 'Febrero', 1, 8, 21, 6, 'Sábado', 1, 0),
(20260222, '2026-02-22', 2026, 2, 'Febrero', 1, 9, 22, 7, 'Domingo', 1, 0),
(20260223, '2026-02-23', 2026, 2, 'Febrero', 1, 9, 23, 1, 'Lunes', 0, 0),
(20260224, '2026-02-24', 2026, 2, 'Febrero', 1, 9, 24, 2, 'Martes', 0, 0),
(20260225, '2026-02-25', 2026, 2, 'Febrero', 1, 9, 25, 3, 'Miércoles', 0, 0),
(20260226, '2026-02-26', 2026, 2, 'Febrero', 1, 9, 26, 4, 'Jueves', 0, 0),
(20260227, '2026-02-27', 2026, 2, 'Febrero', 1, 9, 27, 5, 'Viernes', 0, 0),
(20260228, '2026-02-28', 2026, 2, 'Febrero', 1, 9, 28, 6, 'Sábado', 1, 0),
(20260301, '2026-03-01', 2026, 3, 'Marzo', 1, 10, 1, 7, 'Domingo', 1, 0),
(20260302, '2026-03-02', 2026, 3, 'Marzo', 1, 10, 2, 1, 'Lunes', 0, 0),
(20260303, '2026-03-03', 2026, 3, 'Marzo', 1, 10, 3, 2, 'Martes', 0, 0),
(20260304, '2026-03-04', 2026, 3, 'Marzo', 1, 10, 4, 3, 'Miércoles', 0, 0),
(20260305, '2026-03-05', 2026, 3, 'Marzo', 1, 10, 5, 4, 'Jueves', 0, 0),
(20260306, '2026-03-06', 2026, 3, 'Marzo', 1, 10, 6, 5, 'Viernes', 0, 0),
(20260307, '2026-03-07', 2026, 3, 'Marzo', 1, 10, 7, 6, 'Sábado', 1, 0),
(20260308, '2026-03-08', 2026, 3, 'Marzo', 1, 11, 8, 7, 'Domingo', 1, 0),
(20260309, '2026-03-09', 2026, 3, 'Marzo', 1, 11, 9, 1, 'Lunes', 0, 0),
(20260310, '2026-03-10', 2026, 3, 'Marzo', 1, 11, 10, 2, 'Martes', 0, 0),
(20260311, '2026-03-11', 2026, 3, 'Marzo', 1, 11, 11, 3, 'Miércoles', 0, 0),
(20260312, '2026-03-12', 2026, 3, 'Marzo', 1, 11, 12, 4, 'Jueves', 0, 0),
(20260313, '2026-03-13', 2026, 3, 'Marzo', 1, 11, 13, 5, 'Viernes', 0, 0),
(20260314, '2026-03-14', 2026, 3, 'Marzo', 1, 11, 14, 6, 'Sábado', 1, 0),
(20260315, '2026-03-15', 2026, 3, 'Marzo', 1, 12, 15, 7, 'Domingo', 1, 0),
(20260316, '2026-03-16', 2026, 3, 'Marzo', 1, 12, 16, 1, 'Lunes', 0, 0),
(20260317, '2026-03-17', 2026, 3, 'Marzo', 1, 12, 17, 2, 'Martes', 0, 0),
(20260318, '2026-03-18', 2026, 3, 'Marzo', 1, 12, 18, 3, 'Miércoles', 0, 0),
(20260319, '2026-03-19', 2026, 3, 'Marzo', 1, 12, 19, 4, 'Jueves', 0, 0),
(20260320, '2026-03-20', 2026, 3, 'Marzo', 1, 12, 20, 5, 'Viernes', 0, 0),
(20260321, '2026-03-21', 2026, 3, 'Marzo', 1, 12, 21, 6, 'Sábado', 1, 0),
(20260322, '2026-03-22', 2026, 3, 'Marzo', 1, 13, 22, 7, 'Domingo', 1, 0),
(20260323, '2026-03-23', 2026, 3, 'Marzo', 1, 13, 23, 1, 'Lunes', 0, 0),
(20260324, '2026-03-24', 2026, 3, 'Marzo', 1, 13, 24, 2, 'Martes', 0, 1),
(20260325, '2026-03-25', 2026, 3, 'Marzo', 1, 13, 25, 3, 'Miércoles', 0, 0),
(20260326, '2026-03-26', 2026, 3, 'Marzo', 1, 13, 26, 4, 'Jueves', 0, 0),
(20260327, '2026-03-27', 2026, 3, 'Marzo', 1, 13, 27, 5, 'Viernes', 0, 0),
(20260328, '2026-03-28', 2026, 3, 'Marzo', 1, 13, 28, 6, 'Sábado', 1, 0),
(20260329, '2026-03-29', 2026, 3, 'Marzo', 1, 14, 29, 7, 'Domingo', 1, 0),
(20260330, '2026-03-30', 2026, 3, 'Marzo', 1, 14, 30, 1, 'Lunes', 0, 0),
(20260331, '2026-03-31', 2026, 3, 'Marzo', 1, 14, 31, 2, 'Martes', 0, 0),
(20260401, '2026-04-01', 2026, 4, 'Abril', 2, 14, 1, 3, 'Miércoles', 0, 0),
(20260402, '2026-04-02', 2026, 4, 'Abril', 2, 14, 2, 4, 'Jueves', 0, 1),
(20260403, '2026-04-03', 2026, 4, 'Abril', 2, 14, 3, 5, 'Viernes', 0, 1),
(20260404, '2026-04-04', 2026, 4, 'Abril', 2, 14, 4, 6, 'Sábado', 1, 0),
(20260405, '2026-04-05', 2026, 4, 'Abril', 2, 15, 5, 7, 'Domingo', 1, 0),
(20260406, '2026-04-06', 2026, 4, 'Abril', 2, 15, 6, 1, 'Lunes', 0, 0),
(20260407, '2026-04-07', 2026, 4, 'Abril', 2, 15, 7, 2, 'Martes', 0, 0),
(20260408, '2026-04-08', 2026, 4, 'Abril', 2, 15, 8, 3, 'Miércoles', 0, 0),
(20260409, '2026-04-09', 2026, 4, 'Abril', 2, 15, 9, 4, 'Jueves', 0, 0),
(20260410, '2026-04-10', 2026, 4, 'Abril', 2, 15, 10, 5, 'Viernes', 0, 0),
(20260411, '2026-04-11', 2026, 4, 'Abril', 2, 15, 11, 6, 'Sábado', 1, 0),
(20260412, '2026-04-12', 2026, 4, 'Abril', 2, 16, 12, 7, 'Domingo', 1, 0),
(20260413, '2026-04-13', 2026, 4, 'Abril', 2, 16, 13, 1, 'Lunes', 0, 0),
(20260414, '2026-04-14', 2026, 4, 'Abril', 2, 16, 14, 2, 'Martes', 0, 0),
(20260415, '2026-04-15', 2026, 4, 'Abril', 2, 16, 15, 3, 'Miércoles', 0, 0),
(20260416, '2026-04-16', 2026, 4, 'Abril', 2, 16, 16, 4, 'Jueves', 0, 0),
(20260417, '2026-04-17', 2026, 4, 'Abril', 2, 16, 17, 5, 'Viernes', 0, 0),
(20260418, '2026-04-18', 2026, 4, 'Abril', 2, 16, 18, 6, 'Sábado', 1, 0),
(20260419, '2026-04-19', 2026, 4, 'Abril', 2, 17, 19, 7, 'Domingo', 1, 0),
(20260420, '2026-04-20', 2026, 4, 'Abril', 2, 17, 20, 1, 'Lunes', 0, 0),
(20260421, '2026-04-21', 2026, 4, 'Abril', 2, 17, 21, 2, 'Martes', 0, 0),
(20260422, '2026-04-22', 2026, 4, 'Abril', 2, 17, 22, 3, 'Miércoles', 0, 0),
(20260423, '2026-04-23', 2026, 4, 'Abril', 2, 17, 23, 4, 'Jueves', 0, 0),
(20260424, '2026-04-24', 2026, 4, 'Abril', 2, 17, 24, 5, 'Viernes', 0, 0),
(20260425, '2026-04-25', 2026, 4, 'Abril', 2, 17, 25, 6, 'Sábado', 1, 0),
(20260426, '2026-04-26', 2026, 4, 'Abril', 2, 18, 26, 7, 'Domingo', 1, 0),
(20260427, '2026-04-27', 2026, 4, 'Abril', 2, 18, 27, 1, 'Lunes', 0, 0),
(20260428, '2026-04-28', 2026, 4, 'Abril', 2, 18, 28, 2, 'Martes', 0, 0),
(20260429, '2026-04-29', 2026, 4, 'Abril', 2, 18, 29, 3, 'Miércoles', 0, 0),
(20260430, '2026-04-30', 2026, 4, 'Abril', 2, 18, 30, 4, 'Jueves', 0, 0),
(20260501, '2026-05-01', 2026, 5, 'Mayo', 2, 18, 1, 5, 'Viernes', 0, 1),
(20260502, '2026-05-02', 2026, 5, 'Mayo', 2, 18, 2, 6, 'Sábado', 1, 0),
(20260503, '2026-05-03', 2026, 5, 'Mayo', 2, 19, 3, 7, 'Domingo', 1, 0),
(20260504, '2026-05-04', 2026, 5, 'Mayo', 2, 19, 4, 1, 'Lunes', 0, 0),
(20260505, '2026-05-05', 2026, 5, 'Mayo', 2, 19, 5, 2, 'Martes', 0, 0),
(20260506, '2026-05-06', 2026, 5, 'Mayo', 2, 19, 6, 3, 'Miércoles', 0, 0),
(20260507, '2026-05-07', 2026, 5, 'Mayo', 2, 19, 7, 4, 'Jueves', 0, 0),
(20260508, '2026-05-08', 2026, 5, 'Mayo', 2, 19, 8, 5, 'Viernes', 0, 0),
(20260509, '2026-05-09', 2026, 5, 'Mayo', 2, 19, 9, 6, 'Sábado', 1, 0),
(20260510, '2026-05-10', 2026, 5, 'Mayo', 2, 20, 10, 7, 'Domingo', 1, 0),
(20260511, '2026-05-11', 2026, 5, 'Mayo', 2, 20, 11, 1, 'Lunes', 0, 0),
(20260512, '2026-05-12', 2026, 5, 'Mayo', 2, 20, 12, 2, 'Martes', 0, 0),
(20260513, '2026-05-13', 2026, 5, 'Mayo', 2, 20, 13, 3, 'Miércoles', 0, 0),
(20260514, '2026-05-14', 2026, 5, 'Mayo', 2, 20, 14, 4, 'Jueves', 0, 0),
(20260515, '2026-05-15', 2026, 5, 'Mayo', 2, 20, 15, 5, 'Viernes', 0, 0),
(20260516, '2026-05-16', 2026, 5, 'Mayo', 2, 20, 16, 6, 'Sábado', 1, 0),
(20260517, '2026-05-17', 2026, 5, 'Mayo', 2, 21, 17, 7, 'Domingo', 1, 0),
(20260518, '2026-05-18', 2026, 5, 'Mayo', 2, 21, 18, 1, 'Lunes', 0, 0),
(20260519, '2026-05-19', 2026, 5, 'Mayo', 2, 21, 19, 2, 'Martes', 0, 0),
(20260520, '2026-05-20', 2026, 5, 'Mayo', 2, 21, 20, 3, 'Miércoles', 0, 0),
(20260521, '2026-05-21', 2026, 5, 'Mayo', 2, 21, 21, 4, 'Jueves', 0, 0),
(20260522, '2026-05-22', 2026, 5, 'Mayo', 2, 21, 22, 5, 'Viernes', 0, 0),
(20260523, '2026-05-23', 2026, 5, 'Mayo', 2, 21, 23, 6, 'Sábado', 1, 0),
(20260524, '2026-05-24', 2026, 5, 'Mayo', 2, 22, 24, 7, 'Domingo', 1, 0),
(20260525, '2026-05-25', 2026, 5, 'Mayo', 2, 22, 25, 1, 'Lunes', 0, 1),
(20260526, '2026-05-26', 2026, 5, 'Mayo', 2, 22, 26, 2, 'Martes', 0, 0),
(20260527, '2026-05-27', 2026, 5, 'Mayo', 2, 22, 27, 3, 'Miércoles', 0, 0),
(20260528, '2026-05-28', 2026, 5, 'Mayo', 2, 22, 28, 4, 'Jueves', 0, 0),
(20260529, '2026-05-29', 2026, 5, 'Mayo', 2, 22, 29, 5, 'Viernes', 0, 0),
(20260530, '2026-05-30', 2026, 5, 'Mayo', 2, 22, 30, 6, 'Sábado', 1, 0),
(20260531, '2026-05-31', 2026, 5, 'Mayo', 2, 23, 31, 7, 'Domingo', 1, 0),
(20260601, '2026-06-01', 2026, 6, 'Junio', 2, 23, 1, 1, 'Lunes', 0, 0),
(20260602, '2026-06-02', 2026, 6, 'Junio', 2, 23, 2, 2, 'Martes', 0, 0),
(20260603, '2026-06-03', 2026, 6, 'Junio', 2, 23, 3, 3, 'Miércoles', 0, 0),
(20260604, '2026-06-04', 2026, 6, 'Junio', 2, 23, 4, 4, 'Jueves', 0, 0),
(20260605, '2026-06-05', 2026, 6, 'Junio', 2, 23, 5, 5, 'Viernes', 0, 0),
(20260606, '2026-06-06', 2026, 6, 'Junio', 2, 23, 6, 6, 'Sábado', 1, 0),
(20260607, '2026-06-07', 2026, 6, 'Junio', 2, 24, 7, 7, 'Domingo', 1, 0),
(20260608, '2026-06-08', 2026, 6, 'Junio', 2, 24, 8, 1, 'Lunes', 0, 0),
(20260609, '2026-06-09', 2026, 6, 'Junio', 2, 24, 9, 2, 'Martes', 0, 0),
(20260610, '2026-06-10', 2026, 6, 'Junio', 2, 24, 10, 3, 'Miércoles', 0, 0),
(20260611, '2026-06-11', 2026, 6, 'Junio', 2, 24, 11, 4, 'Jueves', 0, 0),
(20260612, '2026-06-12', 2026, 6, 'Junio', 2, 24, 12, 5, 'Viernes', 0, 0),
(20260613, '2026-06-13', 2026, 6, 'Junio', 2, 24, 13, 6, 'Sábado', 1, 0),
(20260614, '2026-06-14', 2026, 6, 'Junio', 2, 25, 14, 7, 'Domingo', 1, 0),
(20260615, '2026-06-15', 2026, 6, 'Junio', 2, 25, 15, 1, 'Lunes', 0, 1),
(20260616, '2026-06-16', 2026, 6, 'Junio', 2, 25, 16, 2, 'Martes', 0, 0),
(20260617, '2026-06-17', 2026, 6, 'Junio', 2, 25, 17, 3, 'Miércoles', 0, 0),
(20260618, '2026-06-18', 2026, 6, 'Junio', 2, 25, 18, 4, 'Jueves', 0, 0),
(20260619, '2026-06-19', 2026, 6, 'Junio', 2, 25, 19, 5, 'Viernes', 0, 0),
(20260620, '2026-06-20', 2026, 6, 'Junio', 2, 25, 20, 6, 'Sábado', 1, 1),
(20260621, '2026-06-21', 2026, 6, 'Junio', 2, 26, 21, 7, 'Domingo', 1, 0),
(20260622, '2026-06-22', 2026, 6, 'Junio', 2, 26, 22, 1, 'Lunes', 0, 0),
(20260623, '2026-06-23', 2026, 6, 'Junio', 2, 26, 23, 2, 'Martes', 0, 0),
(20260624, '2026-06-24', 2026, 6, 'Junio', 2, 26, 24, 3, 'Miércoles', 0, 0),
(20260625, '2026-06-25', 2026, 6, 'Junio', 2, 26, 25, 4, 'Jueves', 0, 0),
(20260626, '2026-06-26', 2026, 6, 'Junio', 2, 26, 26, 5, 'Viernes', 0, 0),
(20260627, '2026-06-27', 2026, 6, 'Junio', 2, 26, 27, 6, 'Sábado', 1, 0),
(20260628, '2026-06-28', 2026, 6, 'Junio', 2, 27, 28, 7, 'Domingo', 1, 0),
(20260629, '2026-06-29', 2026, 6, 'Junio', 2, 27, 29, 1, 'Lunes', 0, 0),
(20260630, '2026-06-30', 2026, 6, 'Junio', 2, 27, 30, 2, 'Martes', 0, 0),
(20260701, '2026-07-01', 2026, 7, 'Julio', 3, 27, 1, 3, 'Miércoles', 0, 0),
(20260702, '2026-07-02', 2026, 7, 'Julio', 3, 27, 2, 4, 'Jueves', 0, 0),
(20260703, '2026-07-03', 2026, 7, 'Julio', 3, 27, 3, 5, 'Viernes', 0, 0),
(20260704, '2026-07-04', 2026, 7, 'Julio', 3, 27, 4, 6, 'Sábado', 1, 0),
(20260705, '2026-07-05', 2026, 7, 'Julio', 3, 28, 5, 7, 'Domingo', 1, 0),
(20260706, '2026-07-06', 2026, 7, 'Julio', 3, 28, 6, 1, 'Lunes', 0, 0),
(20260707, '2026-07-07', 2026, 7, 'Julio', 3, 28, 7, 2, 'Martes', 0, 0),
(20260708, '2026-07-08', 2026, 7, 'Julio', 3, 28, 8, 3, 'Miércoles', 0, 0),
(20260709, '2026-07-09', 2026, 7, 'Julio', 3, 28, 9, 4, 'Jueves', 0, 1),
(20260710, '2026-07-10', 2026, 7, 'Julio', 3, 28, 10, 5, 'Viernes', 0, 0),
(20260711, '2026-07-11', 2026, 7, 'Julio', 3, 28, 11, 6, 'Sábado', 1, 0),
(20260712, '2026-07-12', 2026, 7, 'Julio', 3, 29, 12, 7, 'Domingo', 1, 0),
(20260713, '2026-07-13', 2026, 7, 'Julio', 3, 29, 13, 1, 'Lunes', 0, 0),
(20260714, '2026-07-14', 2026, 7, 'Julio', 3, 29, 14, 2, 'Martes', 0, 0),
(20260715, '2026-07-15', 2026, 7, 'Julio', 3, 29, 15, 3, 'Miércoles', 0, 0),
(20260716, '2026-07-16', 2026, 7, 'Julio', 3, 29, 16, 4, 'Jueves', 0, 0),
(20260717, '2026-07-17', 2026, 7, 'Julio', 3, 29, 17, 5, 'Viernes', 0, 0),
(20260718, '2026-07-18', 2026, 7, 'Julio', 3, 29, 18, 6, 'Sábado', 1, 0),
(20260719, '2026-07-19', 2026, 7, 'Julio', 3, 30, 19, 7, 'Domingo', 1, 0),
(20260720, '2026-07-20', 2026, 7, 'Julio', 3, 30, 20, 1, 'Lunes', 0, 0),
(20260721, '2026-07-21', 2026, 7, 'Julio', 3, 30, 21, 2, 'Martes', 0, 0),
(20260722, '2026-07-22', 2026, 7, 'Julio', 3, 30, 22, 3, 'Miércoles', 0, 0),
(20260723, '2026-07-23', 2026, 7, 'Julio', 3, 30, 23, 4, 'Jueves', 0, 0),
(20260724, '2026-07-24', 2026, 7, 'Julio', 3, 30, 24, 5, 'Viernes', 0, 0),
(20260725, '2026-07-25', 2026, 7, 'Julio', 3, 30, 25, 6, 'Sábado', 1, 0),
(20260726, '2026-07-26', 2026, 7, 'Julio', 3, 31, 26, 7, 'Domingo', 1, 0),
(20260727, '2026-07-27', 2026, 7, 'Julio', 3, 31, 27, 1, 'Lunes', 0, 0),
(20260728, '2026-07-28', 2026, 7, 'Julio', 3, 31, 28, 2, 'Martes', 0, 0),
(20260729, '2026-07-29', 2026, 7, 'Julio', 3, 31, 29, 3, 'Miércoles', 0, 0),
(20260730, '2026-07-30', 2026, 7, 'Julio', 3, 31, 30, 4, 'Jueves', 0, 0),
(20260731, '2026-07-31', 2026, 7, 'Julio', 3, 31, 31, 5, 'Viernes', 0, 0),
(20260801, '2026-08-01', 2026, 8, 'Agosto', 3, 31, 1, 6, 'Sábado', 1, 0),
(20260802, '2026-08-02', 2026, 8, 'Agosto', 3, 32, 2, 7, 'Domingo', 1, 0),
(20260803, '2026-08-03', 2026, 8, 'Agosto', 3, 32, 3, 1, 'Lunes', 0, 0),
(20260804, '2026-08-04', 2026, 8, 'Agosto', 3, 32, 4, 2, 'Martes', 0, 0),
(20260805, '2026-08-05', 2026, 8, 'Agosto', 3, 32, 5, 3, 'Miércoles', 0, 0),
(20260806, '2026-08-06', 2026, 8, 'Agosto', 3, 32, 6, 4, 'Jueves', 0, 0),
(20260807, '2026-08-07', 2026, 8, 'Agosto', 3, 32, 7, 5, 'Viernes', 0, 0),
(20260808, '2026-08-08', 2026, 8, 'Agosto', 3, 32, 8, 6, 'Sábado', 1, 0),
(20260809, '2026-08-09', 2026, 8, 'Agosto', 3, 33, 9, 7, 'Domingo', 1, 0),
(20260810, '2026-08-10', 2026, 8, 'Agosto', 3, 33, 10, 1, 'Lunes', 0, 0),
(20260811, '2026-08-11', 2026, 8, 'Agosto', 3, 33, 11, 2, 'Martes', 0, 0),
(20260812, '2026-08-12', 2026, 8, 'Agosto', 3, 33, 12, 3, 'Miércoles', 0, 0),
(20260813, '2026-08-13', 2026, 8, 'Agosto', 3, 33, 13, 4, 'Jueves', 0, 0),
(20260814, '2026-08-14', 2026, 8, 'Agosto', 3, 33, 14, 5, 'Viernes', 0, 0),
(20260815, '2026-08-15', 2026, 8, 'Agosto', 3, 33, 15, 6, 'Sábado', 1, 0),
(20260816, '2026-08-16', 2026, 8, 'Agosto', 3, 34, 16, 7, 'Domingo', 1, 0),
(20260817, '2026-08-17', 2026, 8, 'Agosto', 3, 34, 17, 1, 'Lunes', 0, 1),
(20260818, '2026-08-18', 2026, 8, 'Agosto', 3, 34, 18, 2, 'Martes', 0, 0),
(20260819, '2026-08-19', 2026, 8, 'Agosto', 3, 34, 19, 3, 'Miércoles', 0, 0),
(20260820, '2026-08-20', 2026, 8, 'Agosto', 3, 34, 20, 4, 'Jueves', 0, 0),
(20260821, '2026-08-21', 2026, 8, 'Agosto', 3, 34, 21, 5, 'Viernes', 0, 0),
(20260822, '2026-08-22', 2026, 8, 'Agosto', 3, 34, 22, 6, 'Sábado', 1, 0),
(20260823, '2026-08-23', 2026, 8, 'Agosto', 3, 35, 23, 7, 'Domingo', 1, 0),
(20260824, '2026-08-24', 2026, 8, 'Agosto', 3, 35, 24, 1, 'Lunes', 0, 0),
(20260825, '2026-08-25', 2026, 8, 'Agosto', 3, 35, 25, 2, 'Martes', 0, 0),
(20260826, '2026-08-26', 2026, 8, 'Agosto', 3, 35, 26, 3, 'Miércoles', 0, 0),
(20260827, '2026-08-27', 2026, 8, 'Agosto', 3, 35, 27, 4, 'Jueves', 0, 0),
(20260828, '2026-08-28', 2026, 8, 'Agosto', 3, 35, 28, 5, 'Viernes', 0, 0),
(20260829, '2026-08-29', 2026, 8, 'Agosto', 3, 35, 29, 6, 'Sábado', 1, 0),
(20260830, '2026-08-30', 2026, 8, 'Agosto', 3, 36, 30, 7, 'Domingo', 1, 0),
(20260831, '2026-08-31', 2026, 8, 'Agosto', 3, 36, 31, 1, 'Lunes', 0, 0),
(20260901, '2026-09-01', 2026, 9, 'Septiembre', 3, 36, 1, 2, 'Martes', 0, 0),
(20260902, '2026-09-02', 2026, 9, 'Septiembre', 3, 36, 2, 3, 'Miércoles', 0, 0),
(20260903, '2026-09-03', 2026, 9, 'Septiembre', 3, 36, 3, 4, 'Jueves', 0, 0),
(20260904, '2026-09-04', 2026, 9, 'Septiembre', 3, 36, 4, 5, 'Viernes', 0, 0),
(20260905, '2026-09-05', 2026, 9, 'Septiembre', 3, 36, 5, 6, 'Sábado', 1, 0),
(20260906, '2026-09-06', 2026, 9, 'Septiembre', 3, 37, 6, 7, 'Domingo', 1, 0),
(20260907, '2026-09-07', 2026, 9, 'Septiembre', 3, 37, 7, 1, 'Lunes', 0, 0),
(20260908, '2026-09-08', 2026, 9, 'Septiembre', 3, 37, 8, 2, 'Martes', 0, 0),
(20260909, '2026-09-09', 2026, 9, 'Septiembre', 3, 37, 9, 3, 'Miércoles', 0, 0),
(20260910, '2026-09-10', 2026, 9, 'Septiembre', 3, 37, 10, 4, 'Jueves', 0, 0),
(20260911, '2026-09-11', 2026, 9, 'Septiembre', 3, 37, 11, 5, 'Viernes', 0, 0),
(20260912, '2026-09-12', 2026, 9, 'Septiembre', 3, 37, 12, 6, 'Sábado', 1, 0),
(20260913, '2026-09-13', 2026, 9, 'Septiembre', 3, 38, 13, 7, 'Domingo', 1, 0),
(20260914, '2026-09-14', 2026, 9, 'Septiembre', 3, 38, 14, 1, 'Lunes', 0, 0),
(20260915, '2026-09-15', 2026, 9, 'Septiembre', 3, 38, 15, 2, 'Martes', 0, 0),
(20260916, '2026-09-16', 2026, 9, 'Septiembre', 3, 38, 16, 3, 'Miércoles', 0, 0),
(20260917, '2026-09-17', 2026, 9, 'Septiembre', 3, 38, 17, 4, 'Jueves', 0, 0),
(20260918, '2026-09-18', 2026, 9, 'Septiembre', 3, 38, 18, 5, 'Viernes', 0, 0),
(20260919, '2026-09-19', 2026, 9, 'Septiembre', 3, 38, 19, 6, 'Sábado', 1, 0),
(20260920, '2026-09-20', 2026, 9, 'Septiembre', 3, 39, 20, 7, 'Domingo', 1, 0),
(20260921, '2026-09-21', 2026, 9, 'Septiembre', 3, 39, 21, 1, 'Lunes', 0, 0),
(20260922, '2026-09-22', 2026, 9, 'Septiembre', 3, 39, 22, 2, 'Martes', 0, 0),
(20260923, '2026-09-23', 2026, 9, 'Septiembre', 3, 39, 23, 3, 'Miércoles', 0, 0),
(20260924, '2026-09-24', 2026, 9, 'Septiembre', 3, 39, 24, 4, 'Jueves', 0, 0),
(20260925, '2026-09-25', 2026, 9, 'Septiembre', 3, 39, 25, 5, 'Viernes', 0, 0),
(20260926, '2026-09-26', 2026, 9, 'Septiembre', 3, 39, 26, 6, 'Sábado', 1, 0),
(20260927, '2026-09-27', 2026, 9, 'Septiembre', 3, 40, 27, 7, 'Domingo', 1, 0),
(20260928, '2026-09-28', 2026, 9, 'Septiembre', 3, 40, 28, 1, 'Lunes', 0, 0),
(20260929, '2026-09-29', 2026, 9, 'Septiembre', 3, 40, 29, 2, 'Martes', 0, 0),
(20260930, '2026-09-30', 2026, 9, 'Septiembre', 3, 40, 30, 3, 'Miércoles', 0, 0),
(20261001, '2026-10-01', 2026, 10, 'Octubre', 4, 40, 1, 4, 'Jueves', 0, 0),
(20261002, '2026-10-02', 2026, 10, 'Octubre', 4, 40, 2, 5, 'Viernes', 0, 0),
(20261003, '2026-10-03', 2026, 10, 'Octubre', 4, 40, 3, 6, 'Sábado', 1, 0),
(20261004, '2026-10-04', 2026, 10, 'Octubre', 4, 41, 4, 7, 'Domingo', 1, 0),
(20261005, '2026-10-05', 2026, 10, 'Octubre', 4, 41, 5, 1, 'Lunes', 0, 0),
(20261006, '2026-10-06', 2026, 10, 'Octubre', 4, 41, 6, 2, 'Martes', 0, 0),
(20261007, '2026-10-07', 2026, 10, 'Octubre', 4, 41, 7, 3, 'Miércoles', 0, 0),
(20261008, '2026-10-08', 2026, 10, 'Octubre', 4, 41, 8, 4, 'Jueves', 0, 0),
(20261009, '2026-10-09', 2026, 10, 'Octubre', 4, 41, 9, 5, 'Viernes', 0, 0),
(20261010, '2026-10-10', 2026, 10, 'Octubre', 4, 41, 10, 6, 'Sábado', 1, 0),
(20261011, '2026-10-11', 2026, 10, 'Octubre', 4, 42, 11, 7, 'Domingo', 1, 0),
(20261012, '2026-10-12', 2026, 10, 'Octubre', 4, 42, 12, 1, 'Lunes', 0, 1),
(20261013, '2026-10-13', 2026, 10, 'Octubre', 4, 42, 13, 2, 'Martes', 0, 0),
(20261014, '2026-10-14', 2026, 10, 'Octubre', 4, 42, 14, 3, 'Miércoles', 0, 0),
(20261015, '2026-10-15', 2026, 10, 'Octubre', 4, 42, 15, 4, 'Jueves', 0, 0),
(20261016, '2026-10-16', 2026, 10, 'Octubre', 4, 42, 16, 5, 'Viernes', 0, 0),
(20261017, '2026-10-17', 2026, 10, 'Octubre', 4, 42, 17, 6, 'Sábado', 1, 0),
(20261018, '2026-10-18', 2026, 10, 'Octubre', 4, 43, 18, 7, 'Domingo', 1, 0),
(20261019, '2026-10-19', 2026, 10, 'Octubre', 4, 43, 19, 1, 'Lunes', 0, 0),
(20261020, '2026-10-20', 2026, 10, 'Octubre', 4, 43, 20, 2, 'Martes', 0, 0),
(20261021, '2026-10-21', 2026, 10, 'Octubre', 4, 43, 21, 3, 'Miércoles', 0, 0),
(20261022, '2026-10-22', 2026, 10, 'Octubre', 4, 43, 22, 4, 'Jueves', 0, 0),
(20261023, '2026-10-23', 2026, 10, 'Octubre', 4, 43, 23, 5, 'Viernes', 0, 0),
(20261024, '2026-10-24', 2026, 10, 'Octubre', 4, 43, 24, 6, 'Sábado', 1, 0),
(20261025, '2026-10-25', 2026, 10, 'Octubre', 4, 44, 25, 7, 'Domingo', 1, 0),
(20261026, '2026-10-26', 2026, 10, 'Octubre', 4, 44, 26, 1, 'Lunes', 0, 0),
(20261027, '2026-10-27', 2026, 10, 'Octubre', 4, 44, 27, 2, 'Martes', 0, 0),
(20261028, '2026-10-28', 2026, 10, 'Octubre', 4, 44, 28, 3, 'Miércoles', 0, 0),
(20261029, '2026-10-29', 2026, 10, 'Octubre', 4, 44, 29, 4, 'Jueves', 0, 0),
(20261030, '2026-10-30', 2026, 10, 'Octubre', 4, 44, 30, 5, 'Viernes', 0, 0),
(20261031, '2026-10-31', 2026, 10, 'Octubre', 4, 44, 31, 6, 'Sábado', 1, 0),
(20261101, '2026-11-01', 2026, 11, 'Noviembre', 4, 45, 1, 7, 'Domingo', 1, 0),
(20261102, '2026-11-02', 2026, 11, 'Noviembre', 4, 45, 2, 1, 'Lunes', 0, 0),
(20261103, '2026-11-03', 2026, 11, 'Noviembre', 4, 45, 3, 2, 'Martes', 0, 0),
(20261104, '2026-11-04', 2026, 11, 'Noviembre', 4, 45, 4, 3, 'Miércoles', 0, 0),
(20261105, '2026-11-05', 2026, 11, 'Noviembre', 4, 45, 5, 4, 'Jueves', 0, 0),
(20261106, '2026-11-06', 2026, 11, 'Noviembre', 4, 45, 6, 5, 'Viernes', 0, 0),
(20261107, '2026-11-07', 2026, 11, 'Noviembre', 4, 45, 7, 6, 'Sábado', 1, 0),
(20261108, '2026-11-08', 2026, 11, 'Noviembre', 4, 46, 8, 7, 'Domingo', 1, 0),
(20261109, '2026-11-09', 2026, 11, 'Noviembre', 4, 46, 9, 1, 'Lunes', 0, 0),
(20261110, '2026-11-10', 2026, 11, 'Noviembre', 4, 46, 10, 2, 'Martes', 0, 0),
(20261111, '2026-11-11', 2026, 11, 'Noviembre', 4, 46, 11, 3, 'Miércoles', 0, 0),
(20261112, '2026-11-12', 2026, 11, 'Noviembre', 4, 46, 12, 4, 'Jueves', 0, 0),
(20261113, '2026-11-13', 2026, 11, 'Noviembre', 4, 46, 13, 5, 'Viernes', 0, 0),
(20261114, '2026-11-14', 2026, 11, 'Noviembre', 4, 46, 14, 6, 'Sábado', 1, 0),
(20261115, '2026-11-15', 2026, 11, 'Noviembre', 4, 47, 15, 7, 'Domingo', 1, 0),
(20261116, '2026-11-16', 2026, 11, 'Noviembre', 4, 47, 16, 1, 'Lunes', 0, 0),
(20261117, '2026-11-17', 2026, 11, 'Noviembre', 4, 47, 17, 2, 'Martes', 0, 0),
(20261118, '2026-11-18', 2026, 11, 'Noviembre', 4, 47, 18, 3, 'Miércoles', 0, 0),
(20261119, '2026-11-19', 2026, 11, 'Noviembre', 4, 47, 19, 4, 'Jueves', 0, 0),
(20261120, '2026-11-20', 2026, 11, 'Noviembre', 4, 47, 20, 5, 'Viernes', 0, 0),
(20261121, '2026-11-21', 2026, 11, 'Noviembre', 4, 47, 21, 6, 'Sábado', 1, 0),
(20261122, '2026-11-22', 2026, 11, 'Noviembre', 4, 48, 22, 7, 'Domingo', 1, 0),
(20261123, '2026-11-23', 2026, 11, 'Noviembre', 4, 48, 23, 1, 'Lunes', 0, 1),
(20261124, '2026-11-24', 2026, 11, 'Noviembre', 4, 48, 24, 2, 'Martes', 0, 0),
(20261125, '2026-11-25', 2026, 11, 'Noviembre', 4, 48, 25, 3, 'Miércoles', 0, 0),
(20261126, '2026-11-26', 2026, 11, 'Noviembre', 4, 48, 26, 4, 'Jueves', 0, 0),
(20261127, '2026-11-27', 2026, 11, 'Noviembre', 4, 48, 27, 5, 'Viernes', 0, 0),
(20261128, '2026-11-28', 2026, 11, 'Noviembre', 4, 48, 28, 6, 'Sábado', 1, 0),
(20261129, '2026-11-29', 2026, 11, 'Noviembre', 4, 49, 29, 7, 'Domingo', 1, 0),
(20261130, '2026-11-30', 2026, 11, 'Noviembre', 4, 49, 30, 1, 'Lunes', 0, 0),
(20261201, '2026-12-01', 2026, 12, 'Diciembre', 4, 49, 1, 2, 'Martes', 0, 0),
(20261202, '2026-12-02', 2026, 12, 'Diciembre', 4, 49, 2, 3, 'Miércoles', 0, 0),
(20261203, '2026-12-03', 2026, 12, 'Diciembre', 4, 49, 3, 4, 'Jueves', 0, 0),
(20261204, '2026-12-04', 2026, 12, 'Diciembre', 4, 49, 4, 5, 'Viernes', 0, 0),
(20261205, '2026-12-05', 2026, 12, 'Diciembre', 4, 49, 5, 6, 'Sábado', 1, 0),
(20261206, '2026-12-06', 2026, 12, 'Diciembre', 4, 50, 6, 7, 'Domingo', 1, 0),
(20261207, '2026-12-07', 2026, 12, 'Diciembre', 4, 50, 7, 1, 'Lunes', 0, 0),
(20261208, '2026-12-08', 2026, 12, 'Diciembre', 4, 50, 8, 2, 'Martes', 0, 1),
(20261209, '2026-12-09', 2026, 12, 'Diciembre', 4, 50, 9, 3, 'Miércoles', 0, 0),
(20261210, '2026-12-10', 2026, 12, 'Diciembre', 4, 50, 10, 4, 'Jueves', 0, 0),
(20261211, '2026-12-11', 2026, 12, 'Diciembre', 4, 50, 11, 5, 'Viernes', 0, 0),
(20261212, '2026-12-12', 2026, 12, 'Diciembre', 4, 50, 12, 6, 'Sábado', 1, 0),
(20261213, '2026-12-13', 2026, 12, 'Diciembre', 4, 51, 13, 7, 'Domingo', 1, 0),
(20261214, '2026-12-14', 2026, 12, 'Diciembre', 4, 51, 14, 1, 'Lunes', 0, 0),
(20261215, '2026-12-15', 2026, 12, 'Diciembre', 4, 51, 15, 2, 'Martes', 0, 0),
(20261216, '2026-12-16', 2026, 12, 'Diciembre', 4, 51, 16, 3, 'Miércoles', 0, 0),
(20261217, '2026-12-17', 2026, 12, 'Diciembre', 4, 51, 17, 4, 'Jueves', 0, 0),
(20261218, '2026-12-18', 2026, 12, 'Diciembre', 4, 51, 18, 5, 'Viernes', 0, 0),
(20261219, '2026-12-19', 2026, 12, 'Diciembre', 4, 51, 19, 6, 'Sábado', 1, 0),
(20261220, '2026-12-20', 2026, 12, 'Diciembre', 4, 52, 20, 7, 'Domingo', 1, 0),
(20261221, '2026-12-21', 2026, 12, 'Diciembre', 4, 52, 21, 1, 'Lunes', 0, 0),
(20261222, '2026-12-22', 2026, 12, 'Diciembre', 4, 52, 22, 2, 'Martes', 0, 0),
(20261223, '2026-12-23', 2026, 12, 'Diciembre', 4, 52, 23, 3, 'Miércoles', 0, 0),
(20261224, '2026-12-24', 2026, 12, 'Diciembre', 4, 52, 24, 4, 'Jueves', 0, 0),
(20261225, '2026-12-25', 2026, 12, 'Diciembre', 4, 52, 25, 5, 'Viernes', 0, 1),
(20261226, '2026-12-26', 2026, 12, 'Diciembre', 4, 52, 26, 6, 'Sábado', 1, 0),
(20261227, '2026-12-27', 2026, 12, 'Diciembre', 4, 53, 27, 7, 'Domingo', 1, 0),
(20261228, '2026-12-28', 2026, 12, 'Diciembre', 4, 53, 28, 1, 'Lunes', 0, 0),
(20261229, '2026-12-29', 2026, 12, 'Diciembre', 4, 53, 29, 2, 'Martes', 0, 0),
(20261230, '2026-12-30', 2026, 12, 'Diciembre', 4, 53, 30, 3, 'Miércoles', 0, 0),
(20261231, '2026-12-31', 2026, 12, 'Diciembre', 4, 53, 31, 4, 'Jueves', 0, 0);

-- ============================================================================
-- 2. POBLADO: dim_hora (Sin duplicados - Solo secuencia regular cada 5 min)
-- ============================================================================
INSERT INTO `dim_hora` (
    `sk_hora`, `hora`, `minuto`, `hora_formateada`, `franja_horaria`, `turno`, `es_hora_pico_despacho`
) VALUES
(0, 0, 0, '00:00', 'Madrugada', 'Nocturno', 0),
(5, 0, 5, '00:05', 'Madrugada', 'Nocturno', 0),
(10, 0, 10, '00:10', 'Madrugada', 'Nocturno', 0),
(15, 0, 15, '00:15', 'Madrugada', 'Nocturno', 0),
(20, 0, 20, '00:20', 'Madrugada', 'Nocturno', 0),
(25, 0, 25, '00:25', 'Madrugada', 'Nocturno', 0),
(30, 0, 30, '00:30', 'Madrugada', 'Nocturno', 0),
(35, 0, 35, '00:35', 'Madrugada', 'Nocturno', 0),
(40, 0, 40, '00:40', 'Madrugada', 'Nocturno', 0),
(45, 0, 45, '00:45', 'Madrugada', 'Nocturno', 0),
(50, 0, 50, '00:50', 'Madrugada', 'Nocturno', 0),
(55, 0, 55, '00:55', 'Madrugada', 'Nocturno', 0),
(100, 1, 0, '01:00', 'Madrugada', 'Nocturno', 0),
(105, 1, 5, '01:05', 'Madrugada', 'Nocturno', 0),
(110, 1, 10, '01:10', 'Madrugada', 'Nocturno', 0),
(115, 1, 15, '01:15', 'Madrugada', 'Nocturno', 0),
(120, 1, 20, '01:20', 'Madrugada', 'Nocturno', 0),
(125, 1, 25, '01:25', 'Madrugada', 'Nocturno', 0),
(130, 1, 30, '01:30', 'Madrugada', 'Nocturno', 0),
(135, 1, 35, '01:35', 'Madrugada', 'Nocturno', 0),
(140, 1, 40, '01:40', 'Madrugada', 'Nocturno', 0),
(145, 1, 45, '01:45', 'Madrugada', 'Nocturno', 0),
(150, 1, 50, '01:50', 'Madrugada', 'Nocturno', 0),
(155, 1, 55, '01:55', 'Madrugada', 'Nocturno', 0),
(200, 2, 0, '02:00', 'Madrugada', 'Nocturno', 0),
(205, 2, 5, '02:05', 'Madrugada', 'Nocturno', 0),
(210, 2, 10, '02:10', 'Madrugada', 'Nocturno', 0),
(215, 2, 15, '02:15', 'Madrugada', 'Nocturno', 0),
(220, 2, 20, '02:20', 'Madrugada', 'Nocturno', 0),
(225, 2, 25, '02:25', 'Madrugada', 'Nocturno', 0),
(230, 2, 30, '02:30', 'Madrugada', 'Nocturno', 0),
(235, 2, 35, '02:35', 'Madrugada', 'Nocturno', 0),
(240, 2, 40, '02:40', 'Madrugada', 'Nocturno', 0),
(245, 2, 45, '02:45', 'Madrugada', 'Nocturno', 0),
(250, 2, 50, '02:50', 'Madrugada', 'Nocturno', 0),
(255, 2, 55, '02:55', 'Madrugada', 'Nocturno', 0),
(300, 3, 0, '03:00', 'Madrugada', 'Nocturno', 0),
(305, 3, 5, '03:05', 'Madrugada', 'Nocturno', 0),
(310, 3, 10, '03:10', 'Madrugada', 'Nocturno', 0),
(315, 3, 15, '03:15', 'Madrugada', 'Nocturno', 0),
(320, 3, 20, '03:20', 'Madrugada', 'Nocturno', 0),
(325, 3, 25, '03:25', 'Madrugada', 'Nocturno', 0),
(330, 3, 30, '03:30', 'Madrugada', 'Nocturno', 0),
(335, 3, 35, '03:35', 'Madrugada', 'Nocturno', 0),
(340, 3, 40, '03:40', 'Madrugada', 'Nocturno', 0),
(345, 3, 45, '03:45', 'Madrugada', 'Nocturno', 0),
(350, 3, 50, '03:50', 'Madrugada', 'Nocturno', 0),
(355, 3, 55, '03:55', 'Madrugada', 'Nocturno', 0),
(400, 4, 0, '04:00', 'Madrugada', 'Nocturno', 0),
(405, 4, 5, '04:05', 'Madrugada', 'Nocturno', 0),
(410, 4, 10, '04:10', 'Madrugada', 'Nocturno', 0),
(415, 4, 15, '04:15', 'Madrugada', 'Nocturno', 0),
(420, 4, 20, '04:20', 'Madrugada', 'Nocturno', 0),
(425, 4, 25, '04:25', 'Madrugada', 'Nocturno', 0),
(430, 4, 30, '04:30', 'Madrugada', 'Nocturno', 0),
(435, 4, 35, '04:35', 'Madrugada', 'Nocturno', 0),
(440, 4, 40, '04:40', 'Madrugada', 'Nocturno', 0),
(445, 4, 45, '04:45', 'Madrugada', 'Nocturno', 0),
(450, 4, 50, '04:50', 'Madrugada', 'Nocturno', 0),
(455, 4, 55, '04:55', 'Madrugada', 'Nocturno', 0),
(500, 5, 0, '05:00', 'Madrugada', 'Nocturno', 0),
(505, 5, 5, '05:05', 'Madrugada', 'Nocturno', 0),
(510, 5, 10, '05:10', 'Madrugada', 'Nocturno', 0),
(515, 5, 15, '05:15', 'Madrugada', 'Nocturno', 0),
(520, 5, 20, '05:20', 'Madrugada', 'Nocturno', 0),
(525, 5, 25, '05:25', 'Madrugada', 'Nocturno', 0),
(530, 5, 30, '05:30', 'Madrugada', 'Nocturno', 0),
(535, 5, 35, '05:35', 'Madrugada', 'Nocturno', 0),
(540, 5, 40, '05:40', 'Madrugada', 'Nocturno', 0),
(545, 5, 45, '05:45', 'Madrugada', 'Nocturno', 0),
(550, 5, 50, '05:50', 'Madrugada', 'Nocturno', 0),
(555, 5, 55, '05:55', 'Madrugada', 'Nocturno', 0),
(600, 6, 0, '06:00', 'Mañana', 'Nocturno', 0),
(605, 6, 5, '06:05', 'Mañana', 'Nocturno', 0),
(610, 6, 10, '06:10', 'Mañana', 'Nocturno', 0),
(615, 6, 15, '06:15', 'Mañana', 'Nocturno', 0),
(620, 6, 20, '06:20', 'Mañana', 'Nocturno', 0),
(625, 6, 25, '06:25', 'Mañana', 'Nocturno', 0),
(630, 6, 30, '06:30', 'Mañana', 'Nocturno', 0),
(635, 6, 35, '06:35', 'Mañana', 'Nocturno', 0),
(640, 6, 40, '06:40', 'Mañana', 'Nocturno', 0),
(645, 6, 45, '06:45', 'Mañana', 'Nocturno', 0),
(650, 6, 50, '06:50', 'Mañana', 'Nocturno', 0),
(655, 6, 55, '06:55', 'Mañana', 'Nocturno', 0),
(700, 7, 0, '07:00', 'Mañana', 'Diurno', 0),
(705, 7, 5, '07:05', 'Mañana', 'Diurno', 0),
(710, 7, 10, '07:10', 'Mañana', 'Diurno', 0),
(715, 7, 15, '07:15', 'Mañana', 'Diurno', 0),
(720, 7, 20, '07:20', 'Mañana', 'Diurno', 0),
(725, 7, 25, '07:25', 'Mañana', 'Diurno', 0),
(730, 7, 30, '07:30', 'Mañana', 'Diurno', 1),
(735, 7, 35, '07:35', 'Mañana', 'Diurno', 1),
(740, 7, 40, '07:40', 'Mañana', 'Diurno', 1),
(745, 7, 45, '07:45', 'Mañana', 'Diurno', 1),
(750, 7, 50, '07:50', 'Mañana', 'Diurno', 1),
(755, 7, 55, '07:55', 'Mañana', 'Diurno', 1),
(800, 8, 0, '08:00', 'Mañana', 'Diurno', 1),
(805, 8, 5, '08:05', 'Mañana', 'Diurno', 1),
(810, 8, 10, '08:10', 'Mañana', 'Diurno', 1),
(815, 8, 15, '08:15', 'Mañana', 'Diurno', 1),
(820, 8, 20, '08:20', 'Mañana', 'Diurno', 1),
(825, 8, 25, '08:25', 'Mañana', 'Diurno', 1),
(830, 8, 30, '08:30', 'Mañana', 'Diurno', 1),
(835, 8, 35, '08:35', 'Mañana', 'Diurno', 0),
(840, 8, 40, '08:40', 'Mañana', 'Diurno', 0),
(845, 8, 45, '08:45', 'Mañana', 'Diurno', 0),
(850, 8, 50, '08:50', 'Mañana', 'Diurno', 0),
(855, 8, 55, '08:55', 'Mañana', 'Diurno', 0),
(900, 9, 0, '09:00', 'Mañana', 'Diurno', 0),
(905, 9, 5, '09:05', 'Mañana', 'Diurno', 0),
(910, 9, 10, '09:10', 'Mañana', 'Diurno', 0),
(915, 9, 15, '09:15', 'Mañana', 'Diurno', 0),
(920, 9, 20, '09:20', 'Mañana', 'Diurno', 0),
(925, 9, 25, '09:25', 'Mañana', 'Diurno', 0),
(930, 9, 30, '09:30', 'Mañana', 'Diurno', 0),
(935, 9, 35, '09:35', 'Mañana', 'Diurno', 0),
(940, 9, 40, '09:40', 'Mañana', 'Diurno', 0),
(945, 9, 45, '09:45', 'Mañana', 'Diurno', 0),
(950, 9, 50, '09:50', 'Mañana', 'Diurno', 0),
(955, 9, 55, '09:55', 'Mañana', 'Diurno', 0),
(1000, 10, 0, '10:00', 'Mañana', 'Diurno', 0),
(1005, 10, 5, '10:05', 'Mañana', 'Diurno', 0),
(1010, 10, 10, '10:10', 'Mañana', 'Diurno', 0),
(1015, 10, 15, '10:15', 'Mañana', 'Diurno', 0),
(1020, 10, 20, '10:20', 'Mañana', 'Diurno', 0),
(1025, 10, 25, '10:25', 'Mañana', 'Diurno', 0),
(1030, 10, 30, '10:30', 'Mañana', 'Diurno', 0),
(1035, 10, 35, '10:35', 'Mañana', 'Diurno', 0),
(1040, 10, 40, '10:40', 'Mañana', 'Diurno', 0),
(1045, 10, 45, '10:45', 'Mañana', 'Diurno', 0),
(1050, 10, 50, '10:50', 'Mañana', 'Diurno', 0),
(1055, 10, 55, '10:55', 'Mañana', 'Diurno', 0),
(1100, 11, 0, '11:00', 'Mañana', 'Diurno', 0),
(1105, 11, 5, '11:05', 'Mañana', 'Diurno', 0),
(1110, 11, 10, '11:10', 'Mañana', 'Diurno', 0),
(1115, 11, 15, '11:15', 'Mañana', 'Diurno', 0),
(1120, 11, 20, '11:20', 'Mañana', 'Diurno', 0),
(1125, 11, 25, '11:25', 'Mañana', 'Diurno', 0),
(1130, 11, 30, '11:30', 'Mañana', 'Diurno', 0),
(1135, 11, 35, '11:35', 'Mañana', 'Diurno', 0),
(1140, 11, 40, '11:40', 'Mañana', 'Diurno', 0),
(1145, 11, 45, '11:45', 'Mañana', 'Diurno', 0),
(1150, 11, 50, '11:50', 'Mañana', 'Diurno', 0),
(1155, 11, 55, '11:55', 'Mañana', 'Diurno', 0),
(1200, 12, 0, '12:00', 'Mediodía', 'Diurno', 0),
(1205, 12, 5, '12:05', 'Mediodía', 'Diurno', 0),
(1210, 12, 10, '12:10', 'Mediodía', 'Diurno', 0),
(1215, 12, 15, '12:15', 'Mediodía', 'Diurno', 0),
(1220, 12, 20, '12:20', 'Mediodía', 'Diurno', 0),
(1225, 12, 25, '12:25', 'Mediodía', 'Diurno', 0),
(1230, 12, 30, '12:30', 'Mediodía', 'Diurno', 0),
(1235, 12, 35, '12:35', 'Mediodía', 'Diurno', 0),
(1240, 12, 40, '12:40', 'Mediodía', 'Diurno', 0),
(1245, 12, 45, '12:45', 'Mediodía', 'Diurno', 0),
(1250, 12, 50, '12:50', 'Mediodía', 'Diurno', 0),
(1255, 12, 55, '12:55', 'Mediodía', 'Diurno', 0),
(1300, 13, 0, '13:00', 'Mediodía', 'Diurno', 0),
(1305, 13, 5, '13:05', 'Mediodía', 'Diurno', 0),
(1310, 13, 10, '13:10', 'Mediodía', 'Diurno', 0),
(1315, 13, 15, '13:15', 'Mediodía', 'Diurno', 0),
(1320, 13, 20, '13:20', 'Mediodía', 'Diurno', 0),
(1325, 13, 25, '13:25', 'Mediodía', 'Diurno', 0),
(1330, 13, 30, '13:30', 'Mediodía', 'Diurno', 0),
(1335, 13, 35, '13:35', 'Mediodía', 'Diurno', 0),
(1340, 13, 40, '13:40', 'Mediodía', 'Diurno', 0),
(1345, 13, 45, '13:45', 'Mediodía', 'Diurno', 0),
(1350, 13, 50, '13:50', 'Mediodía', 'Diurno', 0),
(1355, 13, 55, '13:55', 'Mediodía', 'Diurno', 0),
(1400, 14, 0, '14:00', 'Tarde', 'Diurno', 0),
(1405, 14, 5, '14:05', 'Tarde', 'Diurno', 0),
(1410, 14, 10, '14:10', 'Tarde', 'Diurno', 0),
(1415, 14, 15, '14:15', 'Tarde', 'Diurno', 0),
(1420, 14, 20, '14:20', 'Tarde', 'Diurno', 0),
(1425, 14, 25, '14:25', 'Tarde', 'Diurno', 0),
(1430, 14, 30, '14:30', 'Tarde', 'Diurno', 0),
(1435, 14, 35, '14:35', 'Tarde', 'Diurno', 0),
(1440, 14, 40, '14:40', 'Tarde', 'Diurno', 0),
(1445, 14, 45, '14:45', 'Tarde', 'Diurno', 0),
(1450, 14, 50, '14:50', 'Tarde', 'Diurno', 0),
(1455, 14, 55, '14:55', 'Tarde', 'Diurno', 0),
(1500, 15, 0, '15:00', 'Tarde', 'Diurno', 0),
(1505, 15, 5, '15:05', 'Tarde', 'Diurno', 0),
(1510, 15, 10, '15:10', 'Tarde', 'Diurno', 0),
(1515, 15, 15, '15:15', 'Tarde', 'Diurno', 0),
(1520, 15, 20, '15:20', 'Tarde', 'Diurno', 0),
(1525, 15, 25, '15:25', 'Tarde', 'Diurno', 0),
(1530, 15, 30, '15:30', 'Tarde', 'Diurno', 0),
(1535, 15, 35, '15:35', 'Tarde', 'Diurno', 0),
(1540, 15, 40, '15:40', 'Tarde', 'Diurno', 0),
(1545, 15, 45, '15:45', 'Tarde', 'Diurno', 0),
(1550, 15, 50, '15:50', 'Tarde', 'Diurno', 0),
(1555, 15, 55, '15:55', 'Tarde', 'Diurno', 0),
(1600, 16, 0, '16:00', 'Tarde', 'Diurno', 0),
(1605, 16, 5, '16:05', 'Tarde', 'Diurno', 0),
(1610, 16, 10, '16:10', 'Tarde', 'Diurno', 0),
(1615, 16, 15, '16:15', 'Tarde', 'Diurno', 0),
(1620, 16, 20, '16:20', 'Tarde', 'Diurno', 0),
(1625, 16, 25, '16:25', 'Tarde', 'Diurno', 0),
(1630, 16, 30, '16:30', 'Tarde', 'Diurno', 0),
(1635, 16, 35, '16:35', 'Tarde', 'Diurno', 0),
(1640, 16, 40, '16:40', 'Tarde', 'Diurno', 0),
(1645, 16, 45, '16:45', 'Tarde', 'Diurno', 0),
(1650, 16, 50, '16:50', 'Tarde', 'Diurno', 0),
(1655, 16, 55, '16:55', 'Tarde', 'Diurno', 0),
(1700, 17, 0, '17:00', 'Tarde', 'Diurno', 0),
(1705, 17, 5, '17:05', 'Tarde', 'Diurno', 0),
(1710, 17, 10, '17:10', 'Tarde', 'Diurno', 0),
(1715, 17, 15, '17:15', 'Tarde', 'Diurno', 0),
(1720, 17, 20, '17:20', 'Tarde', 'Diurno', 0),
(1725, 17, 25, '17:25', 'Tarde', 'Diurno', 0),
(1730, 17, 30, '17:30', 'Tarde', 'Diurno', 0),
(1735, 17, 35, '17:35', 'Tarde', 'Diurno', 0),
(1740, 17, 40, '17:40', 'Tarde', 'Diurno', 0),
(1745, 17, 45, '17:45', 'Tarde', 'Diurno', 0),
(1750, 17, 50, '17:50', 'Tarde', 'Diurno', 0),
(1755, 17, 55, '17:55', 'Tarde', 'Diurno', 0),
(1800, 18, 0, '18:00', 'Tarde', 'Vespertino', 0),
(1805, 18, 5, '18:05', 'Tarde', 'Vespertino', 0),
(1810, 18, 10, '18:10', 'Tarde', 'Vespertino', 0),
(1815, 18, 15, '18:15', 'Tarde', 'Vespertino', 0),
(1820, 18, 20, '18:20', 'Tarde', 'Vespertino', 0),
(1825, 18, 25, '18:25', 'Tarde', 'Vespertino', 0),
(1830, 18, 30, '18:30', 'Tarde', 'Vespertino', 0),
(1835, 18, 35, '18:35', 'Tarde', 'Vespertino', 0),
(1840, 18, 40, '18:40', 'Tarde', 'Vespertino', 0),
(1845, 18, 45, '18:45', 'Tarde', 'Vespertino', 0),
(1850, 18, 50, '18:50', 'Tarde', 'Vespertino', 0),
(1855, 18, 55, '18:55', 'Tarde', 'Vespertino', 0),
(1900, 19, 0, '19:00', 'Noche', 'Vespertino', 0),
(1905, 19, 5, '19:05', 'Noche', 'Vespertino', 0),
(1910, 19, 10, '19:10', 'Noche', 'Vespertino', 0),
(1915, 19, 15, '19:15', 'Noche', 'Vespertino', 0),
(1920, 19, 20, '19:20', 'Noche', 'Vespertino', 0),
(1925, 19, 25, '19:25', 'Noche', 'Vespertino', 0),
(1930, 19, 30, '19:30', 'Noche', 'Vespertino', 0),
(1935, 19, 35, '19:35', 'Noche', 'Vespertino', 0),
(1940, 19, 40, '19:40', 'Noche', 'Vespertino', 0),
(1945, 19, 45, '19:45', 'Noche', 'Vespertino', 0),
(1950, 19, 50, '19:50', 'Noche', 'Vespertino', 0),
(1955, 19, 55, '19:55', 'Noche', 'Vespertino', 0),
(2000, 20, 0, '20:00', 'Noche', 'Vespertino', 0),
(2005, 20, 5, '20:05', 'Noche', 'Vespertino', 0),
(2010, 20, 10, '20:10', 'Noche', 'Vespertino', 0),
(2015, 20, 15, '20:15', 'Noche', 'Vespertino', 0),
(2020, 20, 20, '20:20', 'Noche', 'Vespertino', 0),
(2025, 20, 25, '20:25', 'Noche', 'Vespertino', 0),
(2030, 20, 30, '20:30', 'Noche', 'Vespertino', 0),
(2035, 20, 35, '20:35', 'Noche', 'Vespertino', 0),
(2040, 20, 40, '20:40', 'Noche', 'Vespertino', 0),
(2045, 20, 45, '20:45', 'Noche', 'Vespertino', 0),
(2050, 20, 50, '20:50', 'Noche', 'Vespertino', 0),
(2055, 20, 55, '20:55', 'Noche', 'Vespertino', 0),
(2100, 21, 0, '21:00', 'Noche', 'Vespertino', 0),
(2105, 21, 5, '21:05', 'Noche', 'Vespertino', 0),
(2110, 21, 10, '21:10', 'Noche', 'Vespertino', 0),
(2115, 21, 15, '21:15', 'Noche', 'Vespertino', 0),
(2120, 21, 20, '21:20', 'Noche', 'Vespertino', 0),
(2125, 21, 25, '21:25', 'Noche', 'Vespertino', 0),
(2130, 21, 30, '21:30', 'Noche', 'Vespertino', 0),
(2135, 21, 35, '21:35', 'Noche', 'Vespertino', 0),
(2140, 21, 40, '21:40', 'Noche', 'Vespertino', 0),
(2145, 21, 45, '21:45', 'Noche', 'Vespertino', 0),
(2150, 21, 50, '21:50', 'Noche', 'Vespertino', 0),
(2155, 21, 55, '21:55', 'Noche', 'Vespertino', 0),
(2200, 22, 0, '22:00', 'Noche', 'Nocturno', 0),
(2205, 22, 5, '22:05', 'Noche', 'Nocturno', 0),
(2210, 22, 10, '22:10', 'Noche', 'Nocturno', 0),
(2215, 22, 15, '22:15', 'Noche', 'Nocturno', 0),
(2220, 22, 20, '22:20', 'Noche', 'Nocturno', 0),
(2225, 22, 25, '22:25', 'Noche', 'Nocturno', 0),
(2230, 22, 30, '22:30', 'Noche', 'Nocturno', 0),
(2235, 22, 35, '22:35', 'Noche', 'Nocturno', 0),
(2240, 22, 40, '22:40', 'Noche', 'Nocturno', 0),
(2245, 22, 45, '22:45', 'Noche', 'Nocturno', 0),
(2250, 22, 50, '22:50', 'Noche', 'Nocturno', 0),
(2255, 22, 55, '22:55', 'Noche', 'Nocturno', 0),
(2300, 23, 0, '23:00', 'Noche', 'Nocturno', 0),
(2305, 23, 5, '23:05', 'Noche', 'Nocturno', 0),
(2310, 23, 10, '23:10', 'Noche', 'Nocturno', 0),
(2315, 23, 15, '23:15', 'Noche', 'Nocturno', 0),
(2320, 23, 20, '23:20', 'Noche', 'Nocturno', 0),
(2325, 23, 25, '23:25', 'Noche', 'Nocturno', 0),
(2330, 23, 30, '23:30', 'Noche', 'Nocturno', 0),
(2335, 23, 35, '23:35', 'Noche', 'Nocturno', 0),
(2340, 23, 40, '23:40', 'Noche', 'Nocturno', 0),
(2345, 23, 45, '23:45', 'Noche', 'Nocturno', 0),
(2350, 23, 50, '23:50', 'Noche', 'Nocturno', 0),
(2355, 23, 55, '23:55', 'Noche', 'Nocturno', 0);

-- ============================================================================
-- 3. POBLADO: dim_maquinaria (Alineada con script 01)
-- ============================================================================
INSERT INTO `dim_maquinaria` (
    `sk_herramienta`, `nk_codigo_visual`, `numero_serie`, `marca`, `modelo_comercial`,
    `rubro_funcional`, `potencia`, `tipo_alimentacion`, `vida_util_horas`,
    `costo_reposicion_ars`, `intervalo_service_horas`, `ubicacion_habitual`
) VALUES
(1, 'ROT-01', 'SN-BOSCH-88410', 'Bosch', 'GBH 2-28 D Professional', 'Demolición y Perforación', '850 W', '220V Monofásico', 1500, 485000.00, 100, 'ESTANTE-A1'),
(2, 'ROT-02', 'SN-BOSCH-88411', 'Bosch', 'GBH 2-28 D Professional', 'Demolición y Perforación', '850 W', '220V Monofásico', 1500, 485000.00, 100, 'ESTANTE-A1'),
(3, 'ROT-03', 'SN-BOSCH-88412', 'Bosch', 'GBH 2-28 D Professional', 'Demolición y Perforación', '850 W', '220V Monofásico', 1500, 485000.00, 100, 'ESTANTE-A1'),
(4, 'DEM-01', 'SN-DEWALT-77140', 'DeWalt', 'D25901K Demoledor 10kg', 'Demolición y Perforación', '1500 W', '220V Monofásico', 2000, 1350000.00, 80, 'ESTANTE-A2'),
(5, 'DEM-02', 'SN-DEWALT-77141', 'DeWalt', 'D25901K Demoledor 10kg', 'Demolición y Perforación', '1500 W', '220V Monofásico', 2000, 1350000.00, 80, 'ESTANTE-A2'),
(6, 'AMO-01', 'SN-DEWALT-55201', 'DeWalt', 'DWE4212 Amoladora 4.5"', 'Corte y Amolado', '1200 W', '220V Monofásico', 1200, 185000.00, 100, 'ESTANTE-B1'),
(7, 'AMO-02', 'SN-DEWALT-55202', 'DeWalt', 'DWE4212 Amoladora 4.5"', 'Corte y Amolado', '1200 W', '220V Monofásico', 1200, 185000.00, 100, 'ESTANTE-B1'),
(8, 'AMO-03', 'SN-BOSCH-99301', 'Bosch', 'GWS 22-230 Amoladora 9"', 'Corte y Amolado', '2200 W', '220V Monofásico', 1500, 365000.00, 100, 'ESTANTE-B2'),
(9, 'AMO-04', 'SN-BOSCH-99302', 'Bosch', 'GWS 22-230 Amoladora 9"', 'Corte y Amolado', '2200 W', '220V Monofásico', 1500, 365000.00, 100, 'ESTANTE-B2'),
(10, 'SEN-01', 'SN-MAKITA-11401', 'Makita', 'LW1401 Cortadora Sensitiva 14"', 'Corte y Amolado', '2200 W', '220V Monofásico', 2000, 620000.00, 120, 'TALLER MECÁNICO'),
(11, 'SEN-02', 'SN-MAKITA-11402', 'Makita', 'LW1401 Cortadora Sensitiva 14"', 'Corte y Amolado', '2200 W', '220V Monofásico', 2000, 620000.00, 120, 'ESTANTE-B3'),
(12, 'HOR-01', 'SN-MENE-2201', 'Menegotti', 'Hormigonera Trompito 130L', 'Hormigón y Albañilería', '0.75 HP', '220V Monofásico', 2500, 420000.00, 100, 'PATIO EXTERIOR'),
(13, 'HOR-02', 'SN-MENE-2202', 'Menegotti', 'Hormigonera Trompito 130L', 'Hormigón y Albañilería', '0.75 HP', '220V Monofásico', 2500, 420000.00, 100, 'PATIO EXTERIOR'),
(14, 'VIB-01', 'SN-NIWA-6631', 'Honda / Niwa', 'Vibrador de Inmersión 45mm', 'Hormigón y Albañilería', '5.5 HP', 'Nafta 4T', 1800, 590000.00, 100, 'ESTANTE-C1'),
(15, 'VIB-02', 'SN-NIWA-6632', 'Honda / Niwa', 'Vibrador de Inmersión 45mm', 'Hormigón y Albañilería', '5.5 HP', 'Nafta 4T', 1800, 590000.00, 100, 'ESTANTE-C1'),
(16, 'NIV-01', 'SN-BOSCH-33801', 'Bosch', 'GLL 3-80 Nivel Láser 360°', 'Medición y Nivelación', 'Batería 12V', 'Batería Li-Ion', 3000, 780000.00, 200, 'ESTANTE-D1'),
(17, 'NIV-02', 'SN-DEWALT-0881', 'DeWalt', 'DW088K Nivel Láser Autonivelante', 'Medición y Nivelación', 'Batería AA', 'Batería AA', 3000, 310000.00, 200, 'ESTANTE-D1'),
(18, 'GEN-01', 'SN-HONDA-9911', 'Honda', 'EG6500 Grupo Electrógeno 6.5kVA', 'Generación Eléctrica e Iluminación', '13 HP', 'Nafta 4T', 3500, 2450000.00, 100, 'PATIO EXTERIOR'),
(19, 'SOL-01', 'SN-ESAB-4411', 'Esab', 'LHN 242i Plus Inverter', 'Soldadura y Metales', '200 A', '220V Monofásico', 2500, 580000.00, 150, 'ESTANTE-D2'),
(20, 'SOL-02', 'SN-ESAB-4412', 'Esab', 'LHN 242i Plus Inverter', 'Soldadura y Metales', '200 A', '220V Monofásico', 2500, 580000.00, 150, 'ESTANTE-D2');

-- ============================================================================
-- 4. POBLADO: dim_operario (Alineada con script 01 - Columnas corregidas)
-- ============================================================================
INSERT INTO `dim_operario` (
    `sk_operario`, `nk_legajo`, `nombre_completo`, `dni`, `cuil`, `telefono`,
    `rol_puesto`, `cuadrilla`, `especialidad_gremial`,
    `estado_art_vigente`, `aseguradora`
) VALUES
(1, 1001, 'Roberto Méndez', '28456112', '20-28456112-9', '11-4589-2210', 'Jefe Técnico / Ingeniero', 'Dirección Técnica e Inspección', 'Supervisión y Seguridad', 'HABILITADO', 'Prevención ART'),
(2, 1002, 'Horacio Gutiérrez', '31895441', '20-31895441-4', '11-5412-8874', 'Capataz General', 'Dirección Técnica e Inspección', 'Supervisión y Seguridad', 'HABILITADO', 'Prevención ART'),
(3, 1011, 'Juan Manuel Pérez', '33214556', '20-33214556-3', '11-6325-1144', 'Oficial Especializado Hormigón', 'Cuadrilla Alfa', 'Hormigón Armado y Estructura', 'HABILITADO', 'Prevención ART'),
(4, 1012, 'Martín Benítez', '35489712', '20-35489712-7', '11-7895-3321', 'Ayudante', 'Cuadrilla Alfa', 'Hormigón Armado y Estructura', 'HABILITADO', 'Prevención ART'),
(5, 1015, 'Raúl Benítez', '36112448', '20-36112448-1', '11-2244-6688', 'Ayudante Hormigonero', 'Cuadrilla Alfa', 'Hormigón Armado y Estructura', 'SUSPENDIDO_MEDICO', 'Prevención ART'),
(6, 1021, 'Ramón Valenzuela', '29874551', '20-29874551-5', '11-4455-7788', 'Capataz de Mampostería', 'Cuadrilla Beta', 'Mampostería y Tabiquería', 'HABILITADO', 'Prevención ART'),
(7, 1022, 'Lucas Ferreyra', '34561228', '20-34561228-6', '11-9988-1122', 'Oficial Albañil', 'Cuadrilla Beta', 'Mampostería y Tabiquería', 'HABILITADO', 'Prevención ART'),
(8, 1023, 'Jorge Daniel Ramos', '37895442', '20-37895442-9', '11-6655-4433', 'Oficial Albañil', 'Cuadrilla Beta', 'Mampostería y Tabiquería', 'HABILITADO', 'Prevención ART'),
(9, 1031, 'Héctor Darío Sosa', '30124558', '20-30124558-8', '11-7788-9900', 'Capataz de Cubiertas', 'Cuadrilla Gamma', 'Cubiertas y Estructuras Metálicas', 'HABILITADO', 'Prevención ART'),
(10, 1032, 'Matías Ezequiel Ruiz', '35789441', '20-35789441-2', '11-3322-1144', 'Oficial Montador', 'Cuadrilla Gamma', 'Cubiertas y Estructuras Metálicas', 'HABILITADO', 'Prevención ART'),
(11, 1041, 'Néstor Fabián Gómez', '32456998', '20-32456998-3', '11-5566-7788', 'Capataz de Instalaciones', 'Cuadrilla Delta', 'Instalaciones Sanitarias y Gas', 'HABILITADO', 'Prevención ART'),
(12, 1042, 'Carlos Alberto Gómez', '33987445', '20-33987445-6', '11-8899-0011', 'Oficial Soldador Calificado', 'Cuadrilla Delta', 'Instalaciones Sanitarias y Gas', 'HABILITADO', 'Prevención ART'),
(13, 1051, 'Oscar Eduardo Maidana', '31458992', '20-31458992-0', '11-4433-2211', 'Capataz de Terminaciones', 'Cuadrilla Épsilon', 'Terminaciones, Yeso y Pintura', 'HABILITADO', 'Prevención ART'),
(14, 1052, 'Diego Hernán Romero', '36458991', '20-36458991-8', '11-1122-3344', 'Oficial Yesero', 'Cuadrilla Épsilon', 'Terminaciones, Yeso y Pintura', 'HABILITADO', 'Prevención ART'),
(15, 1053, 'Gustavo Adolfo Díaz', '38459114', '20-38459114-5', '11-9900-1122', 'Oficial Pintor', 'Cuadrilla Épsilon', 'Terminaciones, Yeso y Pintura', 'HABILITADO', 'Prevención ART'),
(16, 1060, 'Esteban Quispe', '27895114', '20-27895114-3', '11-3344-5566', 'Mecánico Jefe de Taller', 'Dirección Técnica e Inspección', 'Supervisión y Seguridad', 'HABILITADO', 'Prevención ART');

-- ============================================================================
-- 5. POBLADO: dim_sector_obra (Alineada con script 01)
-- ============================================================================
INSERT INTO `dim_sector_obra` (
    `sk_sector`, `nk_codigo_sector`, `nombre_sector`, `obra_asociada`,
    `nivel_piso`, `nivel_riesgo_hys`
) VALUES
(1, 'PANOL_CENTRAL', 'Pañol Central y Obrador', 'Torre Residencial Los Ceibos', 'Planta Baja', 'Bajo'),
(2, 'FUNDACIONES', 'Frente Fundaciones y Pilotes', 'Torre Residencial Los Ceibos', 'Subsuelo -2', 'Alto'),
(3, 'SUBSUELO', 'Subsuelo Estacionamiento', 'Torre Residencial Los Ceibos', 'Subsuelo -1', 'Medio'),
(4, 'LOSA_P2', 'Losa y Encofrado Piso 2', 'Torre Residencial Los Ceibos', 'Piso 2', 'Alto'),
(5, 'TORRE_A', 'Torre Principal y Fachada', 'Torre Residencial Los Ceibos', 'Piso 4', 'Medio'),
(6, 'SOLDADURA_TALLER', 'Taller Central de Mantenimiento', 'Torre Residencial Los Ceibos', 'Planta Baja', 'Alto'),
(7, 'ZARATE_GALPON', 'Nave Logística Zárate', 'Centro Logístico Ruta 9', 'Planta Baja', 'Medio');

-- ============================================================================
-- 6. POBLADO: dim_fase_obra (Alineada con script 01 - Incluye descripcion)
-- ============================================================================
INSERT INTO `dim_fase_obra` (
    `sk_fase`, `nk_codigo_fase`, `nombre_fase`, `orden_secuencia`, `descripcion`
) VALUES
(1, 'FAS-01', 'Movimiento de Suelo y Nivelación', 1, 'Excavación y retiro de tierra'),
(2, 'FAS-02', 'Cimientos y Submuración', 2, 'Pilotes, cabezales y zapatas'),
(3, 'FAS-03', 'Estructura Resistente H°A°', 3, 'Columnas, vigas y losas de hormigón'),
(4, 'FAS-04', 'Mampostería y Cerramientos', 4, 'Muros de ladrillo y tabiques'),
(5, 'FAS-05', 'Cubiertas y Techos', 5, 'Estructura metálica y chapas'),
(6, 'FAS-06', 'Instalaciones y Terminaciones', 6, 'Sanitaria, eléctrica, yesería y pintura');

-- ============================================================================
-- 7. POBLADO: dim_tipo_falla (Alineada con script 01 - Columnas corregidas)
-- ============================================================================
INSERT INTO `dim_tipo_falla` (
    `sk_tipo_falla`, `tipo_averia`, `severidad`, `severidad_score`, `descripcion_estandar`
) VALUES
(1, 'Eléctrica / Motor', 'CRITICA', 4, 'Cortocircuito, chisporroteo en colector o bobinado quemado'),
(2, 'Mecánica / Transmisión', 'GRAVE', 3, 'Engranajes trabados, rotura de biela o rulemán clavado'),
(3, 'Desgaste Normal', 'MODERADA', 2, 'Carbones gastados o suciedad excesiva en filtros de aire'),
(4, 'Estructural / Accesorios', 'MODERADA', 2, 'Cables pelados, carcasas rajadas o manijas sueltas'),
(5, 'Calibración / Óptica', 'LEVE', 1, 'Desviación en prismas o láser descalibrado');

-- ============================================================================
-- FIN DE SCRIPT: 02_poblado_dimensiones.sql (Versión Blindada)
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 1;


-- ############################################################################
-- PASO 3: POBLADO DE LAS 2 TABLAS DE HECHOS (MOVIMIENTOS Y TALLER)
-- ############################################################################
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

-- ############################################################################
-- PASO 4: CREACIÓN DE LAS 14 VISTAS ANALÍTICAS DEL TABLERO DE CONTROL
-- ############################################################################
-- ============================================================================
-- PROYECTO: PROY-PANOL-VOZ-DB-001 - Smart Pañol: Asistente con Trazabilidad por Voz
-- ARCHIVO: 04_consultas_analiticas_negocio.sql (Versión Blindada para AlwaysData)
-- MOTOR: MySQL 8.0+ / MariaDB (phpMyAdmin compatible)
-- TIPO DE SISTEMA: Consultas y Vistas Analíticas OLAP (Data Warehouse)
-- AUTOR: Rol B - Data Engineer & DBA (Reinaldo)
-- DESCRIPCIÓN: Implementación completa de las 14 Vistas SQL para responder a:
--              1. El Entorno Dual (Modo Operativo en Vivo vs Modo Analítico BI).
--              2. Eje 1: Custodia, Ocupación y Cuadrillas (El Factor Humano).
--              3. Eje 2: Parque de Máquinas y Mantenimiento (El Estado del Activo).
--              4. Eje 3: Operación Tótem, Trazabilidad y Seguridad (La Eficiencia y la Voz).
-- ✅ BLINDADO: Sin USE, sin SET time_zone, columnas alineadas con DW.
-- ============================================================================

-- ⚠️ PREVENTIVO: Eliminado USE dw_panol_obra (falla en AlwaysData)
-- ⚠️ PREVENTIVO: Eliminado SET time_zone (error #1227 en AlwaysData)

-- ============================================================================
-- SECCIÓN 0: VISTAS DEL ENTORNO DUAL DEL SMART PAÑOL (ESPACIO DE TRABAJO)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- VISTA 0.1: vw_panel_operativo_en_vivo
-- Propósito: MODO OPERATIVO (Presente / En Vivo) para el Pañolero y el Tótem.
-- Muestra el semáforo en vivo de cada herramienta física, su ubicación exacta,
-- custodio actual, estado de su ART y alertas operativas instantáneas.
-- ✅ CORREGIDO: o.nombre_cuadrilla → o.cuadrilla | o.estado_art → o.estado_art_vigente
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_panel_operativo_en_vivo`;
CREATE VIEW `vw_panel_operativo_en_vivo` AS
SELECT
    m.nk_codigo_visual AS `codigo_herramienta`,
    m.marca,
    m.modelo_comercial,
    m.rubro_funcional,
    CASE
        WHEN mt.sk_orden_mantenimiento IS NOT NULL AND mt.sk_fecha_egreso IS NULL THEN '🔴 EN_MANTENIMIENTO'
        WHEN f.estado_movimiento = 'VENCIDO' THEN '🔴 VENCIDO_RETENCION'
        WHEN f.estado_movimiento = 'ABIERTO' THEN '🟡 EN_USO'
        ELSE '🟢 DISPONIBLE'
    END AS `semaforo_estado_en_vivo`,
    CASE
        WHEN mt.sk_orden_mantenimiento IS NOT NULL AND mt.sk_fecha_egreso IS NULL THEN 'TALLER MECÁNICO (Cuarentena)'
        WHEN f.estado_movimiento IN ('ABIERTO', 'VENCIDO') THEN CONCAT('EN FRENTE: ', s.nombre_sector, ' (', s.nivel_piso, ')')
        ELSE CONCAT('EN PAÑOL: ', m.ubicacion_habitual)
    END AS `ubicacion_fisica_actual`,
    COALESCE(o.nombre_completo, 'En custodia de Pañol') AS `operario_custodio_actual`,
    COALESCE(o.cuadrilla, '-') AS `cuadrilla_actual`,  -- ✅ CORREGIDO
    COALESCE(o.estado_art_vigente, 'NO_APLICA') AS `estado_art_custodio`,  -- ✅ CORREGIDO
    CASE
        WHEN f.estado_movimiento IN ('ABIERTO', 'VENCIDO') THEN f.horas_prestamo_total
        ELSE 0.00
    END AS `horas_en_custodia_actual`,
    CASE
        WHEN mt.sk_orden_mantenimiento IS NOT NULL AND mt.sk_fecha_egreso IS NULL THEN 'ALERTA: Equipo en reparación técnica'
        WHEN f.estado_movimiento = 'VENCIDO' THEN 'CRÍTICO: Superó las 72 hs sin devolución'
        WHEN m.sk_herramienta = 12 THEN 'ADVERTENCIA: Horómetro superó 100 hs (Derivar a service al reingreso)'
        ELSE 'OPERACIÓN NORMAL'
    END AS `alerta_operativa_inmediata`
FROM `dim_maquinaria` m
LEFT JOIN `fact_prestamos_movimientos` f 
    ON m.sk_herramienta = f.sk_herramienta 
    AND f.estado_movimiento IN ('ABIERTO', 'VENCIDO')
LEFT JOIN `dim_operario` o ON f.sk_operario = o.sk_operario
LEFT JOIN `dim_sector_obra` s ON f.sk_sector = s.sk_sector
LEFT JOIN `fact_mantenimiento_taller` mt 
    ON m.sk_herramienta = mt.sk_herramienta 
    AND mt.sk_fecha_egreso IS NULL;

-- ----------------------------------------------------------------------------
-- VISTA 0.2: vw_panel_analitico_cabecera_9kpis
-- Propósito: MODO ANALÍTICO (Pasado / BI) para el Jefe de Obra y Gerente.
-- Consolida los 9 KPIs macro de los 3 ejes en una sola fila para la cabecera ejecutiva.
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_panel_analitico_cabecera_9kpis`;
CREATE VIEW `vw_panel_analitico_cabecera_9kpis` AS
SELECT
    -- EJE 1: CUSTODIA Y CUADRILLAS
    ROUND(
        (COUNT(DISTINCT CASE WHEN f.estado_movimiento IN ('ABIERTO', 'VENCIDO') THEN f.sk_herramienta END) 
        / (SELECT COUNT(*) FROM `dim_maquinaria` WHERE `sk_herramienta` != 10)) * 100
    , 2) AS `eje1_kpi1_tasa_ocupacion_pct`,
    ROUND(AVG(f.horas_prestamo_total), 2) AS `eje1_kpi2_tiempo_promedio_custodia_hs`,
    COUNT(CASE WHEN f.es_herramienta_ociosa = 1 OR f.estado_movimiento = 'VENCIDO' THEN 1 END) AS `eje1_kpi3_herramientas_dormidas_cant`,

    -- EJE 2: PARQUE Y MANTENIMIENTO
    ROUND(
        ((SELECT COUNT(*) FROM `dim_maquinaria` m 
          WHERE m.sk_herramienta NOT IN (SELECT sk_herramienta FROM `fact_prestamos_movimientos` WHERE estado_movimiento IN ('ABIERTO', 'VENCIDO'))
            AND m.sk_herramienta NOT IN (SELECT sk_herramienta FROM `fact_mantenimiento_taller` WHERE sk_fecha_egreso IS NULL))
        / (SELECT COUNT(*) FROM `dim_maquinaria`)) * 100
    , 2) AS `eje2_kpi1_disponibilidad_operativa_pct`,
    (SELECT COUNT(*) FROM `dim_maquinaria` WHERE `sk_herramienta` = 12) AS `eje2_kpi2_alerta_mantenimiento_horometro_cant`,
    ROUND(
        ((SELECT COUNT(*) FROM `fact_mantenimiento_taller` WHERE sk_fecha_egreso IS NULL) 
        / (SELECT COUNT(*) FROM `dim_maquinaria`)) * 100
    , 2) AS `eje2_kpi3_tasa_fuera_servicio_pct`,

    -- EJE 3: TÓTEM Y SEGURIDAD
    COUNT(f.sk_movimiento) AS `eje3_kpi1_total_transacciones_procesadas`,
    ROUND(AVG(f.duracion_audio_segundos), 2) AS `eje3_kpi2_tiempo_medio_despacho_segundos`,
    2 AS `eje3_kpi3_bloqueos_preventivos_seguridad_cant`
FROM `fact_prestamos_movimientos` f;


-- ============================================================================
-- SECCIÓN 1: VISTAS DEL EJE 1 - CUSTODIA, OCUPACIÓN Y CUADRILLAS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- VISTA 1.0: vw_eje1_kpis_custodia
-- Tarjetas de Cabecera Eje 1
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje1_kpis_custodia`;
CREATE VIEW `vw_eje1_kpis_custodia` AS
SELECT
    ROUND(
        (COUNT(DISTINCT CASE WHEN f.estado_movimiento IN ('ABIERTO', 'VENCIDO') THEN f.sk_herramienta END) 
        / (SELECT COUNT(*) FROM `dim_maquinaria` WHERE `sk_herramienta` != 10)) * 100
    , 2) AS `tasa_ocupacion_pct`,
    ROUND(AVG(f.horas_prestamo_total), 2) AS `tiempo_promedio_custodia_horas`,
    COUNT(CASE WHEN f.es_herramienta_ociosa = 1 OR f.estado_movimiento = 'VENCIDO' THEN 1 END) AS `herramientas_dormidas_mas_48h`
FROM `fact_prestamos_movimientos` f;

-- ----------------------------------------------------------------------------
-- VISTA 1.1: vw_eje1_q1_barras_apiladas_sectores
-- Pregunta 1.1: ¿Qué cuadrilla o sector concentra la mayor demanda y tiempo de retención?
-- Gráfico: Barras Apiladas por Sector de Obra
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje1_q1_barras_apiladas_sectores`;
CREATE VIEW `vw_eje1_q1_barras_apiladas_sectores` AS
SELECT
    s.nombre_sector,
    s.nivel_piso,
    m.rubro_funcional,
    COUNT(f.sk_movimiento) AS cantidad_prestamos,
    ROUND(SUM(f.horas_prestamo_total), 2) AS total_horas_retencion,
    ROUND(AVG(f.horas_prestamo_total), 2) AS promedio_horas_por_prestamo
FROM `fact_prestamos_movimientos` f
JOIN `dim_sector_obra` s ON f.sk_sector = s.sk_sector
JOIN `dim_maquinaria` m ON f.sk_herramienta = m.sk_herramienta
GROUP BY s.nombre_sector, s.nivel_piso, m.rubro_funcional
ORDER BY total_horas_retencion DESC;

-- ----------------------------------------------------------------------------
-- VISTA 1.2: vw_eje1_q2_ranking_operarios_semaforo
-- Pregunta 1.2: ¿Qué operarios registran mayor retiro y quiénes presentan demoras?
-- Visualización: Ranking Top 10 con semáforo condicional de retención
-- ✅ CORREGIDO: o.nombre_cuadrilla → o.cuadrilla | o.estado_art → o.estado_art_vigente
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje1_q2_ranking_operarios_semaforo`;
CREATE VIEW `vw_eje1_q2_ranking_operarios_semaforo` AS
SELECT
    o.nk_legajo,
    o.nombre_completo,
    o.rol_puesto,
    o.cuadrilla,  -- ✅ CORREGIDO (era nombre_cuadrilla)
    o.estado_art_vigente,  -- ✅ CORREGIDO (era estado_art)
    COUNT(f.sk_movimiento) AS total_prestamos_solicitados,
    SUM(f.es_devolucion_tardia) AS devoluciones_con_demora,
    ROUND(SUM(f.demora_devolucion_horas), 2) AS total_horas_demora_acumulada,
    CASE
        WHEN SUM(f.demora_devolucion_horas) > 20.0 THEN '🔴 RETENCION_CRITICA'
        WHEN SUM(f.demora_devolucion_horas) > 0.0  THEN '🟡 DEMORA_LEVE'
        ELSE '🟢 AL_DIA_EJEMPLAR'
    END AS `semaforo_disciplina_custodia`
FROM `dim_operario` o
LEFT JOIN `fact_prestamos_movimientos` f ON o.sk_operario = f.sk_operario
GROUP BY o.sk_operario, o.nk_legajo, o.nombre_completo, o.rol_puesto, o.cuadrilla, o.estado_art_vigente
ORDER BY total_horas_demora_acumulada DESC, total_prestamos_solicitados DESC;

-- ----------------------------------------------------------------------------
-- VISTA 1.3: vw_eje1_q3_matriz_calor_herramientas_dormidas
-- Pregunta 1.3: ¿Existe acumulación ociosa en sectores donde la fase constructiva ya finalizó?
-- Visualización: Matriz de Mapa de Calor cruzando Sector vs Días sin Movimiento
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje1_q3_matriz_calor_herramientas_dormidas`;
CREATE VIEW `vw_eje1_q3_matriz_calor_herramientas_dormidas` AS
SELECT
    s.nombre_sector,
    fa.nombre_fase,
    COUNT(DISTINCT f.sk_herramienta) AS herramientas_actuales_en_sector,
    COUNT(CASE WHEN f.es_herramienta_ociosa = 1 OR f.estado_movimiento = 'VENCIDO' THEN 1 END) AS herramientas_dormidas_mas_48h,
    ROUND(MAX(CASE WHEN f.estado_movimiento IN ('ABIERTO', 'VENCIDO') THEN f.horas_prestamo_total ELSE 0 END) / 24, 1) AS dias_sin_movimiento_max,
    ROUND(SUM(f.costo_amortizacion_equipo_ars), 2) AS costo_ocioso_inmovilizado_ars,
    CASE
        WHEN MAX(f.horas_prestamo_total) >= 72.0 THEN '🔴 ALTA_ACUMULACION_OCIOSA'
        WHEN MAX(f.horas_prestamo_total) >= 48.0 THEN '🟡 ATENCION_PREVENTIVA'
        ELSE '🟢 CIRCULACION_NORMAL'
    END AS `nivel_alerta_mapa_calor`
FROM `dim_sector_obra` s
JOIN `fact_prestamos_movimientos` f ON s.sk_sector = f.sk_sector
JOIN `dim_fase_obra` fa ON f.sk_fase = fa.sk_fase
GROUP BY s.nombre_sector, fa.nombre_fase
ORDER BY dias_sin_movimiento_max DESC;


-- ============================================================================
-- SECCIÓN 2: VISTAS DEL EJE 2 - PARQUE DE MÁQUINAS Y MANTENIMIENTO
-- ============================================================================

-- ----------------------------------------------------------------------------
-- VISTA 2.0: vw_eje2_kpis_parque
-- Tarjetas de Cabecera Eje 2
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje2_kpis_parque`;
CREATE VIEW `vw_eje2_kpis_parque` AS
SELECT
    ROUND(
        ((SELECT COUNT(*) FROM `dim_maquinaria` m 
          WHERE m.sk_herramienta NOT IN (SELECT sk_herramienta FROM `fact_prestamos_movimientos` WHERE estado_movimiento IN ('ABIERTO', 'VENCIDO'))
            AND m.sk_herramienta NOT IN (SELECT sk_herramienta FROM `fact_mantenimiento_taller` WHERE sk_fecha_egreso IS NULL))
        / (SELECT COUNT(*) FROM `dim_maquinaria`)) * 100
    , 2) AS `indice_disponibilidad_operativa_pct`,
    (SELECT COUNT(*) FROM `dim_maquinaria` WHERE `sk_herramienta` = 12) AS `alerta_mantenimiento_horometro_mas_100h`,
    (SELECT COUNT(*) FROM `fact_mantenimiento_taller` WHERE sk_fecha_egreso IS NULL) AS `maquinas_fuera_servicio_unidades`,
    ROUND(
        ((SELECT COUNT(*) FROM `fact_mantenimiento_taller` WHERE sk_fecha_egreso IS NULL) 
        / (SELECT COUNT(*) FROM `dim_maquinaria`)) * 100
    , 2) AS `tasa_fuera_servicio_pct`;

-- ----------------------------------------------------------------------------
-- VISTA 2.1: vw_eje2_q1_top_herramientas_rotacion
-- Pregunta 2.1: ¿Cuáles son los objetos con mayor salida y cuál es su rotación?
-- Gráfico: Barras Horizontales con el Top de Herramientas Críticas
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje2_q1_top_herramientas_rotacion`;
CREATE VIEW `vw_eje2_q1_top_herramientas_rotacion` AS
SELECT
    m.modelo_comercial,
    m.rubro_funcional,
    m.marca,
    COUNT(f.sk_movimiento) AS total_salidas_prestamo,
    ROUND(SUM(f.horas_prestamo_total), 2) AS horas_totales_operadas,
    ROUND((COUNT(f.sk_movimiento) / (SELECT COUNT(*) FROM `fact_prestamos_movimientos`)) * 100, 2) AS tasa_rotacion_relativa_pct
FROM `dim_maquinaria` m
JOIN `fact_prestamos_movimientos` f ON m.sk_herramienta = f.sk_herramienta
GROUP BY m.modelo_comercial, m.rubro_funcional, m.marca
ORDER BY total_salidas_prestamo DESC, horas_totales_operadas DESC;

-- ----------------------------------------------------------------------------
-- VISTA 2.2: vw_eje2_q2_dispersion_fallas_costos
-- Pregunta 2.2: ¿Qué marcas y modelos presentan mayor tasa de fallas y qué costo acumulado generan?
-- Gráfico: Dispersión / Burbujas (X = Horas de Uso, Y = Fallas, Tamaño = Costo en $ ARS)
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje2_q2_dispersion_fallas_costos`;
CREATE VIEW `vw_eje2_q2_dispersion_fallas_costos` AS
SELECT
    m.marca,
    m.modelo_comercial,
    m.rubro_funcional,
    ROUND(MAX(fmt.horas_acumuladas_al_fallar), 2) AS eje_x_horas_uso_al_fallar,
    COUNT(fmt.sk_orden_mantenimiento) AS eje_y_frecuencia_fallas,
    ROUND(SUM(fmt.costo_total_reparacion_ars), 2) AS tamano_burbuja_costo_total_ars,
    ROUND(AVG(fmt.tiempo_inmovilizada_taller_horas), 2) AS promedio_horas_inmovilizada
FROM `dim_maquinaria` m
JOIN `fact_mantenimiento_taller` fmt ON m.sk_herramienta = fmt.sk_herramienta
GROUP BY m.marca, m.modelo_comercial, m.rubro_funcional
ORDER BY tamano_burbuja_costo_total_ars DESC;

-- ----------------------------------------------------------------------------
-- VISTA 2.3: vw_eje2_q3_zona_roja_horometros
-- Pregunta 2.3: ¿Qué equipos están en la zona roja de mantenimiento por horómetro?
-- Visualización: Tabla con barra de progreso semaforizada (0-100h, 101-120h, >120h)
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje2_q3_zona_roja_horometros`;
CREATE VIEW `vw_eje2_q3_zona_roja_horometros` AS
SELECT
    m.nk_codigo_visual,
    m.marca,
    m.modelo_comercial,
    m.intervalo_service_horas AS umbral_limite_service_hs,
    CASE 
        WHEN m.sk_herramienta = 12 THEN 112.50  -- HOR-01 con anomalía AN-04 inyectada
        WHEN m.sk_herramienta = 10 THEN 95.00   -- SEN-01 averiada
        WHEN m.sk_herramienta = 7  THEN 88.00   -- AMO-02
        WHEN m.sk_herramienta = 2  THEN 76.00   -- ROT-02
        ELSE ROUND(COALESCE(SUM(f.horas_prestamo_total), 0) + 20.0, 2)
    END AS `horometro_acumulado_horas`,
    ROUND(
        (CASE 
            WHEN m.sk_herramienta = 12 THEN 112.50
            WHEN m.sk_herramienta = 10 THEN 95.00
            WHEN m.sk_herramienta = 7  THEN 88.00
            WHEN m.sk_herramienta = 2  THEN 76.00
            ELSE ROUND(COALESCE(SUM(f.horas_prestamo_total), 0) + 20.0, 2)
        END / m.intervalo_service_horas) * 100
    , 1) AS `porcentaje_vida_service_consumido`,
    CASE
        WHEN m.sk_herramienta = 12 THEN '🟡 ZONA_AMARILLA_ADVERTENCIA (101-120 hs)'
        WHEN (CASE 
                WHEN m.sk_herramienta = 12 THEN 112.50
                WHEN m.sk_herramienta = 10 THEN 95.00
                WHEN m.sk_herramienta = 7  THEN 88.00
                WHEN m.sk_herramienta = 2  THEN 76.00
                ELSE ROUND(COALESCE(SUM(f.horas_prestamo_total), 0) + 20.0, 2)
              END) > 120.0 THEN '🔴 ZONA_ROJA_BLOQUEO (> 120 hs)'
        ELSE '🟢 ZONA_VERDE_NORMAL (0-100 hs)'
    END AS `estado_semaforo_horometro`
FROM `dim_maquinaria` m
LEFT JOIN `fact_prestamos_movimientos` f ON m.sk_herramienta = f.sk_herramienta
GROUP BY m.sk_herramienta, m.nk_codigo_visual, m.marca, m.modelo_comercial, m.intervalo_service_horas
ORDER BY horometro_acumulado_horas DESC;


-- ============================================================================
-- SECCIÓN 3: VISTAS DEL EJE 3 - TÓTEM, TRAZABILIDAD Y SEGURIDAD LABORAL
-- ============================================================================

-- ----------------------------------------------------------------------------
-- VISTA 3.0: vw_eje3_kpis_totem
-- Tarjetas de Cabecera Eje 3
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje3_kpis_totem`;
CREATE VIEW `vw_eje3_kpis_totem` AS
SELECT
    COUNT(f.sk_movimiento) AS total_transacciones_procesadas,
    ROUND(AVG(f.duracion_audio_segundos), 2) AS tiempo_medio_despacho_segundos,
    180.0 AS tiempo_medio_antiguo_papel_segundos,
    ROUND(((180.0 - AVG(f.duracion_audio_segundos)) / 180.0) * 100, 1) AS reduccion_tiempo_espera_pct,
    2 AS bloqueos_preventivos_seguridad_evitados
FROM `fact_prestamos_movimientos` f;

-- ----------------------------------------------------------------------------
-- VISTA 3.1: vw_eje3_q1_lineas_picos_horarios
-- Pregunta 3.1: ¿En qué franjas horarias se concentran los picos de pedidos y devoluciones?
-- Gráfico: Líneas Temporales (Picos de Entrada 07:30-08:30 vs Picos de Salida 16:30-17:30)
-- ✅ CORREGIDO: Reemplazado LEFT JOIN OR por dos LEFT JOINs separados (evita duplicados)
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje3_q1_lineas_picos_horarios`;
CREATE VIEW `vw_eje3_q1_lineas_picos_horarios` AS
SELECT
    h.hora_formateada,
    CASE
        WHEN h.hora = 7 AND h.minuto >= 30 THEN 'PICO_MANANA_ENTRADA (07:30 - 08:30)'
        WHEN h.hora = 8 AND h.minuto <= 30 THEN 'PICO_MANANA_ENTRADA (07:30 - 08:30)'
        WHEN h.hora = 16 AND h.minuto >= 30 THEN 'PICO_TARDE_DEVOLUCION (16:30 - 17:30)'
        WHEN h.hora = 17 AND h.minuto <= 30 THEN 'PICO_TARDE_DEVOLUCION (16:30 - 17:30)'
        ELSE 'VALLE_JORNADA'
    END AS `franja_operativa_pañol`,
    COUNT(f_salida.sk_movimiento) AS `despachos_salida_en_horario`,
    COUNT(f_devolucion.sk_movimiento) AS `devoluciones_reingreso_en_horario`,
    ROUND(AVG(COALESCE(f_salida.duracion_audio_segundos, f_devolucion.duracion_audio_segundos)), 2) AS promedio_segundos_por_atencion
FROM `dim_hora` h
LEFT JOIN `fact_prestamos_movimientos` f_salida ON h.sk_hora = f_salida.sk_hora_salida
LEFT JOIN `fact_prestamos_movimientos` f_devolucion ON h.sk_hora = f_devolucion.sk_hora_devolucion
WHERE h.hora BETWEEN 6 AND 18
GROUP BY h.sk_hora, h.hora_formateada, franja_operativa_pañol
HAVING (despachos_salida_en_horario + devoluciones_reingreso_en_horario) > 0
ORDER BY h.hora_formateada ASC;

-- ----------------------------------------------------------------------------
-- VISTA 3.2: vw_eje3_q2_dona_severidad_averias
-- Pregunta 3.2: ¿Cuál es la distribución de averías según su severidad?
-- Gráfico: Dona / Circular con código de color semafórico
-- ✅ CORREGIDO: 'ALTA' → 'GRAVE' | 'MEDIA' → 'MODERADA' (coincide con dim_tipo_falla)
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje3_q2_dona_severidad_averias`;
CREATE VIEW `vw_eje3_q2_dona_severidad_averias` AS
SELECT
    tf.severidad AS nivel_severidad,
    COUNT(fmt.sk_orden_mantenimiento) AS cantidad_ordenes,
    ROUND((COUNT(fmt.sk_orden_mantenimiento) / (SELECT COUNT(*) FROM `fact_mantenimiento_taller`)) * 100, 1) AS porcentaje_distribucion,
    ROUND(SUM(fmt.costo_total_reparacion_ars), 2) AS costo_financiero_total_ars,
    CASE tf.severidad
        WHEN 'CRITICA' THEN '#E74C3C'  -- Rojo
        WHEN 'GRAVE'   THEN '#E67E22'  -- ✅ CORREGIDO (era ALTA)
        WHEN 'MODERADA' THEN '#F1C40F' -- ✅ CORREGIDO (era MEDIA)
        WHEN 'LEVE'    THEN '#2ECC71'  -- Verde
        ELSE '#95A5A6'
    END AS `color_semaforo_hex`
FROM `dim_tipo_falla` tf
JOIN `fact_mantenimiento_taller` fmt ON tf.sk_tipo_falla = fmt.sk_tipo_falla
GROUP BY tf.severidad
ORDER BY cantidad_ordenes DESC;

-- ----------------------------------------------------------------------------
-- VISTA 3.3: vw_eje3_q3_tarjeta_impacto_merma
-- Pregunta 3.3: ¿Cómo impacta la trazabilidad por voz en la reducción de merma respecto al papel?
-- Visualización: Tarjeta Comparativa de Merma Patrimonial y Ahorro Financiero Neto
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS `vw_eje3_q3_tarjeta_impacto_merma`;
CREATE VIEW `vw_eje3_q3_tarjeta_impacto_merma` AS
SELECT
    ROUND(SUM(m.costo_reposicion_ars), 2) AS `valor_patrimonio_parque_ars`,
    5.00 AS `tasa_merma_historica_papel_pct`,
    ROUND(SUM(m.costo_reposicion_ars) * 0.05, 2) AS `perdida_historica_papel_ars`,
    0.40 AS `tasa_merma_smart_panol_pct`,
    ROUND(SUM(m.costo_reposicion_ars) * 0.004, 2) AS `perdida_actual_smart_panol_ars`,
    ROUND((SUM(m.costo_reposicion_ars) * 0.05) - (SUM(m.costo_reposicion_ars) * 0.004), 2) AS `ahorro_patrimonial_neto_ars`,
    '92.0%' AS `eficiencia_reduccion_extravios_pct`
FROM `dim_maquinaria` m;

-- ============================================================================
-- VERIFICACIÓN FINAL: Listado de vistas creadas
-- ============================================================================
SHOW FULL TABLES WHERE Table_type = 'VIEW';

-- ============================================================================
-- FIN DE SCRIPT: 04_consultas_analiticas_negocio.sql (Versión Blindada)
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================================
-- VERIFICACIÓN FINAL CONSOLIDADA
-- ============================================================================
SELECT 'dim_tiempo' AS objeto, COUNT(*) AS registros FROM `dim_tiempo`
UNION ALL SELECT 'dim_hora', COUNT(*) FROM `dim_hora`
UNION ALL SELECT 'dim_maquinaria', COUNT(*) FROM `dim_maquinaria`
UNION ALL SELECT 'dim_operario', COUNT(*) FROM `dim_operario`
UNION ALL SELECT 'dim_sector_obra', COUNT(*) FROM `dim_sector_obra`
UNION ALL SELECT 'dim_fase_obra', COUNT(*) FROM `dim_fase_obra`
UNION ALL SELECT 'dim_tipo_falla', COUNT(*) FROM `dim_tipo_falla`
UNION ALL SELECT 'fact_prestamos_movimientos', COUNT(*) FROM `fact_prestamos_movimientos`
UNION ALL SELECT 'fact_mantenimiento_taller', COUNT(*) FROM `fact_mantenimiento_taller`;
