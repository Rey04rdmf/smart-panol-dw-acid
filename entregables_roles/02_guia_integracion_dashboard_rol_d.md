# GUÍA DE INTEGRACIÓN DE VISTAS Y DISEÑO DEL DASHBOARD (ROL D - FRONTEND & UI)
**Proyecto:** "Smart Pañol": Asistente de Pañol con Trazabilidad por Voz e IA  
**Código:** `PROY-PANOL-VOZ-DB-001`  
**Emisor:** Rol B — Data Engineer & DBA (Reinaldo)  
**Receptor:** Rol D — Frontend Developer (Dashboard BI & Interfaz Tótem)  
**Referencia de Estilo Visual:** Dashboard EOU (`petty/presentacion_proyecto_diapositivas.html`)  
**Fecha:** Noviembre 2026

---

## 1. VISIÓN DEL ESPACIO DE TRABAJO DUAL
El Frontend debe estructurarse en **dos grandes pantallas o pestañas principales**:
1. **MODO OPERATIVO (Presente / En Vivo):** El mostrador del pañolero. Grilla de activos, estado físico, botón de activación del Tótem de Voz con osciloscopio en tiempo real y formulario de fallback manual.
2. **MODO ANALÍTICO (Pasado / BI):** El tablero de control gerencial. Cabecera con 9 tarjetas de KPIs y 9 gráficos interactivos distribuidos por los 3 ejes de negocio.

---

## 2. GUÍA DE EXTRACCIÓN ("HALAR" TABLAS) POR COMPONENTE VISUAL

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│             MAPA DE EXTRACCIÓN: VISTA SQL -> ENDPOINT -> COMPONENTE FRONTEND           │
├──────────────────────────────────────┬────────────────────────┬────────────────────────┤
│ VISTA SQL DEL DATA WAREHOUSE         │ ENDPOINT FASTAPI (ROL A)│ COMPONENTE VISUAL UI  │
├──────────────────────────────────────┼────────────────────────┼────────────────────────┤
│ vw_panel_operativo_en_vivo           │ /api/v1/panel-operativo│ Grilla Semafórica 🟢🟡🔴│
│ vw_panel_analitico_cabecera_9kpis    │ /api/v1/cabecera-kpis  │ 9 Tarjetas KPIs Cabecera│
│ vw_eje1_q1_barras_apiladas_sectores  │ /api/v1/eje1-custodia  │ Gráfico Barras Apiladas│
│ vw_eje1_q2_ranking_operarios_semaforo│ /api/v1/eje1-custodia  │ Tabla Ranking Top 10   │
│ vw_eje1_q3_matriz_calor_dormidas     │ /api/v1/eje1-custodia  │ Mapa de Calor (Heatmap)│
│ vw_eje2_q1_top_herramientas_rotacion │ /api/v1/eje2-parque    │ Barras Horizontales Top│
│ vw_eje2_q2_dispersion_fallas_costos  │ /api/v1/eje2-parque    │ Scatter / Bubble Chart │
│ vw_eje2_q3_zona_roja_horometros      │ /api/v1/eje2-parque    │ Tabla Barras Progreso  │
│ vw_eje3_q1_lineas_picos_horarios     │ /api/v1/eje3-totem     │ Gráfico Líneas Picos Hs│
│ vw_eje3_q2_dona_severidad_averias    │ /api/v1/eje3-totem     │ Gráfico Dona Semáforo  │
│ vw_eje3_q3_tarjeta_impacto_merma     │ /api/v1/eje3-totem     │ Tarjeta Merma y Ahorro │
└──────────────────────────────────────┴────────────────────────┴────────────────────────┘
```

---

## 3. CÓMO RENDERIZAR CADA GRÁFICO (ESPECIFICACIÓN TÉCNICA)

### 3.1. Grilla del Modo Operativo (`vw_panel_operativo_en_vivo`)
- **Renderizado:** Tabla dinámica con buscador por código de barra / visual y filtro de estados.
- **Formato de Celdas:**
  - Si el estado contiene `🟢 DISPONIBLE` $\implies$ Badge verde con botón "Prestar".
  - Si el estado contiene `🟡 EN_USO` $\implies$ Badge amarillo mostrando custodio y botón "Devolver".
  - Si el estado contiene `🔴 EN_MANTENIMIENTO` $\implies$ Badge rojo indicando "En taller".
  - Si el estado contiene `🔴 VENCIDO_RETENCION` $\implies$ Badge rojo parpadeante "Retención > 72 hs".

---

### 3.2. Eje 1: Gráfico de Barras Apiladas por Sector (`vw_eje1_q1_barras_apiladas_sectores`)
- **Librería sugerida:** Chart.js / ApexCharts / Recharts.
- **Eje X:** Sectores de Obra (`FUNDACIONES`, `SUBSUELO`, `LOSA_P2`, `TORRE_A`).
- **Eje Y:** Total Horas de Retención (`total_horas_retencion`).
- **Series Apiladas:** Desglose por Rubro Funcional (`Demolición y Perforación`, `Corte y Amolado`, `Hormigón`).

---

### 3.3. Eje 1: Ranking Top 10 con Semáforo (`vw_eje1_q2_ranking_operarios_semaforo`)
- **Renderizado:** Tabla clasificada en orden descendente por `total_horas_demora_acumulada`.
- **Indicador:**
  - `🔴 RETENCION_CRITICA` (demora > 20 hs) $\implies$ Fila resaltada en rojo suave.
  - `🟡 DEMORA_LEVE` (demora > 0 hs) $\implies$ Fila resaltada en amarillo suave.
  - `🟢 AL_DIA_EJEMPLAR` $\implies$ Fila normal con check verde.

---

### 3.4. Eje 1: Mapa de Calor de Herramientas Dormidas (`vw_eje1_q3_matriz_calor_herramientas_dormidas`)
- **Eje Horizontal:** Días sin movimiento (0 a 1 día, 1 a 2 días, > 3 días).
- **Eje Vertical:** Sectores de Obra.
- **Intensidad de Color:** `costo_ocioso_inmovilizado_ars`. Alertas en rojo intenso para el sector `Torre Principal y Fachada` donde NIV-01 estuvo dormido 3 días.

---

### 3.5. Eje 2: Gráfico de Barras Horizontales Top 5 (`vw_eje2_q1_top_herramientas_rotacion`)
- **Eje Y (Categorías):** `modelo_comercial` (GBH 2-28 D, DWE4212, D25901K, etc.).
- **Eje X:** `total_salidas_prestamo`.
- **Tooltip:** Muestra `horas_totales_operadas` y `tasa_rotacion_relativa_pct`.

---

### 3.6. Eje 2: Gráfico de Dispersión / Burbujas (`vw_eje2_q2_dispersion_fallas_costos`)
- **Eje X:** `eje_x_horas_uso_al_fallar` (Horas de trabajo acumuladas).
- **Eje Y:** `eje_y_frecuencia_fallas` (Cantidad de ingresos a taller).
- **Tamaño de Burbuja:** `tamano_burbuja_costo_total_ars` ($ ARS gastados en repuestos y mano de obra).
- **Punto Crítico a Destacar:** Sensitiva Makita (`SEN-01`) con burbuja de gran tamaño ($ 93.500,00 ARS).

---

### 3.7. Eje 2: Tabla con Barra de Progreso de Horómetros (`vw_eje2_q3_zona_roja_horometros`)
- **Renderizado:** Tabla de parque de maquinaria.
- **Columna de Progreso:** Barra de color según consumo:
  - 0% a 100% $\implies$ Barra Verde.
  - 101% a 120% $\implies$ Barra Amarilla con icono de advertencia (`HOR-01` al 112.5%).
  - > 120% $\implies$ Barra Roja con candado de bloqueo.

---

### 3.8. Eje 3: Gráfico de Líneas Temporales de Picos (`vw_eje3_q1_lineas_picos_horarios`)
- **Eje X:** `hora_formateada` (07:00 a 18:00).
- **Línea Azul:** `despachos_salida_en_horario` (evidencia el pico matutino de 07:30 a 08:30).
- **Línea Naranja:** `devoluciones_reingreso_en_horario` (evidencia el pico vespertino de 16:30 a 17:30).

---

### 3.9. Eje 3: Gráfico de Dona Semafórico (`vw_eje3_q2_dona_severidad_averias`)
- **Valores:** `cantidad_ordenes` agrupado por `nivel_severidad`.
- **Colores Oficiales (usar el campo `color_semaforo_hex` que ya provee la vista SQL):**
  - `CRITICA`: `#E74C3C` (Rojo)
  - `ALTA`: `#E67E22` (Naranja)
  - `MEDIA`: `#F1C40F` (Amarillo)
  - `LEVE`: `#2ECC71` (Verde)

---

### 3.10. Eje 3: Tarjeta de Impacto Patrimonial (`vw_eje3_q3_tarjeta_impacto_merma`)
- **Renderizado:** Card ejecutiva destacada con métricas comparativas:
  - Pérdida histórica estimada (Papel 5.0%): **$ 922.500,00 ARS**
  - Pérdida actual Smart Pañol (0.4%): **$ 73.800,00 ARS**
  - **Ahorro Patrimonial Neto:** **$ 848.700,00 ARS** (Eficiencia: 92.0%).

---

## 4. REQUERIMIENTO ESPECIAL: VISOR DE FRECUENCIAS DE AUDIO (TÓTEM EN VIVO)
Para el modal del Tótem de Voz en el mostrador, se debe implementar un visualizador de ondas y frecuencias usando **Web Audio API**:

```javascript
// audioVisualizer.js - Componente Web Audio API para el Tótem
let audioContext, analyser, microphone, canvas, canvasCtx;

async function iniciarVisualizadorVoz(canvasId) {
    canvas = document.getElementById(canvasId);
    canvasCtx = canvas.getContext('2d');
    
    // Solicitar permiso de micrófono
    const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    audioContext = new (window.AudioContext || window.webkitAudioContext)();
    analyser = audioContext.createAnalyser();
    microphone = audioContext.createMediaStreamSource(stream);
    
    analyser.fftSize = 256;
    microphone.connect(analyser);
    
    dibujarEspectro();
}

function dibujarEspectro() {
    requestAnimationFrame(dibujarEspectro);
    const bufferLength = analyser.frequencyBinCount;
    const dataArray = new Uint8Array(bufferLength);
    analyser.getByteFrequencyData(dataArray);
    
    canvasCtx.fillStyle = '#1e293b'; // Fondo oscuro moderno
    canvasCtx.fillRect(0, 0, canvas.width, canvas.height);
    
    const barWidth = (canvas.width / bufferLength) * 2.5;
    let x = 0;
    
    for (let i = 0; i < bufferLength; i++) {
        const barHeight = dataArray[i] / 2;
        // Color verde lima dinámico para el Smart Pañol
        canvasCtx.fillStyle = 'rgb(16, 185, 129)';
        canvasCtx.fillRect(x, canvas.height - barHeight, barWidth, barHeight);
        x += barWidth + 1;
    }
}
```
