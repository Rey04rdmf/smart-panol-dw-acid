# INFORME TÉCNICO MAESTRO DE INGENIERÍA DE BASE DE DATOS
## SMART PAÑOL: ASISTENTE DE GESTIÓN DE MAQUINARIA Y PAÑOL POR VOZ CON IA
**Código de Proyecto:** `PROY-PANOL-VOZ-DB-001`  
**Rol B:** Creador de Base de Datos / Data Engineer & DBA (Reinaldo)  
**Institución:** Instituto de Formación Técnica Superior N° 33 (IFTS 33) — 4to Semestre  
**Cátedra:** Procesamiento del Habla & Ciencia de Datos  
**Fecha de Consolidación:** Noviembre 2026  
**Motor Oficial:** MySQL 8.0+ / MariaDB (Compatibilidad total con phpMyAdmin y MySQL Workbench)  
**Modo Local de Respaldo:** SQLite 3 (WAL Mode habilitado)

---

## 1. BASE SEMÁNTICA Y MODELO CONCEPTUAL DEL NEGOCIO

### 1.1. Circuito Cerrado de Custodia vs. Almacén Convencional de Materiales
En la logística tradicional de obra civil (como la gestionada para insumos áridos o acero en el proyecto EOU), el inventario sigue un flujo lineal y consumible: el material entra, se acopia, se despacha y se consume definitivamente en el hormigón o mampostería.

Por el contrario, el **Pañol de Obra** es un **circuito cerrado, finito y bidireccional de custodia temporal**:
1. Las máquinas y herramientas no se consumen: **salen en préstamo y deben retornar físicamente**.
2. La transferencia física implica una **transferencia legal de responsabilidad y custodia** desde el Pañolero hacia el Operario / Capataz de Cuadrilla.
3. El activo experimenta un **desgaste acumulativo continuo** medido a través del horómetro ($hs$), el cual determina el momento exacto en que debe recibir mantenimiento preventivo antes de su destrucción física.

### 1.2. Ciclo de Vida del Activo de Maquinaria
Una herramienta física atraviesa los siguientes estados finitos dentro del sistema:
- `DISPONIBLE`: El equipo se encuentra en su estante físico dentro del pañol, limpio, verificado y listo para entrega inmediata.
- `EN_USO`: El equipo ha sido entregado a un operario debidamente habilitado y se encuentra operando en un frente específico de obra.
- `EN_MANTENIMIENTO`: La herramienta ha reportado una avería o ha alcanzado su umbral de servicio; se encuentra físicamente en el taller mecánico o en bahía de cuarentena técnica.
- `BAJA`: El equipo completó su vida útil (1500 a 3500 hs) o sufrió daño irreparable y fue retirado definitivamente del inventario patrimonial.

### 1.3. Roles y Actores del Ecosistema
- **Pañolero (Operador de Mostrador):** Custodio del pañol físico. Entrega y recibe herramientas, supervisa el semáforo en vivo y atiende el mostrador.
- **Operario / Oficial Especializado:** Usuario que retira maquinaria para ejecutar tareas de obra. Interactúa con el Tótem de Voz mediante su legajo y código de herramienta.
- **Capataz de Cuadrilla:** Responsable del grupo de trabajo. Audita las herramientas en poder de su equipo y responde por demoras o retenciones indebidas.
- **Jefe de Taller Mecánico:** Mecánico matriculado responsable de diagnosticar, presupuestar repuestos, registrar horas de mano de obra y devolver las máquinas a `DISPONIBLE`.
- **Director de Obra / Gerencia General:** Usuario estratégico que toma decisiones a partir del Data Warehouse (Mode Analítico BI), evaluando tasas de ocupación, rotación y costos de taller.

---

## 2. REGLAS DE NEGOCIO INDUSTRIALES (GUARDRAILS OPERATIVOS)

Para garantizar la coherencia absoluta de los datos, el sistema implementa seis reglas industriales inviolables:

- **RN-01: Exclusividad y Cero Solapamiento Temporal de Custodia:**  
  Una herramienta física individual (`id_herramienta`) es una entidad indivisible. Bajo ninguna circunstancia pueden coexistir dos transacciones abiertas sobre la misma máquina en un mismo instante temporal. Para abrir un nuevo préstamo, la herramienta debe figurar en `estado_actual = 'DISPONIBLE'`.
- **RN-02: Habilitación Estricta de Seguridad y ART:**  
  Ningún operario puede retirar maquinaria de alto riesgo si su estado en `habilitaciones_art` es distinto de `HABILITADO` o si su examen médico periódico está vencido. Si el operario figura como `SUSPENDIDO_MEDICO`, el sistema bloquea inmediatamente la transacción y notifica a Seguridad e Higiene.
- **RN-03: Derivación Inmediata y Aislamiento por Avería Crítica:**  
  Si al momento de la devolución el operario o el pañolero informan una falla severa (chispas, humo blanco, recalentamiento o vibración anormal), la máquina cambia atómicamente a `EN_MANTENIMIENTO` y genera de inmediato un `reportes_falla` y una `ordenes_taller`. El equipo queda inhabilitado para despacho.
- **RN-04: Mantenimiento Preventivo Basado en Horómetro (> 100 hs):**  
  Cada hora de trabajo real se suma al `horometro_acumulado_horas`. Al superar el `intervalo_service_horas` (típicamente 100 horas), el sistema dispara una alerta roja que prohíbe reingresar la máquina a estantería regular, forzando su envío a service de engrase y cambio de carbones.
- **RN-05: Auditoría Legal de Audio y Fallback Manual:**  
  Toda interacción procesada por el Tótem de Voz debe registrarse en `auditoria_comandos_voz` con su duración en segundos, decibeles RMS, transcripción textual, JSON interpretado y porcentaje de confianza ASR. En caso de corte eléctrico o falla del tótem, el pañolero puede conmutar al formulario de carga manual respetando las mismas reglas de validación.
- **RN-06: Control de Ociosidad y Alerta de Retención Prolongada (> 48-72 hs):**  
  Las herramientas deben retornar diariamente al pañol al finalizar el turno (17:00 hs). Si una herramienta permanece en obra por más de 48 horas sin renovación, o más de 72 horas en sectores donde la fase ya concluyó, se clasifica como herramienta "dormida" (`VENCIDO`), disparando alertas de auditoría por acaparamiento o riesgo de extravío.

---

## 3. PAIN POINTS DEL NEGOCIO Y OPORTUNIDAD DE MEJORA

| Pain Point Operativo Histórico | Impacto en Obra Tradicional (Papel) | Solución Inteligente con Smart Pañol |
| :--- | :--- | :--- |
| **Congestión en Mostrador (Hora Pico)** | Filas de 30 minutos entre 07:30 y 08:30 AM para anotar números de serie a mano en papel carbónico. | Despacho por comando de voz en **2.65 segundos** (reducción del 98% en tiempo de espera). |
| **Pérdida y Extravío Patrimonial** | Merma histórica del **5.0%** del valor del parque por falta de trazabilidad de custodio. | Trazabilidad biométrica y forense que reduce la pérdida a **< 0.4%**, ahorrando **$ 848.700,00 ARS**. |
| **Quema Imprevista de Motores** | Máquinas trabajando sin service hasta fundir inducidos o engranajes en medio del colado de losas. | Horómetro acumulado automatizado con semáforo de alerta preventiva a las **100 horas**. |
| **Riesgo Legal y Sanciones ART** | Asignación de amoladoras pesadas a obreros con restricciones médicas por falta de validación cruzada. | Bloqueo preventivo en tiempo real al validar el padrón de ART antes de liberar el activo. |
| **Herramientas "Dormidas" en Frentes** | Equipos de alta gama retenidos semanas en subsuelos oscuros u olvidados en andamios. | Mapa de calor cruzando sectores vs. días sin movimiento con alertas automáticas a capataces. |

---

## 4. ANOMALÍAS OPERATIVAS CONTROLADAS INYECTADAS (STRESS TESTING)

Para certificar que el sistema y el tablero de control respondan fielmente a situaciones críticas reales, se diseñaron e inyectaron 5 anomalías sintéticas:

1. **AN-01 (Colisión de Custodia):** Solicitud por voz del rotomartillo `ROT-02` mientras se encuentra en uso por el oficial Pérez en Subsuelo.  
   *Resultado:* Intercepción por regla RN-01. El backend rechaza con HTTP 409 y sugiere el `ROT-01` disponible.
2. **AN-02 (Bloqueo Preventivo ART):** Intento de retiro por el operario Raúl Benítez (Legajo 1015), quien figura con `SUSPENDIDO_MEDICO` por reposo de hombro.  
   *Resultado:* Intercepción por regla RN-02. Bloqueo inmediato con HTTP 403 y registro en auditoría.
3. **AN-03 (Falla Crítica en Devolución):** Retorno de la cortadora sensitiva Makita `SEN-01` informando chisporroteo y humo blanco.  
   *Resultado:* Intercepción por regla RN-03. Bloqueo a `EN_MANTENIMIENTO`, alta automática de orden de taller con presupuesto de $ 93.500,00 ARS.
4. **AN-04 (Horómetro Vencido):** Hormigonera Menegotti `HOR-01` alcanza 112.50 hs acumuladas (límite 100 hs).  
   *Resultado:* Disparo de la tarjeta de alerta roja en el tablero ejecutivo para service de tambor y corona.
5. **AN-05 (Herramienta Dormida / Ociosa):** Nivel láser Bosch `NIV-01` retenido en Torre A por más de 72 horas continuas con estado `VENCIDO`.  
   *Resultado:* Disparo de alerta en el mapa de calor y tarjeta de umbral crítico por acumulación ociosa.

---

## 5. FASES DE EJECUCIÓN PASO A PASO (00 A 04)

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                        SECUENCIA DE EJECUCIÓN METODOLÓGICA                             │
├─────────┬───────────────────────────────────────┬──────────┬───────────────────────────┤
│ PASO    │ SCRIPT SQL GENERADO                   │ TAMAÑO   │ ALCANCE TÉCNICO           │
├─────────┼───────────────────────────────────────┼──────────┼───────────────────────────┤
│ Paso 00 │ 00_creacion_panol_transaccional.sql   │ 29.6 KB  │ OLTP 3FN (13 tablas)      │
│ Paso 01 │ 01_creacion_dw_panol.sql              │ 13.2 KB  │ Estrella (2 Hechos + 7 D) │
│ Paso 02 │ 02_poblado_dimensiones.sql            │ 56.3 KB  │ Carga maestra dimensiones │
│ Paso 03 │ 03_poblado_hechos.sql                 │  8.7 KB  │ Hechos con reglas y stress│
│ Paso 04 │ 04_consultas_analiticas_negocio.sql   │ 21.3 KB  │ 14 Vistas SQL analíticas  │
│ Master  │ dw_panol_completo_para_phpmyadmin.sql │ 101.4 KB │ One-Click Deploy Completo │
└─────────┴───────────────────────────────────────┴──────────┴───────────────────────────┘
```

- **Paso 00 (`00_creacion_panol_transaccional.sql`):** Estructura en Tercera Forma Normal (3FN). Define integridad referencial estricta (`FOREIGN KEY ON DELETE RESTRICT ON UPDATE CASCADE`), checks de rango para decibeles y duraciones, y 30 activos físicos iniciales.
- **Paso 01 (`01_creacion_dw_panol.sql`):** Construcción del Data Warehouse con esquema estrella puro de Ralph Kimball. Minimiza saltos relacionales (1-hop joins) para optimizar el rendimiento de reportería.
- **Paso 02 (`02_poblado_dimensiones.sql`):** Carga determinística de dimensiones conformadas: Calendario continuo 2026 de 365 días, dimensión intradiaria cada 5 minutos con bandera de hora pico, catálogo técnico de maquinaria, empleados con ART, sectores y catálogo de severidades.
- **Paso 03 (`03_poblado_hechos.sql`):** Carga de transacciones históricas y órdenes de mantenimiento. Modela la congestión de mostrador de 07:30 a 08:30 y las devoluciones de 16:30 a 17:30, verificando cero colisión de custodia.
- **Paso 04 (`04_consultas_analiticas_negocio.sql`):** Creación de las 14 vistas SQL que materializan el Entorno Dual y responden a las preguntas de negocio de los 3 ejes.
- **Script Consolidado (`dw_panol_completo_para_phpmyadmin.sql`):** Archivo unificado de 101.4 KB que crea la base `dw_panol_obra` y ejecuta los pasos 01 al 04 en una sola operación.

---

## 6. DICCIONARIO DE DATOS Y MODELADO DIMENSIONAL

### 6.1. Diagrama Entidad-Relación Dimensional (Esquema Estrella)

```mermaid
erDiagram
    fact_prestamos_movimientos }o--|| dim_tiempo : "sk_fecha_salida"
    fact_prestamos_movimientos }o--|| dim_hora : "sk_hora_salida"
    fact_prestamos_movimientos }o--|| dim_maquinaria : "sk_herramienta"
    fact_prestamos_movimientos }o--|| dim_operario : "sk_operario"
    fact_prestamos_movimientos }o--|| dim_sector_obra : "sk_sector"
    fact_prestamos_movimientos }o--|| dim_fase_obra : "sk_fase"

    fact_mantenimiento_taller }o--|| dim_tiempo : "sk_fecha_ingreso"
    fact_mantenimiento_taller }o--|| dim_maquinaria : "sk_herramienta"
    fact_mantenimiento_taller }o--|| dim_operario : "sk_operario_informante"
    fact_mantenimiento_taller }o--|| dim_sector_obra : "sk_sector_incidente"
    fact_mantenimiento_taller }o--|| dim_tipo_falla : "sk_tipo_falla"

    dim_tiempo {
        INT sk_fecha PK
        DATE fecha
        SMALLINT anio
        TINYINT mes
        VARCHAR nombre_mes
        TINYINT dia_de_semana
        BOOLEAN es_fin_de_semana
    }

    dim_hora {
        INT sk_hora PK
        TINYINT hora
        TINYINT minuto
        VARCHAR hora_formateada
        VARCHAR franja_horaria
        BOOLEAN es_hora_pico_despacho
    }

    dim_maquinaria {
        INT sk_herramienta PK
        VARCHAR nk_codigo_visual
        VARCHAR marca
        VARCHAR modelo_comercial
        VARCHAR rubro_funcional
        INT vida_util_horas
        DECIMAL costo_reposicion_ars
        INT intervalo_service_horas
    }

    dim_operario {
        INT sk_operario PK
        INT nk_legajo
        VARCHAR nombre_completo
        VARCHAR rol_puesto
        VARCHAR nombre_cuadrilla
        VARCHAR estado_art
    }

    dim_sector_obra {
        INT sk_sector PK
        VARCHAR nk_codigo_sector
        VARCHAR nombre_sector
        VARCHAR nombre_obra
        VARCHAR nivel_piso
        VARCHAR nivel_riesgo
    }

    dim_fase_obra {
        INT sk_fase PK
        VARCHAR nk_codigo_fase
        VARCHAR nombre_fase
        TINYINT orden_secuencia
    }

    dim_tipo_falla {
        INT sk_tipo_falla PK
        VARCHAR categoria_falla
        VARCHAR severidad
        BOOLEAN requiere_parada_inmediata
    }

    fact_prestamos_movimientos {
        BIGINT sk_movimiento PK
        INT sk_fecha_salida FK
        INT sk_hora_salida FK
        INT sk_herramienta FK
        INT sk_operario FK
        INT sk_sector FK
        INT sk_fase FK
        DECIMAL horas_prestamo_total
        DECIMAL horas_en_uso_estimadas
        DECIMAL horas_ociosas_en_sector
        DECIMAL demora_devolucion_horas
        DECIMAL duracion_audio_segundos
        DECIMAL confianza_asr_pct
        DECIMAL costo_amortizacion_equipo_ars
        VARCHAR estado_movimiento
    }

    fact_mantenimiento_taller {
        BIGINT sk_orden_mantenimiento PK
        INT sk_fecha_ingreso FK
        INT sk_herramienta FK
        INT sk_tipo_falla FK
        DECIMAL horas_acumuladas_al_fallar
        DECIMAL tiempo_inmovilizada_taller_horas
        DECIMAL costo_repuestos_ars
        DECIMAL costo_mano_obra_mecanico_ars
        DECIMAL costo_total_reparacion_ars
        VARCHAR tipo_intervencion
    }
```

---

### 6.2. Granularidad y Especificación de Tablas del Data Warehouse

#### A. Tablas de Hechos (Fact Tables)
1. **`fact_prestamos_movimientos`:**
   - **Granularidad:** 1 registro = 1 transacción atómica de préstamo de una máquina física a un operario.
   - **Clave Primaria (PK):** `sk_movimiento` (BIGINT UNSIGNED AUTO_INCREMENT).
   - **Claves Foráneas (FK):** `sk_fecha_salida`, `sk_hora_salida`, `sk_fecha_devolucion`, `sk_hora_devolucion`, `sk_herramienta`, `sk_operario`, `sk_sector`, `sk_fase`.
   - **Métricas:** `horas_prestamo_total`, `horas_en_uso_estimadas`, `horas_ociosas_en_sector`, `demora_devolucion_horas`, `duracion_audio_segundos`, `confianza_asr_pct`, `costo_amortizacion_equipo_ars`.
2. **`fact_mantenimiento_taller`:**
   - **Granularidad:** 1 registro = 1 orden técnica de mantenimiento correctivo o preventivo sobre una herramienta.
   - **Clave Primaria (PK):** `sk_orden_mantenimiento` (BIGINT UNSIGNED AUTO_INCREMENT).
   - **Claves Foráneas (FK):** `sk_fecha_ingreso`, `sk_fecha_egreso`, `sk_herramienta`, `sk_operario_informante`, `sk_sector_incidente`, `sk_tipo_falla`.
   - **Métricas:** `horas_acumuladas_al_fallar`, `tiempo_inmovilizada_taller_horas`, `costo_repuestos_ars`, `costo_mano_obra_mecanico_ars`, `costo_total_reparacion_ars`.

#### B. Tablas de Dimensiones Conformadas (Dimension Tables)
1. **`dim_tiempo`:**
   - **Granularidad:** 1 fila = 1 día calendario (365 días del año 2026).
   - **PK:** `sk_fecha` (Formato YYYYMMDD, ej: `20261025`).
2. **`dim_hora`:**
   - **Granularidad:** 1 fila = 1 intervalo intradiario de 5 minutos (00:00 a 23:55).
   - **PK:** `sk_hora` (Formato HHMM, ej: `0730`).
   - **Atributos Clave:** `franja_horaria`, `turno`, `es_hora_pico_despacho` (1 para 07:30 - 08:30 AM).
3. **`dim_maquinaria`:**
   - **Granularidad:** 1 fila = 1 activo físico individual con número de serie único.
   - **PK:** `sk_herramienta` (INT UNSIGNED AUTO_INCREMENT).
   - **NK:** `nk_codigo_visual` (`ROT-01`, `AMO-02`, etc.).
4. **`dim_operario`:**
   - **Granularidad:** 1 fila = 1 trabajador con su cuadrilla y estado médico de ART desnormalizado.
   - **PK:** `sk_operario` (INT UNSIGNED AUTO_INCREMENT).
   - **NK:** `nk_legajo` (`1001`, `1011`, `1015`, etc.).
5. **`dim_sector_obra`:**
   - **Granularidad:** 1 fila = 1 frente o sector físico en una obra civil determinada.
   - **PK:** `sk_sector` (INT UNSIGNED AUTO_INCREMENT).
   - **NK:** `nk_codigo_sector` (`FUNDACIONES`, `LOSA_P2`, etc.).
6. **`dim_fase_obra`:**
   - **Granularidad:** 1 fila = 1 fase de la secuencia constructiva del proyecto.
   - **PK:** `sk_fase` (INT UNSIGNED AUTO_INCREMENT).
   - **NK:** `nk_codigo_fase` (`FAS-01` a `FAS-06`).
7. **`dim_tipo_falla`:**
   - **Granularidad:** 1 fila = 1 tipología de avería mecánica o eléctrica estandarizada.
   - **PK:** `sk_tipo_falla` (INT UNSIGNED AUTO_INCREMENT).
   - **Atributos Clave:** `categoria_falla`, `severidad` (`LEVE`, `MEDIA`, `ALTA`, `CRITICA`), `requiere_parada_inmediata`.

---

## 7. PAQUETE DE ENTREGABLES PARA EL EQUIPO MULTI-ROL

| Rol Destinatario | Archivo Entregable en `entregables_roles/` | Contenido Fundamental |
| :--- | :--- | :--- |
| **Rol A (Backend)** | `01_contrato_api_endpoints_rol_a.md` | Contrato OpenAPI/REST con endpoints (`/api/v1/panel-operativo`, `/api/v1/cabecera-kpis`, etc.), validaciones ART/colisión y modelos JSON. |
| **Rol C (Whisper ML)**| `03_vocabulario_y_lexico_acustico_rol_c.md` y `vocabulario_herramientas_completo.txt` | Léxico técnico, jerga argentina, disparadores de intención y esquema JSON de extracción de entidades. |
| **Rol D (Frontend UI)**| `02_guia_integracion_dashboard_rol_d.md` | Guía de mapeo visual de las 14 vistas, colores semafóricos oficiales y código JavaScript Web Audio API para el osciloscopio del tótem. |

---

## 8. CONCLUSIÓN Y ESTADO DEL ROL DATA ENGINEER & DBA
El rol del Creador de Base de Datos (Reinaldo) ha cumplido rigurosamente con la totalidad del ciclo de desarrollo de software y ciencia de datos:
1. Se preservó el modelo semántico del pañol y la trazabilidad de custodia física.
2. Se construyó una base transaccional normalizada (3FN) con constraints e integridad referencial.
3. Se diseñó un Data Warehouse estrella puro de Ralph Kimball optimizado para consultas analíticas.
4. Se generaron datos sintéticos con cero solapamiento y con estrés operativo controlado (las 5 anomalías).
5. Se formularon las 14 vistas analíticas que sustentan el Entorno Dual y responden a las preguntas de negocio.
6. Se documentaron los contratos de datos y endpoints para que los Roles A, C y D comiencen su desarrollo con total autonomía y sin ambigüedades.
