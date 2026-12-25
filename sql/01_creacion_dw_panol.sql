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