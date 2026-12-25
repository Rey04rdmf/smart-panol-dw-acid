-- =====================================================================
-- ESQUEMA DDL: BASE DE DATOS TRANSACCIONAL Y ANALÍTICA (SQLite 3)
-- PROYECTO: Asistente de Gestión de Maquinaria y Pañol por Voz con LLMs
-- ROL: Rol 1 - Data Engineer & DBA (Reinaldo)
-- DOCUMENTO REF: especificacion_maestra_db_reinaldo.md (PROY-PANOL-VOZ-DB-001)
-- =====================================================================

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

-- ---------------------------------------------------------------------
-- 1. TABLA: categorias_maquinaria (Clasificación funcional de herramientas)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS categorias_maquinaria (
    id_categoria INTEGER PRIMARY KEY,
    nombre_categoria VARCHAR(50) NOT NULL UNIQUE,
    descripcion TEXT
);

-- ---------------------------------------------------------------------
-- 2. TABLA: sectores_obra (Frentes físicos de trabajo en la obra civil)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sectores_obra (
    id_sector VARCHAR(30) PRIMARY KEY,
    nombre_sector VARCHAR(50) NOT NULL,
    nivel_piso VARCHAR(30)
);

-- ---------------------------------------------------------------------
-- 3. TABLA: operarios (Trabajadores de la obra autorizados)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS operarios (
    id_legajo INTEGER PRIMARY KEY,
    nombre VARCHAR(50) NOT NULL,
    apellido VARCHAR(50) NOT NULL,
    rol_puesto VARCHAR(30) NOT NULL,
    cuadrilla VARCHAR(30) NOT NULL,
    habilitado BOOLEAN NOT NULL DEFAULT 1 CHECK(habilitado IN (0, 1))
);

-- ---------------------------------------------------------------------
-- 4. TABLA: maquinaria (Inventario físico de herramientas y máquinas)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS maquinaria (
    id_codigo VARCHAR(15) PRIMARY KEY,
    nombre VARCHAR(80) NOT NULL,
    id_categoria INTEGER NOT NULL REFERENCES categorias_maquinaria(id_categoria),
    marca VARCHAR(30) NOT NULL,
    modelo VARCHAR(40),
    estado VARCHAR(20) NOT NULL DEFAULT 'DISPONIBLE' 
        CHECK(estado IN ('DISPONIBLE', 'EN_USO', 'EN_MANTENIMIENTO', 'BAJA')),
    ubicacion_actual VARCHAR(50) NOT NULL DEFAULT 'PAÑOL CENTRAL',
    legajo_poseedor_actual INTEGER NULL REFERENCES operarios(id_legajo)
);

-- ---------------------------------------------------------------------
-- 5. TABLA: transacciones (Libro diario inmutable de retiros y devoluciones)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS transacciones (
    id_transaccion INTEGER PRIMARY KEY AUTOINCREMENT,
    legajo_operario INTEGER NOT NULL REFERENCES operarios(id_legajo),
    id_maquinaria VARCHAR(15) NOT NULL REFERENCES maquinaria(id_codigo),
    tipo_accion VARCHAR(15) NOT NULL CHECK(tipo_accion IN ('RETIRO', 'DEVOLUCION', 'TRANSFERENCIA')),
    id_sector VARCHAR(30) REFERENCES sectores_obra(id_sector),
    fecha_hora DATETIME DEFAULT (datetime('now', 'localtime')),
    canal_origen VARCHAR(20) DEFAULT 'VOZ_TOTEM'
);

-- ---------------------------------------------------------------------
-- 6. TABLA: reportes_falla (Registro de averías físicas/eléctricas)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reportes_falla (
    id_reporte INTEGER PRIMARY KEY AUTOINCREMENT,
    id_maquinaria VARCHAR(15) NOT NULL REFERENCES maquinaria(id_codigo),
    legajo_reporta INTEGER NOT NULL REFERENCES operarios(id_legajo),
    descripcion_averia TEXT NOT NULL,
    severidad VARCHAR(15) NOT NULL CHECK(severidad IN ('NINGUNA', 'LEVE', 'MODERADA', 'GRAVE', 'CRITICA')),
    fecha_hora DATETIME DEFAULT (datetime('now', 'localtime')),
    estado_reparacion VARCHAR(20) DEFAULT 'PENDIENTE' 
        CHECK(estado_reparacion IN ('PENDIENTE', 'EN_REPARACION', 'REPARADO'))
);

-- ---------------------------------------------------------------------
-- ÍNDICES DE RENDIMIENTO (Optimización de consultas concurrentes y JOINs)
-- ---------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_maquinaria_estado ON maquinaria(estado);
CREATE INDEX IF NOT EXISTS idx_maquinaria_categoria ON maquinaria(id_categoria);
CREATE INDEX IF NOT EXISTS idx_transacciones_maquina ON transacciones(id_maquinaria);
CREATE INDEX IF NOT EXISTS idx_transacciones_operario ON transacciones(legajo_operario);
CREATE INDEX IF NOT EXISTS idx_reportes_maquina ON reportes_falla(id_maquinaria);

-- =====================================================================
-- VISTAS ANALÍTICAS (Consumidas por Dashboard Frontend y BI)
-- =====================================================================

-- Vista 1: Herramientas disponibles en Pañol Central
CREATE VIEW IF NOT EXISTS vista_stock_disponible AS
SELECT 
    m.id_codigo,
    m.nombre,
    c.nombre_categoria AS categoria,
    m.marca,
    m.modelo,
    m.ubicacion_actual
FROM maquinaria m
JOIN categorias_maquinaria c ON m.id_categoria = c.id_categoria
WHERE m.estado = 'DISPONIBLE'
ORDER BY m.id_codigo ASC;

-- Vista 2: Panel de custodia activa (quién tiene qué máquina y en qué sector)
CREATE VIEW IF NOT EXISTS vista_custodia_activa AS
SELECT 
    m.id_codigo,
    m.nombre AS maquina,
    m.marca,
    o.id_legajo AS legajo,
    o.nombre || ' ' || o.apellido AS operario,
    o.cuadrilla,
    m.ubicacion_actual AS sector_asignado
FROM maquinaria m
JOIN operarios o ON m.legajo_poseedor_actual = o.id_legajo
WHERE m.estado = 'EN_USO'
ORDER BY m.ubicacion_actual ASC;

-- Vista 3: Herramientas averiadas en Taller de Mantenimiento
CREATE VIEW IF NOT EXISTS vista_alertas_mantenimiento AS
SELECT 
    r.id_reporte,
    m.id_codigo,
    m.nombre AS maquina,
    m.marca,
    r.severidad,
    r.descripcion_averia,
    r.fecha_hora AS fecha_reporte,
    o.nombre || ' ' || o.apellido AS reportado_por,
    r.estado_reparacion
FROM reportes_falla r
JOIN maquinaria m ON r.id_maquinaria = m.id_codigo
JOIN operarios o ON r.legajo_reporta = o.id_legajo
WHERE r.estado_reparacion IN ('PENDIENTE', 'EN_REPARACION')
ORDER BY 
    CASE r.severidad
        WHEN 'CRITICA' THEN 1
        WHEN 'GRAVE' THEN 2
        WHEN 'MODERADA' THEN 3
        WHEN 'LEVE' THEN 4
        ELSE 5
    END,
    r.fecha_hora DESC;

-- Vista 4: Resumen de KPIs de inventario general
CREATE VIEW IF NOT EXISTS vista_kpis_resumen AS
SELECT 
    COUNT(*) AS total_inventario,
    SUM(CASE WHEN estado = 'DISPONIBLE' THEN 1 ELSE 0 END) AS total_disponibles,
    SUM(CASE WHEN estado = 'EN_USO' THEN 1 ELSE 0 END) AS total_en_uso,
    SUM(CASE WHEN estado = 'EN_MANTENIMIENTO' THEN 1 ELSE 0 END) AS total_en_mantenimiento,
    SUM(CASE WHEN estado = 'BAJA' THEN 1 ELSE 0 END) AS total_de_baja
FROM maquinaria;
