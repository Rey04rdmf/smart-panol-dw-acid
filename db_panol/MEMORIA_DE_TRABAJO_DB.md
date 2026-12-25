# MEMORIA DE TRABAJO: ROL CREADOR DE BASE DE DATOS (DATA ENGINEER & DBA)
**Proyecto:** Asistente de Pañol con Trazabilidad por Voz e Inteligencia Artificial ("Smart Pañol")  
**Área Académica:** IFTS 33 - 4to Semestre • Procesamiento del Habla & Ciencia de Datos  
**Rol del Usuario:** Rol 1 — Creador de Base de Datos / Data Engineer & DBA (Reinaldo)  
**Fecha de Consolidación:** Octubre 2026  
**Identificador Oficial:** `PROY-PANOL-VOZ-DB-001` · `memoria_v2.0_consolidada`  
**Ubicación del Módulo:** `db_panol/`

---

## 1. Visión Ejecutiva y Propósito del Sistema

El proyecto consiste en el desarrollo de un **Tótem Industrial Inteligente ("Smart Pañol")** instalado en el obrador de una obra civil. Permite a los operarios retirar herramientas, devolverlas o reportar anomalías técnicas mediante lenguaje natural hablado en jerga rioplatense (ej. *"me llevo el trompito a fundaciones"*, *"devuelvo la sensitiva que tira chispas"*).

### Problemas Críticos que Resuelve:
1. **Pérdida y merma no registrada (robo hormiga):** Pérdidas de entre el 3% y 7% anual en inventario de herramientas.
2. **Cuellos de botella operativos:** Filas y pérdidas de 15 a 30 minutos al inicio de cada turno por registro manual en planillas de papel.
3. **Seguridad laboral (HyS / ART):** Equipos defectuosos devueltos sin advertencia que son reasignados al día siguiente provocando accidentes graves.
4. **Falta de imputación de costos:** Desconocimiento del desgaste real de maquinarias por frente de obra y ociosidad de activos.

---

## 2. Coordinación Inter-Roles (Análisis Consolidado de la Carpeta `frank/`)

A partir del relevamiento de los acuerdos técnicos entre roles (`consulta_y_respuesta_reinaldo_james.md`, `especificacion_maestra_db_reinaldo.md`, `plan_rol1_data_reinaldo_v2.md` y `sintesis_progreso_rol2_ml_engineer.md`), la interacción de Reinaldo con sus tres compañeros queda blindada de la siguiente forma:

```
                      ┌──────────────────────────────────────────────┐
                      │    James (Rol 4 - Frontend & UX / Tótem)     │
                      │    Web SPA / Tablet / Celular en mostrador   │
                      └──────────────────────┬───────────────────────┘
                                             │ Audio 16kHz
                                             ▼
                      ┌──────────────────────────────────────────────┐
                      │    Ian (Rol 3 - Backend & LLM / FastAPI)     │
                      │    Orquesta API y parsea con Pydantic        │
                      └──────────────┬────────────────┬──────────────┘
                                     │                │
            JSON Canónico            │                │ Audio Bytes
            (ComandoPanol)           │                │
                                     ▼                ▼
   ╔═══════════════════════════════════════╗   ╔═══════════════════════════════════╗
   ║  REINALDO (ROL 1 - DATA & DBA)        ║   ║  ROL 2 (ML ENGINEER - AUDIO/ASR)  ║
   ║  Módulo: db_manager.py (SQLite3 WAL)  ║   ║  Módulo: audio_service.py         ║
   ║  Persistencia ACID, Vistas y Métricas ║   ║  Faster-Whisper base + Edge-TTS   ║
   ╚═══════════════════════════════════════╝   ╚═══════════════════════════════════╝
                      │                                       ▲
                      │                                       │
                      └─────────── vocabulario_herramientas.txt ─┘
                                   (Prompt Injection ASR)
```

### Acuerdos Clave por Rol:
1. **Con Rol 2 (ML Engineer - Audio/ASR):**
   * Reinaldo le entrega `vocabulario_herramientas.txt` (marcas Bosch, DeWalt, Makita, códigos ROT-02, AMO-01, y jerga de obra argentina como *trompito*, *agujereadora*, *chancha*, *tira chispas*).
   * Rol 2 lo inyecta en el `initial_prompt` de Faster-Whisper (modelo `base`), asegurando 0 errores de transcripción en palabras técnicas.
2. **Con Ian (Rol 3 - Backend & LLM):**
   * Ian NO escribe consultas SQL en FastAPI. Solo importa `from db_manager import prestar_maquinaria, devolver_maquinaria, consultar_stock_en_vivo`.
   * Reinaldo le entrega respuestas estructuradas en diccionarios Python listos para serializar a JSON y enviar a la síntesis de voz (TTS).
3. **Con James (Rol 4 - Frontend & UX):**
   * Reinaldo provee las funciones `consultar_stock_en_vivo()` y `obtener_kpis()` que alimentan la tabla interactiva de herramientas con badges de colores (🟢 Verde: DISPONIBLE, 🟡 Amarillo: EN_USO, 🔴 Rojo: EN_MANTENIMIENTO).

---

## 3. Modelo Relacional en 3NF (SQLite 3 WAL Mode)

El esquema implementado en `schema.sql` consta de 6 tablas normalizadas con soporte estricto de integridad referencial:

1. **`categorias_maquinaria`:** (6 rubros: Demolición, Corte, Hormigón, Medición, Generación, Movimiento de suelo).
2. **`sectores_obra`:** (7 frentes: `PANOL_CENTRAL`, `FUNDACIONES`, `SUBSUELO`, `LOSA_P2`, `TORRE_A`, `SOLDADURA`, `INSTALACIONES`).
3. **`operarios`:** 21 trabajadores con legajos argentinos, especialidad, cuadrilla y flag de habilitación ART.
   * Incluye legajo `1042` (Carlos Gómez - Soldador).
   * Incluye legajo `1015` (Raúl Benítez - Suspendido para test de rechazo RN-02).
4. **`maquinaria`:** 35 herramientas reales de primeras marcas con código visual (`ROT-01`, `AMO-01`, `HOR-01`, etc.) y estado restringido por `CHECK (estado IN ('DISPONIBLE', 'EN_USO', 'EN_MANTENIMIENTO', 'BAJA'))`.
5. **`transacciones`:** Libro diario de solo inserción (Append-Only) con 120 eventos históricos registrados para auditoría de movimientos.
6. **`reportes_falla`:** Bitácora técnica de fallas con severidad (`LEVE`, `MODERADA`, `GRAVE`, `CRITICA`) y trazabilidad de operario informante.

### Vistas Analíticas Creadas:
* `vista_stock_disponible`: Filtro de herramientas listas para despacho en pañol.
* `vista_custodia_activa`: Quién tiene qué máquina, en qué sector y de qué cuadrilla es.
* `vista_alertas_mantenimiento`: Tablero de taller con averías ordenadas por criticidad (`CRITICA` primero).
* `vista_kpis_resumen`: Conteo de totales por estado para tarjetas superiores de la UI.

---

## 4. Reglas de Negocio Industriales Verificadas (RN-01 a RN-06)

| Regla | Descripción | Estado de Verificación |
|---|---|---|
| **RN-01: No doble préstamo** | Una máquina solo puede retirarse si su estado actual es `DISPONIBLE`. Si está `EN_USO`, se rechaza informando quién la tiene y en qué sector. | ✅ Verificado en `test_db.py` (Test 3) |
| **RN-02: Operario Habilitado** | Solo pueden retirar operarios con `habilitado == 1`. Si un operario está suspendido por ART/HyS, la transacción se aborta con rollback. | ✅ Verificado en `test_db.py` (Test 4) |
| **RN-03: Derivación a Taller** | Si una devolución reporta falla `MODERADA`, `GRAVE` o `CRITICA`, el estado pasa automáticamente a `EN_MANTENIMIENTO`, la ubicación a `TALLER DE MANTENIMIENTO` y se inserta en `reportes_falla`. | ✅ Verificado en `test_db.py` (Test 5) |
| **RN-04: Liberación de Custodia** | Toda devolución limpia el campo `legajo_poseedor_actual = NULL`, asegurando que el trabajador no quede atado a la máquina. | ✅ Verificado en `test_db.py` (Test 5) |
| **RN-05: Inmutabilidad** | Las transacciones son de solo inserción para garantizar trazabilidad y auditoría forense. | ✅ Verificado en `test_db.py` (Test 2) |
| **RN-06: Resistencia a la jerga** | Admite búsqueda por código exacto (`ROT-02`) o por tipo canónico aproximado (`trompito` ➔ `hormigonera`, `agujereadora` ➔ `taladro`). | ✅ Verificado en `db_manager.py` |

---

## 5. Escenarios Controlados Inyectados para la Demostración

La base contiene 3 estados controlados específicamente preparados para el guion de demostración académica:

1. **Caso 1 (Éxito de Retiro):**  
   * **Entrada:** *"Soy Carlos Gómez legajo 1042 me llevo el rotomartillo a fundaciones."*  
   * **Máquina:** `ROT-02` (Rotomartillo Bosch) está `DISPONIBLE`.  
   * **Resultado:** Estado cambia a `EN_USO`, asignada a Gómez en Fundaciones.
2. **Caso 2 (Alerta de Conflicto):**  
   * **Entrada:** *"Soy Martínez retiro la amoladora DeWalt."*  
   * **Máquina:** `AMO-01` está `EN_USO` por Carlos Gómez en Soldadura.  
   * **Resultado:** Rechazado. Mensaje verbal: *"La amoladora DeWalt no está disponible, la tiene Gómez en Soldadura."*
3. **Caso 3 (Devolución con Daño):**  
   * **Entrada:** *"Devuelvo el rotomartillo, tira chispas y humo."*  
   * **Máquina:** `ROT-02`.  
   * **Resultado:** Estado cambia a `EN_MANTENIMIENTO`, derivada inmediatamente a taller, alerta roja en dashboard.

---

## 6. Inventario de Archivos Desarrollados en `db_panol/`

```text
db_panol/
├── MEMORIA_DE_TRABAJO_DB.md          <-- Este documento maestro del Rol 1
├── schema.sql                         <-- DDL SQLite con 6 tablas en 3NF, índices y 4 vistas
├── seed_data.py                       <-- Generador determinista con semilla 20261028
├── db_manager.py                      <-- Capa de persistencia ACID consumida por Ian y James
├── test_db.py                         <-- Suite de pruebas unitarias y de integración (7/7 OK)
├── vocabulario_herramientas.txt       <-- Entregable para el ASR Whisper de Rol 2
└── data/
    ├── panol_obra.db                  <-- Base de datos SQLite activa (Modo WAL)
    └── panol_obra_backup.db           <-- Imagen virgen para reseteo instantáneo de la demo
```

---

## 7. Instrucciones de Ejecución y Reseteo

### Ejecutar las pruebas transaccionales:
```bash
py "db_panol/test_db.py"
```

### Regenerar la base de datos desde cero:
```bash
py "db_panol/seed_data.py"
```

### Resetear la base en caliente durante la demo (desde código Python):
```python
from db_manager import reset_database
res = reset_database()  # Restaura la base virgen en menos de 1 segundo
```
