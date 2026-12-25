# MEMORIA DE TRABAJO Y ESPECIFICACIÓN MAESTRA: ROL DATA ENGINEER & DBA
**Proyecto:** "Smart Pañol": Asistente de Pañol con Trazabilidad por Voz e IA  
**Código:** `PROY-PANOL-VOZ-DB-001`  
**Rol:** Rol B — Creador de Base de Datos / Data Engineer & DBA (Reinaldo)  
**Materia:** Procesamiento del Habla & Ciencia de Datos (IFTS 33 - 4to Semestre)  
**Fecha de Consolidación:** Noviembre 2026  
**Entorno de Datos:** MySQL 8.0+ / MariaDB (phpMyAdmin Compatible) & SQLite 3 WAL Mode  

---

## 1. VISIÓN EJECUTIVA Y PROPÓSITO
El módulo de base de datos de Smart Pañol proporciona la columna vertebral transaccional (OLTP) y analítica (OLAP / Data Warehouse) para resolver integralmente la trazabilidad, custodia, desgaste y seguridad del parque de maquinaria en obras de construcción mediante comandos de voz en lenguaje natural.

---

## 2. ARQUITECTURA DE LOS 3 EJES DE CONTROL

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                        ARQUITECTURA DE LOS 3 EJES DEL SMART PAÑOL                      │
├──────────────────────────┬─────────────────────────────┬───────────────────────────────┤
│   EJE 1: CUSTODIA Y      │   EJE 2: PARQUE DE MÁQUINAS │   EJE 3: OPERACIÓN TÓTEM      │
│   CUADRILLAS             │   Y MANTENIMIENTO           │   Y SEGURIDAD LABORAL         │
│   (El Factor Humano)     │   (El Estado del Activo)    │   (La Eficiencia y la Voz)    │
├──────────────────────────┼─────────────────────────────┼───────────────────────────────┤
│ • ¿Quién tiene qué?      │ • ¿Qué máquinas rotan más?  │ • ¿Picos horarios en pañol?   │
│ • Tiempo de retención    │ • Alerta por horómetro (hs) │ • Bloqueos por ART vencida    │
│ • Herramientas dormidas  │ • Averías y bajas técnicas  │ • Éxito de voz en jerga       │
└──────────────────────────┴─────────────────────────────┴───────────────────────────────┘
```

---

## 3. EL ENTORNO DUAL DEL SMART PAÑOL (ESPACIO DE TRABAJO)

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│               EL ENTORNO DUAL DEL SMART PAÑOL (ESPACIO DE TRABAJO)                     │
├───────────────────────────────────────────┬────────────────────────────────────────────┤
│   1. MODO OPERATIVO (PRESENTE / EN VIVO)  │      2. MODO ANALÍTICO (PASADO / BI)       │
│        "Para el Pañolero y el Tótem"      │        "Para el Jefe de Obra y Gerente"    │
├───────────────────────────────────────────┼────────────────────────────────────────────┤
│ • Escuchar y transcribir la orden de voz  │ • KPIs consolidados de los 3 ejes          │
│ • Préstamos y devoluciones en 5 segundos  │ • Herramientas "dormidas" (> 48-72 hs)     │
│ • Alta de nuevas herramientas y stock     │ • Marcas que más se rompen (costos taller) │
│ • Semáforo en vivo (🟢, 🟡, 🔴, ⚫)       │ • Picos de congestión horaria en mostrador │
│ • Exportar inventario a CSV               │ • Ociosidad de activos por frente de obra  │
│ • Derivar al taller mecánico con 1 clic   │ • Trazabilidad y auditoría forense legal   │
└───────────────────────────────────────────┴────────────────────────────────────────────┘
```

---

## 4. INVENTARIO COMPLETO DE ARCHIVOS ENTREGABLES

| Archivo | Tamaño | Descripción Técnica |
| :--- | :--- | :--- |
| `00_creacion_panol_transaccional.sql` | 29.6 KB | Esquema OLTP normalizado en 3FN con 13 tablas, constraints de integridad física y seeding inicial. |
| `01_creacion_dw_panol.sql` | 13.2 KB | Esquema estrella dimensional puro de Ralph Kimball (2 Hechos + 7 Dimensiones). |
| `02_poblado_dimensiones.sql` | 56.3 KB | Script de carga de dimensiones: Calendario continuo 2026, 24h/5min, herramientas, operarios, sectores, fallas. |
| `03_poblado_hechos.sql` | 8.7 KB | Carga de hechos con cero solapamiento, validación de ART y activación de las 5 anomalías operativas. |
| `04_consultas_analiticas_negocio.sql` | 21.3 KB | **14 Vistas SQL completas**: Entorno Dual, 9 KPIs macro y 9 Gráficos analíticos. |
| `dw_panol_completo_para_phpmyadmin.sql` | 101.4 KB | **Script Maestro "One-Click Deploy"** consolidado para phpMyAdmin o Workbench. |
| `00_sintesis_fuentes/` | 5 Docs | Documentación teórica, flujos de rol, catálogo formal de KPIs, mapeo del dashboard y protocolo de anomalías. |

---

## 5. MATRIZ DE VISTAS ANALÍTICAS Y REPRESENTACIÓN GRÁFICA

| Eje / Ámbito | Vista SQL | Representación Gráfica / Componente UI |
| :--- | :--- | :--- |
| **Dual: Operativo** | `vw_panel_operativo_en_vivo` | Grilla Semafórica en Vivo (🟢 DISPONIBLE, 🟡 EN_USO, 🔴 EN_MANTENIMIENTO, ⚫ BAJA) |
| **Dual: Analítico** | `vw_panel_analitico_cabecera_9kpis` | Cabecera Ejecutiva Consolidada (Los 9 KPIs en una sola vista) |
| **Eje 1: Custodia** | `vw_eje1_kpis_custodia` | 3 Tarjetas de Cabecera Eje 1 (Ocupación %, Tiempo Custodia Hs, Herramientas Dormidas) |
| **Eje 1: Custodia** | `vw_eje1_q1_barras_apiladas_sectores` | **Gráfico de Barras Apiladas por Sector** (Demanda y horas de retención) |
| **Eje 1: Custodia** | `vw_eje1_q2_ranking_operarios_semaforo` | **Ranking Top 10 de Operarios** con semáforo condicional de retención |
| **Eje 1: Custodia** | `vw_eje1_q3_matriz_calor_herramientas_dormidas` | **Matriz de Mapa de Calor** (Sector vs Días sin Movimiento) |
| **Eje 2: Parque** | `vw_eje2_kpis_parque` | 3 Tarjetas de Cabecera Eje 2 (Disponibilidad %, Alerta Horómetro >100h, Tasa Fuera de Servicio) |
| **Eje 2: Parque** | `vw_eje2_q1_top_herramientas_rotacion` | **Gráfico de Barras Horizontales** (Top 5 Herramientas Críticas y Rotación) |
| **Eje 2: Parque** | `vw_eje2_q2_dispersion_fallas_costos` | **Gráfico de Dispersión / Burbujas** (Hs Uso vs Fallas vs Costo en $ ARS) |
| **Eje 2: Parque** | `vw_eje2_q3_zona_roja_horometros` | **Tabla con Barra de Progreso Semafórica** (0-100h Verde, 101-120h Amarillo, >120h Rojo) |
| **Eje 3: Tótem** | `vw_eje3_kpis_totem` | 3 Tarjetas de Cabecera Eje 3 (Total Transacciones, Tiempo Medio Despacho Seg, Bloqueos Preventivos) |
| **Eje 3: Tótem** | `vw_eje3_q1_lineas_picos_horarios` | **Gráfico de Líneas Temporal** (Picos 07:30-08:30 AM vs 16:30-17:30 PM) |
| **Eje 3: Tótem** | `vw_eje3_q2_dona_severidad_averias` | **Gráfico de Dona Semafórico** (Severidad LEVE, MEDIA, ALTA, CRITICA con colores HEX) |
| **Eje 3: Tótem** | `vw_eje3_q3_tarjeta_impacto_merma` | **Tarjeta Comparativa de Merma** (Papel 5% vs Smart Pañol <1% y Ahorro ARS) |

---

## 6. CONTRATO DE INTEGRACIÓN CON LOS DEMÁS ROLES

### 6.1. Hacia Rol A (Backend Developer & APIs - FastAPI)
- **Endpoint:** `GET /api/v1/panel-operativo` $implies$ Consulta `vw_panel_operativo_en_vivo`.
- **Endpoint:** `GET /api/v1/dashboard/cabecera-kpis` $implies$ Consulta `vw_panel_analitico_cabecera_9kpis`.
- **Endpoint:** `GET /api/v1/dashboard/eje1-custodia` $implies$ Vistas de Eje 1 (barras apiladas, ranking y mapa de calor).
- **Endpoint:** `GET /api/v1/dashboard/eje2-parque` $implies$ Vistas de Eje 2 (rotación, dispersión y zona roja horómetros).
- **Endpoint:** `GET /api/v1/dashboard/eje3-totem` $implies$ Vistas de Eje 3 (líneas horarias, dona severidades y tarjeta merma).

### 6.2. Hacia Rol C (ML Engineer - Whisper ASR)
- Ingesta del archivo `vocabulario_herramientas.txt` con los códigos visuales (`ROT-01`, `AMO-02`, `SEN-01`), marcas y jerga de obra.
- Alimentación bidireccional de la tabla `auditoria_comandos_voz` para medir tasa de confianza ASR (`confianza_asr_pct`) y decibeles (`decibeles_rms`).

### 6.3. Hacia Rol D (Frontend Developer - Dashboard UI)
- Consumo directo de los payloads JSON correspondientes a las 14 vistas analíticas.
- Implementación de la visualización Web Audio API en el modal del tótem para mostrar el espectro de audio y decibeles en vivo.
