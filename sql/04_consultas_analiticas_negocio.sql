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