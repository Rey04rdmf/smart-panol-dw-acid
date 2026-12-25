# CONTRATO DE DATOS Y ESPECIFICACIÓN DE ENDPOINTS (ROL A - BACKEND & FASTAPI)
**Proyecto:** "Smart Pañol": Asistente de Pañol con Trazabilidad por Voz e IA  
**Código:** `PROY-PANOL-VOZ-DB-001`  
**Emisor:** Rol B — Data Engineer & DBA (Reinaldo)  
**Receptor:** Rol A — Backend Developer (APIs & Lógica de Negocio)  
**Tecnología Recomendada:** Python 3.11+ / FastAPI / SQLAlchemy / Pydantic v2  
**Bases de Datos:** MySQL 8.0+ / MariaDB (`dw_panol_obra` y `panol_obra`)  
**Fecha:** Noviembre 2026

---

## 1. VISIÓN GENERAL Y CONEXIÓN
El Rol B ha dejado preparadas las tablas transaccionales (OLTP), las tablas dimensionales (OLAP) y **14 Vistas SQL nativas** de alto rendimiento en el motor MySQL.
El backend en FastAPI debe actuar como orquestador entre:
1. El Tótem de Voz y la interfaz web del pañolero (Modo Operativo).
2. El motor Whisper ASR de reconocimiento acústico (Rol C).
3. El tablero de control gerencial de BI (Rol D / Modo Analítico).

### Parámetros de Conexión de Base de Datos
```python
# database.py
from sqlalchemy.ext.asyncio import create_async_engine, AsyncSession
from sqlalchemy.orm import sessionmaker

# Conexión a la base transaccional y al Data Warehouse
DATABASE_URL_OLTP = "mysql+aiomysql://root:@localhost:3306/panol_obra?charset=utf8mb4"
DATABASE_URL_DW   = "mysql+aiomysql://root:@localhost:3306/dw_panol_obra?charset=utf8mb4"

engine_dw = create_async_engine(DATABASE_URL_DW, pool_pre_ping=True, echo=False)
AsyncSessionDW = sessionmaker(engine_dw, class_=AsyncSession, expire_on_commit=False)
```

---

## 2. CATÁLOGO DE ENDPOINTS RESTful

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                        MAPA DE ENDPOINTS DE LA API (FASTAPI)                           │
├─────────┬───────────────────────────────────────┬──────────────────────────────────────┤
│ MÉTODO  │ RUTA ENDPOINT                         │ VISTA / TABLA SQL SUBYACENTE         │
├─────────┼───────────────────────────────────────┼──────────────────────────────────────┤
│ GET     │ /api/v1/panel-operativo/en-vivo       │ vw_panel_operativo_en_vivo           │
│ GET     │ /api/v1/dashboard/cabecera-kpis       │ vw_panel_analitico_cabecera_9kpis    │
│ GET     │ /api/v1/dashboard/eje1-custodia       │ vw_eje1_* (3 vistas combinadas)      │
│ GET     │ /api/v1/dashboard/eje2-parque         │ vw_eje2_* (3 vistas combinadas)      │
│ GET     │ /api/v1/dashboard/eje3-totem          │ vw_eje3_* (3 vistas combinadas)      │
│ POST    │ /api/v1/transacciones/despacho        │ transacciones_movimientos (OLTP)     │
│ POST    │ /api/v1/transacciones/devolucion      │ transacciones_movimientos + taller   │
│ POST    │ /api/v1/auditoria/comando-voz         │ auditoria_comandos_voz (OLTP)        │
└─────────┴───────────────────────────────────────┴──────────────────────────────────────┘
```

---

## 3. ESPECIFICACIÓN DETALLADA DE ENDPOINTS

### 3.1. GET `/api/v1/panel-operativo/en-vivo`
* **Propósito:** Alimenta la grilla en tiempo real del pañolero con el estado físico y semaforizado de cada herramienta.
* **Consulta SQL Subyacente:** `SELECT * FROM vw_panel_operativo_en_vivo ORDER BY codigo_herramienta ASC;`
* **Respuesta Exitosa (HTTP 200):**
```json
[
  {
    "codigo_herramienta": "ROT-01",
    "marca": "Bosch",
    "modelo_comercial": "GBH 2-28 D Professional",
    "rubro_funcional": "Demolición y Perforación",
    "semaforo_estado_en_vivo": "🟢 DISPONIBLE",
    "ubicacion_fisica_actual": "EN PAÑOL: ESTANTE-A1",
    "operario_custodio_actual": "En custodia de Pañol",
    "cuadrilla_actual": "-",
    "estado_art_custodio": "NO_APLICA",
    "horas_en_custodia_actual": 0.0,
    "alerta_operativa_inmediata": "OPERACIÓN NORMAL"
  },
  {
    "codigo_herramienta": "ROT-02",
    "marca": "Bosch",
    "modelo_comercial": "GBH 2-28 D Professional",
    "rubro_funcional": "Demolición y Perforación",
    "semaforo_estado_en_vivo": "🟡 EN_USO",
    "ubicacion_fisica_actual": "EN FRENTE: Subsuelo Estacionamiento (Subsuelo -1)",
    "operario_custodio_actual": "Juan Manuel Pérez",
    "cuadrilla_actual": "Cuadrilla Alfa",
    "estado_art_custodio": "HABILITADO",
    "horas_en_custodia_actual": 8.0,
    "alerta_operativa_inmediata": "OPERACIÓN NORMAL"
  },
  {
    "codigo_herramienta": "SEN-01",
    "marca": "Makita",
    "modelo_comercial": "LW1401 Cortadora Sensitiva 14"",
    "rubro_funcional": "Corte y Amolado",
    "semaforo_estado_en_vivo": "🔴 EN_MANTENIMIENTO",
    "ubicacion_fisica_actual": "TALLER MECÁNICO (Cuarentena)",
    "operario_custodio_actual": "En custodia de Pañol",
    "cuadrilla_actual": "-",
    "estado_art_custodio": "NO_APLICA",
    "horas_en_custodia_actual": 0.0,
    "alerta_operativa_inmediata": "ALERTA: Equipo en reparación técnica"
  }
]
```

---

### 3.2. GET `/api/v1/dashboard/cabecera-kpis`
* **Propósito:** Alimenta las 9 tarjetas de KPIs consolidados en la cabecera ejecutiva.
* **Consulta SQL Subyacente:** `SELECT * FROM vw_panel_analitico_cabecera_9kpis;`
* **Respuesta Exitosa (HTTP 200):**
```json
{
  "eje1_custodia": {
    "tasa_ocupacion_pct": 73.33,
    "tiempo_promedio_custodia_hs": 8.95,
    "herramientas_dormidas_cant": 1
  },
  "eje2_parque": {
    "disponibilidad_operativa_pct": 26.67,
    "alerta_mantenimiento_horometro_cant": 1,
    "tasa_fuera_servicio_pct": 3.33
  },
  "eje3_totem": {
    "total_transacciones_procesadas": 27,
    "tiempo_medio_despacho_segundos": 2.65,
    "bloqueos_preventivos_seguridad_cant": 2
  }
}
```

---

### 3.3. GET `/api/v1/dashboard/eje1-custodia`
* **Propósito:** Provee los datos para los 3 gráficos analíticos del Eje 1 (Barras apiladas, Ranking Top 10 y Mapa de calor).
* **Vistas SQL Consultadas:**
  - `vw_eje1_q1_barras_apiladas_sectores`
  - `vw_eje1_q2_ranking_operarios_semaforo`
  - `vw_eje1_q3_matriz_calor_herramientas_dormidas`
* **Respuesta Exitosa (HTTP 200):**
```json
{
  "barras_apiladas_sectores": [
    {
      "nombre_sector": "Frente Fundaciones y Pilotes",
      "nivel_piso": "Subsuelo -2",
      "rubro_funcional": "Demolición y Perforación",
      "cantidad_prestamos": 6,
      "total_horas_retencion": 54.08,
      "promedio_horas_por_prestamo": 9.01
    }
  ],
  "ranking_operarios": [
    {
      "nk_legajo": 1023,
      "nombre_completo": "Jorge Daniel Ramos",
      "rol_puesto": "Oficial Albañil",
      "nombre_cuadrilla": "Cuadrilla Beta",
      "estado_art": "HABILITADO",
      "total_prestamos_solicitados": 3,
      "devoluciones_con_demora": 2,
      "total_horas_demora_acumulada": 64.00,
      "semaforo_disciplina_custodia": "🔴 RETENCION_CRITICA"
    }
  ],
  "matriz_calor_dormidas": [
    {
      "nombre_sector": "Torre Principal y Fachada",
      "nombre_fase": "Mampostería y Cerramientos",
      "herramientas_actuales_en_sector": 1,
      "herramientas_dormidas_mas_48h": 1,
      "dias_sin_movimiento_max": 3.0,
      "nivel_alerta_mapa_calor": "🔴 ALTA_ACUMULACION_OCIOSA"
    }
  ]
}
```

---

### 3.4. GET `/api/v1/dashboard/eje2-parque`
* **Propósito:** Provee los datos para los 3 gráficos analíticos del Eje 2 (Rotación Top 5, Dispersión Fallas vs Costos y Tabla Horómetros).
* **Vistas SQL Consultadas:**
  - `vw_eje2_q1_top_herramientas_rotacion`
  - `vw_eje2_q2_dispersion_fallas_costos`
  - `vw_eje2_q3_zona_roja_horometros`
* **Respuesta Exitosa (HTTP 200):**
```json
{
  "top_rotacion": [
    {
      "modelo_comercial": "GBH 2-28 D Professional",
      "rubro_funcional": "Demolición y Perforación",
      "marca": "Bosch",
      "total_salidas_prestamo": 6,
      "horas_totales_operadas": 54.91,
      "tasa_rotacion_relativa_pct": 22.22
    }
  ],
  "dispersion_fallas_costos": [
    {
      "marca": "Makita",
      "modelo_comercial": "LW1401 Cortadora Sensitiva 14"",
      "eje_x_horas_uso_al_fallar": 95.0,
      "eje_y_frecuencia_fallas": 1,
      "tamano_burbuja_costo_total_ars": 93500.0,
      "promedio_horas_inmovilizada": 96.0
    }
  ],
  "zona_roja_horometros": [
    {
      "nk_codigo_visual": "HOR-01",
      "marca": "Menegotti",
      "modelo_comercial": "Hormigonera Trompito 130L",
      "umbral_limite_service_hs": 100,
      "horometro_acumulado_horas": 112.5,
      "porcentaje_vida_service_consumido": 112.5,
      "estado_semaforo_horometro": "🟡 ZONA_AMARILLA_ADVERTENCIA (101-120 hs)"
    }
  ]
}
```

---

### 3.5. GET `/api/v1/dashboard/eje3-totem`
* **Propósito:** Provee los datos para los 3 gráficos analíticos del Eje 3 (Líneas temporales de picos, Dona de severidades y Tarjeta de merma patrimonial).
* **Vistas SQL Consultadas:**
  - `vw_eje3_q1_lineas_picos_horarios`
  - `vw_eje3_q2_dona_severidad_averias`
  - `vw_eje3_q3_tarjeta_impacto_merma`
* **Respuesta Exitosa (HTTP 200):**
```json
{
  "picos_horarios": [
    {
      "hora_formateada": "07:30",
      "franja_operativa_pañol": "PICO_MANANA_ENTRADA (07:30 - 08:30)",
      "despachos_salida_en_horario": 3,
      "devoluciones_reingreso_en_horario": 0,
      "promedio_segundos_por_atencion": 2.45
    },
    {
      "hora_formateada": "17:00",
      "franja_operativa_pañol": "PICO_TARDE_DEVOLUCION (16:30 - 17:30)",
      "despachos_salida_en_horario": 0,
      "devoluciones_reingreso_en_horario": 6,
      "promedio_segundos_por_atencion": 2.65
    }
  ],
  "dona_severidad_averias": [
    {
      "nivel_severidad": "CRITICA",
      "cantidad_ordenes": 1,
      "porcentaje_distribucion": 20.0,
      "costo_financiero_total_ars": 93500.0,
      "color_semaforo_hex": "#E74C3C"
    },
    {
      "nivel_severidad": "ALTA",
      "cantidad_ordenes": 1,
      "porcentaje_distribucion": 20.0,
      "costo_financiero_total_ars": 65000.0,
      "color_semaforo_hex": "#E67E22"
    },
    {
      "nivel_severidad": "MEDIA",
      "cantidad_ordenes": 2,
      "porcentaje_distribucion": 40.0,
      "costo_financiero_total_ars": 55000.0,
      "color_semaforo_hex": "#F1C40F"
    },
    {
      "nivel_severidad": "LEVE",
      "cantidad_ordenes": 1,
      "porcentaje_distribucion": 20.0,
      "costo_financiero_total_ars": 15000.0,
      "color_semaforo_hex": "#2ECC71"
    }
  ],
  "impacto_merma": {
    "valor_patrimonio_parque_ars": 18450000.0,
    "tasa_merma_historica_papel_pct": 5.0,
    "perdida_historica_papel_ars": 922500.0,
    "tasa_merma_smart_panol_pct": 0.4,
    "perdida_actual_smart_panol_ars": 73800.0,
    "ahorro_patrimonial_neto_ars": 848700.0,
    "eficiencia_reduccion_extravios_pct": "92.0%"
  }
}
```

---

### 3.6. POST `/api/v1/transacciones/despacho`
* **Propósito:** Registra una salida de herramienta por comando de voz o interfaz manual.
* **Payload de Solicitud (Request Body):**
```json
{
  "codigo_visual": "ROT-01",
  "legajo_operario": 1011,
  "codigo_sector": "FUNDACIONES",
  "codigo_fase": "FAS-02",
  "duracion_esperada_horas": 8.0,
  "comando_voz_id": 15
}
```
* **Lógica de Validación Obligatoria:**
  1. Verificar que el operario tenga `estado_art == 'HABILITADO'`.
     - Si está suspendido $implies$ Retornar **HTTP 403 Forbidden**: `{"error": "OPERARIO_BLOQUEADO_ART", "mensaje": "Operario con suspensión médica preventiva. No habilitado para retirar maquinaria."}`
  2. Verificar que la herramienta tenga `estado_actual == 'DISPONIBLE'`.
     - Si ya está en uso $implies$ Retornar **HTTP 409 Conflict**: `{"error": "HERRAMIENTA_EN_USO", "mensaje": "La herramienta ROT-02 se encuentra en custodia de otro operario."}`
     - Si está en taller $implies$ Retornar **HTTP 422 Unprocessable**: `{"error": "HERRAMIENTA_EN_MANTENIMIENTO", "mensaje": "Herramienta en taller mecánico por reparación técnica."}`
* **Respuesta Exitosa (HTTP 201 Created):**
```json
{
  "id_transaccion": 28,
  "codigo_visual": "ROT-01",
  "estado": "ABIERTO",
  "fecha_hora_salida": "2026-11-14T07:45:00-03:00",
  "mensaje": "Préstamo concedido exitosamente. Custodia transferida al Oficial Juan Manuel Pérez."
}
```

---

### 3.7. POST `/api/v1/transacciones/devolucion`
* **Propósito:** Registra el reingreso de una herramienta a pañol y calcula desvíos de tiempo.
* **Payload de Solicitud:**
```json
{
  "codigo_visual": "ROT-01",
  "reporte_falla": false,
  "descripcion_falla": null,
  "severidad_falla": null
}
```
* **Lógica de Negocio:**
  - Cierra la transacción abierta asignando `fecha_hora_devolucion_real = NOW()`.
  - Calcula `duracion_horas` real y actualiza `horometro_acumulado_horas`.
  - Si `reporte_falla == true`: Cambia el estado de la herramienta a `EN_MANTENIMIENTO` y crea automáticamente un registro en `reportes_falla` y una orden en `ordenes_taller`.
