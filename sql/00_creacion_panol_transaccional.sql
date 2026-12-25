-- ============================================================================
-- PROYECTO: PROY-PANOL-VOZ-DB-001 - Smart Pañol: Asistente con Trazabilidad por Voz
-- ARCHIVO: 00_creacion_panol_transaccional.sql
-- MOTOR: MySQL 8.0+ / MariaDB (phpMyAdmin compatible)
-- TIPO DE SISTEMA: OLTP Transaccional Operativo Completo (Normalizado en 3FN)
-- AUTOR: Rol B - Data Engineer & DBA (Reinaldo)
-- DESCRIPCIÓN: 13 Tablas relacionales en 5 módulos operativos con auditoría de voz,
--              estados finitos, horómetros de desgaste y 5 anomalías inyectadas (AN-01 a AN-05).
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 0;
SET NAMES utf8mb4;
SET time_zone = '-03:00';

-- ----------------------------------------------------------------------------
-- ELIMINACIÓN DE TABLAS PREVIAS (DROP INVERSO)
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS `ordenes_taller`;
DROP TABLE IF EXISTS `reportes_falla`;
DROP TABLE IF EXISTS `auditoria_comandos_voz`;
DROP TABLE IF EXISTS `transacciones_movimientos`;
DROP TABLE IF EXISTS `inventario_herramientas`;
DROP TABLE IF EXISTS `modelos_maquinaria`;
DROP TABLE IF EXISTS `rubros_maquinaria`;
DROP TABLE IF EXISTS `habilitaciones_art`;
DROP TABLE IF EXISTS `empleados`;
DROP TABLE IF EXISTS `cuadrillas`;
DROP TABLE IF EXISTS `sectores_obra`;
DROP TABLE IF EXISTS `fases_obra`;
DROP TABLE IF EXISTS `obras`;

-- ============================================================================
-- 1. DDL: ESTRUCTURA RELACIONAL EN 3FN (13 TABLAS)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- MÓDULO 1: INFRAESTRUCTURA Y FRENTES DE OBRA
-- ----------------------------------------------------------------------------
CREATE TABLE `obras` (
    `id_obra`               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `codigo_obra`           VARCHAR(20) NOT NULL UNIQUE,
    `nombre`                VARCHAR(120) NOT NULL,
    `direccion`             VARCHAR(150) NOT NULL,
    `localidad`             VARCHAR(100) NOT NULL,
    `provincia`             VARCHAR(50) NOT NULL DEFAULT 'Buenos Aires',
    `superficie_m2`         DECIMAL(10,2) NOT NULL,
    `estado`                VARCHAR(30) NOT NULL DEFAULT 'En Ejecución'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `fases_obra` (
    `id_fase`               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `codigo_fase`           VARCHAR(20) NOT NULL UNIQUE,
    `nombre_fase`           VARCHAR(100) NOT NULL,
    `orden_secuencia`       TINYINT UNSIGNED NOT NULL,
    `descripcion`           VARCHAR(255) NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `sectores_obra` (
    `id_sector`             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `codigo_sector`         VARCHAR(30) NOT NULL UNIQUE,
    `nombre_sector`         VARCHAR(80) NOT NULL,
    `id_obra`               INT UNSIGNED NOT NULL,
    `nivel_piso`            VARCHAR(30) NOT NULL,
    `nivel_riesgo`          VARCHAR(20) NOT NULL DEFAULT 'Medio',
    CONSTRAINT `fk_sec_obra` FOREIGN KEY (`id_obra`) REFERENCES `obras` (`id_obra`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- MÓDULO 2: PERSONAL, CUADRILLAS Y SEGURIDAD LABORAL (ART)
-- ----------------------------------------------------------------------------
CREATE TABLE `cuadrillas` (
    `id_cuadrilla`          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `codigo_cuadrilla`      VARCHAR(20) NOT NULL UNIQUE,
    `nombre_cuadrilla`      VARCHAR(80) NOT NULL,
    `especialidad`          VARCHAR(80) NOT NULL,
    `turno`                 VARCHAR(30) NOT NULL DEFAULT 'Diurno Completo'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `empleados` (
    `id_empleado`           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `legajo`                INT UNSIGNED NOT NULL UNIQUE,
    `dni`                   VARCHAR(15) NOT NULL UNIQUE,
    `cuil`                  VARCHAR(20) NOT NULL UNIQUE,
    `nombre`                VARCHAR(80) NOT NULL,
    `apellido`              VARCHAR(80) NOT NULL,
    `rol_puesto`            VARCHAR(50) NOT NULL,
    `id_cuadrilla`          INT UNSIGNED NOT NULL,
    `telefono`              VARCHAR(30) NOT NULL,
    `fecha_ingreso`         DATE NOT NULL,
    `estado_laboral`        VARCHAR(30) NOT NULL DEFAULT 'Activo',
    CONSTRAINT `fk_emp_cuadrilla` FOREIGN KEY (`id_cuadrilla`) REFERENCES `cuadrillas` (`id_cuadrilla`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `habilitaciones_art` (
    `id_habilitacion`       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `id_empleado`           INT UNSIGNED NOT NULL UNIQUE,
    `estado_art`            VARCHAR(30) NOT NULL DEFAULT 'HABILITADO' 
        CHECK (`estado_art` IN ('HABILITADO', 'SUSPENDIDO_MEDICO', 'SANCION_HYS')),
    `aseguradora`           VARCHAR(80) NOT NULL DEFAULT 'Prevención ART',
    `fecha_vencimiento_poliza` DATE NOT NULL,
    `fecha_ultimo_examen`   DATE NOT NULL,
    `observaciones`         VARCHAR(255) NULL,
    CONSTRAINT `fk_art_empleado` FOREIGN KEY (`id_empleado`) REFERENCES `empleados` (`id_empleado`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- MÓDULO 3: CATÁLOGO DE MAQUINARIA, PARQUE Y STOCK
-- ----------------------------------------------------------------------------
CREATE TABLE `rubros_maquinaria` (
    `id_rubro`              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `codigo_rubro`          VARCHAR(20) NOT NULL UNIQUE,
    `nombre_rubro`          VARCHAR(60) NOT NULL,
    `descripcion`           VARCHAR(255) NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `modelos_maquinaria` (
    `id_modelo`             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `id_rubro`              INT UNSIGNED NOT NULL,
    `marca`                 VARCHAR(50) NOT NULL,
    `modelo_comercial`      VARCHAR(80) NOT NULL,
    `potencia`              VARCHAR(30) NOT NULL,
    `tipo_alimentacion`     VARCHAR(30) NOT NULL,
    `vida_util_horas`       INT UNSIGNED NOT NULL DEFAULT 2000,
    `costo_reposicion_ars`  DECIMAL(14,2) NOT NULL,
    `intervalo_service_horas` INT UNSIGNED NOT NULL DEFAULT 100,
    CONSTRAINT `fk_mod_rubro` FOREIGN KEY (`id_rubro`) REFERENCES `rubros_maquinaria` (`id_rubro`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `inventario_herramientas` (
    `id_herramienta`        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `codigo_visual`         VARCHAR(20) NOT NULL UNIQUE,
    `numero_serie`          VARCHAR(50) NOT NULL UNIQUE,
    `id_modelo`             INT UNSIGNED NOT NULL,
    `estado_actual`         VARCHAR(30) NOT NULL DEFAULT 'DISPONIBLE'
        CHECK (`estado_actual` IN ('DISPONIBLE', 'EN_USO', 'EN_MANTENIMIENTO', 'BAJA')),
    `ubicacion_estante`     VARCHAR(40) NOT NULL DEFAULT 'ESTANTE-A1',
    `id_sector_actual`      INT UNSIGNED NOT NULL,
    `id_empleado_poseedor`  INT UNSIGNED NULL,
    `horometro_acumulado_horas` DECIMAL(8,2) NOT NULL DEFAULT 0.00,
    `fecha_adquisicion`     DATE NOT NULL,
    `fecha_ultimo_service`   DATE NULL,
    CONSTRAINT `fk_inv_modelo` FOREIGN KEY (`id_modelo`) REFERENCES `modelos_maquinaria` (`id_modelo`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_inv_sector` FOREIGN KEY (`id_sector_actual`) REFERENCES `sectores_obra` (`id_sector`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_inv_empleado` FOREIGN KEY (`id_empleado_poseedor`) REFERENCES `empleados` (`id_empleado`) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- MÓDULO 4: OPERACIÓN DE PAÑOL, TRAZABILIDAD Y AUDITORÍA DE VOZ
-- ----------------------------------------------------------------------------
CREATE TABLE `transacciones_movimientos` (
    `id_transaccion`        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `id_herramienta`        INT UNSIGNED NOT NULL,
    `id_empleado`           INT UNSIGNED NOT NULL,
    `id_sector_destino`     INT UNSIGNED NOT NULL,
    `id_fase`               INT UNSIGNED NOT NULL,
    `tipo_movimiento`       VARCHAR(20) NOT NULL DEFAULT 'PRESTAMO'
        CHECK (`tipo_movimiento` IN ('PRESTAMO', 'DEVOLUCION', 'TRANSFERENCIA')),
    `fecha_hora_salida`     DATETIME NOT NULL,
    `fecha_hora_devolucion_esperada` DATETIME NOT NULL,
    `fecha_hora_devolucion_real`     DATETIME NULL,
    `duracion_horas`        DECIMAL(6,2) NULL,
    `estado_movimiento`     VARCHAR(20) NOT NULL DEFAULT 'ABIERTO'
        CHECK (`estado_movimiento` IN ('ABIERTO', 'CERRADO', 'VENCIDO')),
    CONSTRAINT `fk_tra_herramienta` FOREIGN KEY (`id_herramienta`) REFERENCES `inventario_herramientas` (`id_herramienta`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_tra_empleado` FOREIGN KEY (`id_empleado`) REFERENCES `empleados` (`id_empleado`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_tra_sector` FOREIGN KEY (`id_sector_destino`) REFERENCES `sectores_obra` (`id_sector`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_tra_fase` FOREIGN KEY (`id_fase`) REFERENCES `fases_obra` (`id_fase`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `auditoria_comandos_voz` (
    `id_comando`            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `id_transaccion`        INT UNSIGNED NULL,
    `fecha_hora_comando`    DATETIME NOT NULL,
    `canal`                 VARCHAR(30) NOT NULL DEFAULT 'VOZ_TOTEM'
        CHECK (`canal` IN ('VOZ_TOTEM', 'MANUAL_PANOLERO')),
    `transcripcion_bruta_texto` TEXT NOT NULL,
    `json_interpretado`     TEXT NOT NULL,
    `confianza_asr_pct`     DECIMAL(5,2) NOT NULL,
    `duracion_audio_segundos` DECIMAL(4,2) NOT NULL,
    `decibeles_rms`         DECIMAL(5,2) NOT NULL,
    `estado_procesamiento`   VARCHAR(30) NOT NULL DEFAULT 'EXITOSO'
        CHECK (`estado_procesamiento` IN ('EXITOSO', 'AMBIGUO_REINTENTAR', 'RECHAZADO_SEGURIDAD')),
    CONSTRAINT `fk_aud_transaccion` FOREIGN KEY (`id_transaccion`) REFERENCES `transacciones_movimientos` (`id_transaccion`) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- MÓDULO 5: TALLER, SERVICE Y REPORTES DE FALLA
-- ----------------------------------------------------------------------------
CREATE TABLE `reportes_falla` (
    `id_reporte`            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `id_herramienta`        INT UNSIGNED NOT NULL,
    `id_transaccion`        INT UNSIGNED NULL,
    `id_empleado_informante` INT UNSIGNED NOT NULL,
    `fecha_hora_reporte`    DATETIME NOT NULL,
    `tipo_falla`            VARCHAR(50) NOT NULL,
    `severidad`             VARCHAR(20) NOT NULL DEFAULT 'MODERADA'
        CHECK (`severidad` IN ('NINGUNA', 'LEVE', 'MODERADA', 'GRAVE', 'CRITICA')),
    `descripcion_falla`     TEXT NOT NULL,
    CONSTRAINT `fk_rep_herramienta` FOREIGN KEY (`id_herramienta`) REFERENCES `inventario_herramientas` (`id_herramienta`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_rep_transaccion` FOREIGN KEY (`id_transaccion`) REFERENCES `transacciones_movimientos` (`id_transaccion`) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT `fk_rep_empleado` FOREIGN KEY (`id_empleado_informante`) REFERENCES `empleados` (`id_empleado`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `ordenes_taller` (
    `id_orden_taller`       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    `id_herramienta`        INT UNSIGNED NOT NULL,
    `id_reporte`            INT UNSIGNED NULL,
    `fecha_ingreso_taller`   DATETIME NOT NULL,
    `fecha_egreso_taller`    DATETIME NULL,
    `tipo_orden`            VARCHAR(30) NOT NULL DEFAULT 'CORRECTIVO_AVERIA'
        CHECK (`tipo_orden` IN ('CORRECTIVO_AVERIA', 'PREVENTIVO_HOROMETRO')),
    `mecanico_responsable`   VARCHAR(80) NOT NULL,
    `costo_repuestos_ars`   DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    `costo_mano_obra_ars`   DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    `costo_total_reparacion_ars` DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    `diagnostico_tecnico`    TEXT NOT NULL,
    `estado_orden`           VARCHAR(30) NOT NULL DEFAULT 'EN_REPARACION'
        CHECK (`estado_orden` IN ('EN_DIAGNOSTICO', 'EN_REPARACION', 'ESPERANDO_REPUESTOS', 'FINALIZADA_ALTA', 'BAJA_IRREPARABLE')),
    CONSTRAINT `fk_tal_herramienta` FOREIGN KEY (`id_herramienta`) REFERENCES `inventario_herramientas` (`id_herramienta`) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT `fk_tal_reporte` FOREIGN KEY (`id_reporte`) REFERENCES `reportes_falla` (`id_reporte`) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- ÍNDICES ESTRATÉGICOS DE CONSULTA RÁPIDA (OPTIMIZACIÓN OLTP)
-- ============================================================================
CREATE INDEX `idx_inv_estado` ON `inventario_herramientas` (`estado_actual`, `id_sector_actual`);
CREATE INDEX `idx_inv_horometro` ON `inventario_herramientas` (`horometro_acumulado_horas`);
CREATE INDEX `idx_tra_movim_estado` ON `transacciones_movimientos` (`estado_movimiento`, `fecha_hora_salida`);
CREATE INDEX `idx_tra_herramienta_fecha` ON `transacciones_movimientos` (`id_herramienta`, `fecha_hora_salida`);
CREATE INDEX `idx_aud_canal_fecha` ON `auditoria_comandos_voz` (`canal`, `fecha_hora_comando`);
CREATE INDEX `idx_rep_severidad` ON `reportes_falla` (`severidad`, `fecha_hora_reporte`);
CREATE INDEX `idx_tal_estado` ON `ordenes_taller` (`estado_orden`);

-- ============================================================================
-- 2. DML: SEEDING SINTÉTICO REALISTA CON ANOMALÍAS INYECTADAS
-- ============================================================================

-- Obras Civiles
INSERT INTO `obras` (`codigo_obra`, `nombre`, `direccion`, `localidad`, `superficie_m2`, `estado`) VALUES
('OBRA-TIGRE', 'Torre Residencial Los Ceibos', 'Av. Cazón 1420', 'Tigre', 14500.00, 'En Ejecución'),
('OBRA-ZARATE', 'Centro Logístico Ruta 9', 'Ruta Panamericana Km 84', 'Zárate', 28750.00, 'En Ejecución');

-- Fases de Obra
INSERT INTO `fases_obra` (`codigo_fase`, `nombre_fase`, `orden_secuencia`, `descripcion`) VALUES
('FAS-01', 'Movimiento de Suelo y Nivelación', 1, 'Excavación y retiro de tierra'),
('FAS-02', 'Cimientos y Submuración', 2, 'Pilotes, cabezales y zapatas'),
('FAS-03', 'Estructura Resistente H°A°', 3, 'Columnas, vigas y losas de hormigón'),
('FAS-04', 'Mampostería y Cerramientos', 4, 'Muros de ladrillo y tabiques'),
('FAS-05', 'Cubiertas y Techos', 5, 'Estructura metálica y chapas'),
('FAS-06', 'Instalaciones y Terminaciones', 6, 'Sanitaria, eléctrica, yesería y pintura');

-- Sectores de Obra
INSERT INTO `sectores_obra` (`codigo_sector`, `nombre_sector`, `id_obra`, `nivel_piso`, `nivel_riesgo`) VALUES
('PANOL_CENTRAL', 'Pañol Central y Obrador', 1, 'Planta Baja', 'Bajo'),
('FUNDACIONES', 'Frente Fundaciones y Pilotes', 1, 'Subsuelo -2', 'Alto'),
('SUBSUELO', 'Subsuelo Estacionamiento', 1, 'Subsuelo -1', 'Medio'),
('LOSA_P2', 'Losa y Encofrado Piso 2', 1, 'Piso 2', 'Alto'),
('TORRE_A', 'Torre Principal y Fachada', 1, 'Piso 4', 'Medio'),
('SOLDADURA_TALLER', 'Taller Central de Mantenimiento', 1, 'Planta Baja', 'Alto'),
('ZARATE_GALPON', 'Nave Logística Zárate', 2, 'Planta Baja', 'Medio');

-- Cuadrillas
INSERT INTO `cuadrillas` (`codigo_cuadrilla`, `nombre_cuadrilla`, `especialidad`, `turno`) VALUES
('CUA-01', 'Dirección Técnica e Inspección', 'Supervisión y Seguridad', 'Diurno Completo'),
('CUA-02', 'Cuadrilla Alfa', 'Hormigón Armado y Estructura', 'Diurno Completo'),
('CUA-03', 'Cuadrilla Beta', 'Mampostería y Tabiquería', 'Diurno Completo'),
('CUA-04', 'Cuadrilla Gamma', 'Cubiertas y Estructuras Metálicas', 'Diurno Completo'),
('CUA-05', 'Cuadrilla Delta', 'Instalaciones Sanitarias y Gas', 'Diurno Completo'),
('CUA-06', 'Cuadrilla Épsilon', 'Terminaciones, Yeso y Pintura', 'Diurno Completo');

-- Empleados (20 Trabajadores con legajos reales)
INSERT INTO `empleados` (`legajo`, `dni`, `cuil`, `nombre`, `apellido`, `rol_puesto`, `id_cuadrilla`, `telefono`, `fecha_ingreso`, `estado_laboral`) VALUES
(1001, '28456112', '20-28456112-9', 'Roberto', 'Méndez', 'Jefe Técnico / Ingeniero', 1, '11-4589-2210', '2022-03-01', 'Activo'),
(1002, '31895441', '20-31895441-4', 'Horacio', 'Gutiérrez', 'Capataz General', 1, '11-5412-8874', '2022-04-15', 'Activo'),
(1011, '33214556', '20-33214556-3', 'Juan Manuel', 'Pérez', 'Oficial Especializado Hormigón', 2, '11-6325-1144', '2023-01-10', 'Activo'),
(1012, '35489712', '20-35489712-7', 'Martín', 'Benítez', 'Ayudante', 2, '11-7895-3321', '2023-02-01', 'Activo'),
(1015, '36112448', '20-36112448-1', 'Raúl', 'Benítez', 'Ayudante Hormigonero', 2, '11-2244-6688', '2024-01-15', 'Suspendido'),
(1021, '29874551', '20-29874551-5', 'Ramón', 'Valenzuela', 'Capataz de Mampostería', 3, '11-4455-7788', '2022-06-10', 'Activo'),
(1022, '34561228', '20-34561228-6', 'Lucas', 'Ferreyra', 'Oficial Albañil', 3, '11-9988-1122', '2023-03-12', 'Activo'),
(1023, '37895442', '20-37895442-9', 'Jorge Daniel', 'Ramos', 'Oficial Albañil', 3, '11-6655-4433', '2023-05-18', 'Activo'),
(1031, '30124558', '20-30124558-8', 'Héctor Darío', 'Sosa', 'Capataz de Cubiertas', 4, '11-7788-9900', '2022-08-01', 'Activo'),
(1032, '35789441', '20-35789441-2', 'Matías Ezequiel', 'Ruiz', 'Oficial Montador', 4, '11-3322-1144', '2023-04-20', 'Activo'),
(1041, '32456998', '20-32456998-3', 'Néstor Fabián', 'Gómez', 'Capataz de Instalaciones', 5, '11-5566-7788', '2022-09-15', 'Activo'),
(1042, '33987445', '20-33987445-6', 'Carlos Alberto', 'Gómez', 'Oficial Soldador Calificado', 5, '11-8899-0011', '2023-02-10', 'Activo'),
(1051, '31458992', '20-31458992-0', 'Oscar Eduardo', 'Maidana', 'Capataz de Terminaciones', 6, '11-4433-2211', '2022-10-01', 'Activo'),
(1052, '36458991', '20-36458991-8', 'Diego Hernán', 'Romero', 'Oficial Yesero', 6, '11-1122-3344', '2023-06-05', 'Activo'),
(1053, '38459114', '20-38459114-5', 'Gustavo Adolfo', 'Díaz', 'Oficial Pintor', 6, '11-9900-1122', '2023-07-01', 'Activo'),
(1060, '27895114', '20-27895114-3', 'Esteban', 'Quispe', 'Mecánico Jefe de Taller', 1, '11-3344-5566', '2021-11-15', 'Activo');

-- Habilitaciones ART (Con el caso de estrés AN-02: Legajo 1015 Suspendido por ART)
INSERT INTO `habilitaciones_art` (`id_empleado`, `estado_art`, `aseguradora`, `fecha_vencimiento_poliza`, `fecha_ultimo_examen`, `observaciones`) VALUES
(1, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-04-10', 'Apto Médico Clase A sin restricciones'),
(2, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-04-10', 'Apto Médico Clase A sin restricciones'),
(3, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-05-15', 'Apto Médico con uso obligatorio de faja lumbar'),
(4, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-05-15', 'Apto Médico'),
(5, 'SUSPENDIDO_MEDICO', 'Prevención ART', '2027-04-30', '2026-08-20', 'SUSPENSIÓN PREVENTIVA: Luxación de hombro en reposo médico'),
(6, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-06-01', 'Apto Médico'),
(7, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-06-01', 'Apto Médico'),
(8, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-06-01', 'Apto Médico'),
(9, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-07-10', 'Apto Trabajo en Altura'),
(10, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-07-10', 'Apto Trabajo en Altura'),
(11, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-08-01', 'Apto Instalaciones Gas y Electricidad'),
(12, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-08-01', 'Apto Soldador de Alta Tensión'),
(13, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-09-01', 'Apto Médico'),
(14, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-09-01', 'Apto Médico'),
(15, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-09-01', 'Apto Médico Pintura con protección respiratoria'),
(16, 'HABILITADO', 'Prevención ART', '2027-04-30', '2026-03-01', 'Apto Taller Mecánico');

-- Rubros de Maquinaria
INSERT INTO `rubros_maquinaria` (`codigo_rubro`, `nombre_rubro`, `descripcion`) VALUES
('DEM', 'Demolición y Perforación', 'Rotomartillos pesados y martillos demoledores'),
('COR', 'Corte y Amolado', 'Amoladoras angulares, sierras sensitivas y circulares'),
('HOR', 'Hormigón y Albañilería', 'Hormigoneras de volteo (trompitos) y vibradores de inmersión'),
('MED', 'Medición y Nivelación', 'Niveles láser rotativos, ópticos y distanciómetros'),
('GEN', 'Generación Eléctrica e Iluminación', 'Grupos electrógenos nafteros y torres de luz'),
('SOL', 'Soldadura y Metales', 'Inverter para electrodo y soldadoras MIG/MAG');

-- Modelos Comerciales de Primeras Marcas
INSERT INTO `modelos_maquinaria` (`id_rubro`, `marca`, `modelo_comercial`, `potencia`, `tipo_alimentacion`, `vida_util_horas`, `costo_reposicion_ars`, `intervalo_service_horas`) VALUES
(1, 'Bosch', 'GBH 2-28 D Professional', '850 W', '220V Monofásico', 1500, 485000.00, 100),
(1, 'DeWalt', 'D25901K Demoledor 10kg', '1500 W', '220V Monofásico', 2000, 1350000.00, 80),
(2, 'DeWalt', 'DWE4212 Amoladora 4.5"', '1200 W', '220V Monofásico', 1200, 185000.00, 100),
(2, 'Bosch', 'GWS 22-230 Amoladora 9"', '2200 W', '220V Monofásico', 1500, 365000.00, 100),
(2, 'Makita', 'LW1401 Cortadora Sensitiva 14"', '2200 W', '220V Monofásico', 2000, 620000.00, 120),
(3, 'Menegotti', 'Hormigonera Trompito 130L', '0.75 HP', '220V Monofásico', 2500, 420000.00, 100),
(3, 'Honda / Niwa', 'Vibrador de Inmersión 45mm', '5.5 HP', 'Nafta 4T', 1800, 590000.00, 100),
(4, 'Bosch', 'GLL 3-80 Nivel Láser 360°', 'Batería 12V', 'Batería Li-Ion', 3000, 780000.00, 200),
(4, 'DeWalt', 'DW088K Nivel Láser Autonivelante', 'Batería AA', 'Batería AA', 3000, 310000.00, 200),
(5, 'Honda', 'EG6500 Grupo Electrógeno 6.5kVA', '13 HP', 'Nafta 4T', 3500, 2450000.00, 100),
(6, 'Esab', 'LHN 242i Plus Inverter', '200 A', '220V Monofásico', 2500, 580000.00, 150);

-- Inventario de Herramientas Físicas (30 Activos Reales)
-- Inyección de AN-04: HOR-01 supera las 100 hs (112.50 hs) -> Alerta preventiva de service
-- Inyección de AN-01: ROT-02 está EN_USO por operario 3 en SUBSUELO
-- Inyección de AN-05: NIV-01 está EN_USO con más de 72 hs sin devolución
INSERT INTO `inventario_herramientas` (`codigo_visual`, `numero_serie`, `id_modelo`, `estado_actual`, `ubicacion_estante`, `id_sector_actual`, `id_empleado_poseedor`, `horometro_acumulado_horas`, `fecha_adquisicion`, `fecha_ultimo_service`) VALUES
('ROT-01', 'SN-BOSCH-88410', 1, 'DISPONIBLE', 'ESTANTE-A1', 1, NULL, 48.50, '2025-01-10', '2026-02-15'),
('ROT-02', 'SN-BOSCH-88411', 1, 'EN_USO', 'EN FRENTE DE OBRA', 3, 3, 76.00, '2025-01-10', '2026-03-01'),
('ROT-03', 'SN-BOSCH-88412', 1, 'DISPONIBLE', 'ESTANTE-A1', 1, NULL, 12.00, '2025-06-20', '2026-01-10'),
('DEM-01', 'SN-DEWALT-77140', 2, 'DISPONIBLE', 'ESTANTE-A2', 1, NULL, 64.00, '2024-11-15', '2026-04-12'),
('DEM-02', 'SN-DEWALT-77141', 2, 'EN_USO', 'EN FRENTE DE OBRA', 2, 4, 35.50, '2024-11-15', '2026-05-10'),
('AMO-01', 'SN-DEWALT-55201', 3, 'DISPONIBLE', 'ESTANTE-B1', 1, NULL, 28.00, '2025-03-01', '2026-06-01'),
('AMO-02', 'SN-DEWALT-55202', 3, 'DISPONIBLE', 'ESTANTE-B1', 1, NULL, 88.00, '2025-03-01', '2026-06-01'),
('AMO-03', 'SN-BOSCH-99301', 4, 'DISPONIBLE', 'ESTANTE-B2', 1, NULL, 42.00, '2025-02-15', '2026-05-20'),
('AMO-04', 'SN-BOSCH-99302', 4, 'EN_USO', 'EN FRENTE DE OBRA', 4, 7, 54.00, '2025-02-15', '2026-05-20'),
('SEN-01', 'SN-MAKITA-11401', 5, 'EN_MANTENIMIENTO', 'TALLER MECÁNICO', 6, NULL, 95.00, '2024-09-10', '2026-01-15'),
('SEN-02', 'SN-MAKITA-11402', 5, 'DISPONIBLE', 'ESTANTE-B3', 1, NULL, 30.00, '2025-05-10', '2026-04-01'),
('HOR-01', 'SN-MENE-2201', 6, 'EN_USO', 'EN FRENTE DE OBRA', 2, 3, 112.50, '2024-08-01', '2026-02-10'),
('HOR-02', 'SN-MENE-2202', 6, 'DISPONIBLE', 'PATIO EXTERIOR', 1, NULL, 45.00, '2025-04-01', '2026-05-15'),
('VIB-01', 'SN-NIWA-6631', 7, 'DISPONIBLE', 'ESTANTE-C1', 1, NULL, 22.00, '2025-03-15', '2026-06-10'),
('VIB-02', 'SN-NIWA-6632', 7, 'EN_USO', 'EN FRENTE DE OBRA', 2, 4, 82.00, '2025-03-15', '2026-06-10'),
('NIV-01', 'SN-BOSCH-33801', 8, 'EN_USO', 'EN FRENTE DE OBRA', 5, 8, 14.00, '2025-07-01', '2026-07-01'),
('NIV-02', 'SN-DEWALT-0881', 9, 'DISPONIBLE', 'ESTANTE-D1', 1, NULL, 6.00, '2025-08-10', '2026-08-10'),
('GEN-01', 'SN-HONDA-9911', 10, 'DISPONIBLE', 'PATIO EXTERIOR', 1, NULL, 78.00, '2024-10-01', '2026-03-20'),
('SOL-01', 'SN-ESAB-4411', 11, 'EN_USO', 'EN FRENTE DE OBRA', 6, 12, 60.00, '2025-01-20', '2026-04-18'),
('SOL-02', 'SN-ESAB-4412', 11, 'DISPONIBLE', 'ESTANTE-D2', 1, NULL, 15.00, '2025-05-12', '2026-05-12');

-- Transacciones Históricas (Préstamos y Devoluciones con marcas de tiempo precisas)
-- Muestra el pico de mostrador matutino (07:30 a 08:30) y devoluciones vespertinas
INSERT INTO `transacciones_movimientos` (`id_herramienta`, `id_empleado`, `id_sector_destino`, `id_fase`, `tipo_movimiento`, `fecha_hora_salida`, `fecha_hora_devolucion_esperada`, `fecha_hora_devolucion_real`, `duracion_horas`, `estado_movimiento`) VALUES
(1, 3, 2, 2, 'PRESTAMO', '2026-10-20 07:45:00', '2026-10-20 17:00:00', '2026-10-20 16:50:00', 9.08, 'CERRADO'),
(3, 7, 4, 4, 'PRESTAMO', '2026-10-20 08:10:00', '2026-10-20 17:00:00', '2026-10-20 17:05:00', 8.92, 'CERRADO'),
(6, 6, 4, 4, 'PRESTAMO', '2026-10-21 07:35:00', '2026-10-21 16:30:00', '2026-10-21 16:25:00', 8.83, 'CERRADO'),
(10, 10, 6, 5, 'PRESTAMO', '2026-10-21 08:00:00', '2026-10-21 17:00:00', '2026-10-21 15:30:00', 7.50, 'CERRADO'),
(2, 3, 3, 2, 'PRESTAMO', '2026-10-25 07:40:00', '2026-10-25 17:00:00', NULL, NULL, 'ABIERTO'),
(5, 4, 2, 2, 'PRESTAMO', '2026-10-25 08:05:00', '2026-10-25 17:00:00', NULL, NULL, 'ABIERTO'),
(9, 7, 4, 4, 'PRESTAMO', '2026-10-25 08:15:00', '2026-10-25 17:00:00', NULL, NULL, 'ABIERTO'),
(12, 3, 2, 2, 'PRESTAMO', '2026-10-25 07:50:00', '2026-10-25 17:00:00', NULL, NULL, 'ABIERTO'),
(15, 4, 2, 2, 'PRESTAMO', '2026-10-25 08:20:00', '2026-10-25 17:00:00', NULL, NULL, 'ABIERTO'),
(16, 8, 5, 4, 'PRESTAMO', '2026-10-22 08:00:00', '2026-10-22 17:00:00', NULL, NULL, 'VENCIDO'),
(19, 12, 6, 6, 'PRESTAMO', '2026-10-25 08:30:00', '2026-10-25 17:00:00', NULL, NULL, 'ABIERTO');

-- Auditoría de Comandos de Voz (Integración Roles A y C: Whisper + LLM + Métricas Audio)
INSERT INTO `auditoria_comandos_voz` (`id_transaccion`, `fecha_hora_comando`, `canal`, `transcripcion_bruta_texto`, `json_interpretado`, `confianza_asr_pct`, `duracion_audio_segundos`, `decibeles_rms`, `estado_procesamiento`) VALUES
(1, '2026-10-20 07:44:50', 'VOZ_TOTEM', 'che me llevo el rotomartillo bosch a fundaciones', '{"accion": "PRESTAMO", "codigo": "ROT-01", "sector": "FUNDACIONES", "legajo": 1011}', 98.40, 2.85, -13.50, 'EXITOSO'),
(2, '2026-10-20 08:09:45', 'VOZ_TOTEM', 'dame la amoladora grande para losa piso dos', '{"accion": "PRESTAMO", "codigo": "AMO-03", "sector": "LOSA_P2", "legajo": 1022}', 96.80, 2.40, -15.10, 'EXITOSO'),
(4, '2026-10-21 15:29:40', 'VOZ_TOTEM', 'te devuelvo la sensitiva makita que tira chispas y hace un ruido feo', '{"accion": "DEVOLUCION", "codigo": "SEN-01", "reporte_falla": true, "severidad": "CRITICA", "legajo": 1032}', 99.10, 3.60, -12.20, 'EXITOSO'),
(5, '2026-10-25 07:39:50', 'VOZ_TOTEM', 'me llevo el rotomartillo dos a subsuelo', '{"accion": "PRESTAMO", "codigo": "ROT-02", "sector": "SUBSUELO", "legajo": 1011}', 97.90, 2.10, -14.80, 'EXITOSO'),
(8, '2026-10-25 07:49:30', 'VOZ_TOTEM', 'sacame el trompito para hormigonar en fundaciones', '{"accion": "PRESTAMO", "codigo": "HOR-01", "sector": "FUNDACIONES", "legajo": 1011}', 98.20, 2.65, -13.90, 'EXITOSO'),
(NULL, '2026-10-25 08:02:10', 'VOZ_TOTEM', 'dame la amoladora cuatro coma cinco', '{"accion": "PRESTAMO", "codigo": "AMO-01", "legajo": 1015}', 95.50, 2.20, -16.00, 'RECHAZADO_SEGURIDAD');

-- Reportes de Falla (Anomalía AN-03: Avería crítica en la sensitiva)
INSERT INTO `reportes_falla` (`id_herramienta`, `id_transaccion`, `id_empleado_informante`, `fecha_hora_reporte`, `tipo_falla`, `severidad`, `descripcion_falla`) VALUES
(10, 4, 10, '2026-10-21 15:30:10', 'Eléctrica / Motor', 'CRITICA', 'Tira chispas azules por el colector, sale humo blanco y el motor zumba sin tomar revoluciones.');

-- Órdenes de Taller Mecánico (Control de Reparación, Repuestos y Mano de Obra)
INSERT INTO `ordenes_taller` (`id_herramienta`, `id_reporte`, `fecha_ingreso_taller`, `fecha_egreso_taller`, `tipo_orden`, `mecanico_responsable`, `costo_repuestos_ars`, `costo_mano_obra_ars`, `costo_total_reparacion_ars`, `diagnostico_tecnico`, `estado_orden`) VALUES
(10, 1, '2026-10-21 16:00:00', NULL, 'CORRECTIVO_AVERIA', 'Esteban Quispe (Mecánico)', 68500.00, 25000.00, 93500.00, 'Inducido en cortocircuito y carbones destruidos. Se solicitó repuesto original a Makita Argentina.', 'ESPERANDO_REPUESTOS');

SET FOREIGN_KEY_CHECKS = 1;
