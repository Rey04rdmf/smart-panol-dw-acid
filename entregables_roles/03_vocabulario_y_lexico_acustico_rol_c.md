# ESPECIFICACIÓN DE VOCABULARIO Y MODELO ACÚSTICO (ROL C - WHISPER ASR)
**Proyecto:** "Smart Pañol": Asistente de Pañol con Trazabilidad por Voz e IA  
**Código:** `PROY-PANOL-VOZ-DB-001`  
**Emisor:** Rol B — Data Engineer & DBA (Reinaldo)  
**Receptor:** Rol C — ML Engineer (Modelos Faster-Whisper ASR & Transcripción)  
**Coordinación Técnica:** Alineado 100% con Ian (Rol A / Backend NLU - Qwen 3.5 en RTX 4080 SUPER)  
**Archivo de Vocabulario Plano:** `entregables_roles/vocabulario_herramientas_completo.txt`  
**Fecha:** Noviembre 2026

---

## 1. OBJETIVO DEL ROL DE MACHINE LEARNING (AUDIO / ASR)
El motor Faster-Whisper (modelo `base` con float16 en GPU) debe transcribir con máxima fidelidad el audio capturado por el micrófono del Tótem en el mostrador del pañol.
Para garantizar una **confianza ASR superior al 95%** y permitir que el motor NLU de Ian (Rol A) mantenga el **100% de acierto en normalización de jerga** obtenido en su benchmark del Día 6, se formaliza el léxico consolidado.

---

## 2. PROMPT PREFIXING SINCRONIZADO CON LOS 20 CASOS DE PRUEBA DE IAN
Al invocar la inferencia de Whisper, configurar el parámetro `initial_prompt` con la jerga de obra y códigos de inventario:

```python
# Transcripción con contexto de pañol de obra sincronizado
result = model.transcribe(
    audio_path,
    language="es",
    initial_prompt=(
        "Asistente de pañol inteligente. Jerga de obra argentina: "
        "bobcat (minicargadora), trompito o trompillo (hormigonera), chancha (vibrador de hormigon), "
        "sensitiva (sierra sensitiva), agujereadora (taladro), torito (autoelevador). "
        "Códigos: ROT-01, ROT-02, DEM-01, AMO-01, AMO-03, SEN-01, HOR-01, VIB-01, NIV-01, TAL-03, SOL-01. "
        "Frentes: Fundaciones, Subsuelo, Losa 2, Torre A, Sector Soldadura, Carpinteria, Depósito."
    )
)
```

---

## 3. TABLA DE NORMALIZACIÓN DE JERGA (CONTRATO WHISPER -> LLM DE IAN)

| Término Escuchado en Audio | Jerga Extraída | Normalización Canónica Pydantic | Destino en DB (`panol_obra` / `dw_panol`) |
| :--- | :--- | :--- | :--- |
| *"me llevo la bobcat a fundaciones"* | `bobcat` | `minicargadora` | Categoría: Movimiento de Suelo |
| *"anotame el trompito a losa 2"* | `trompito` | `hormigonera` | Categoría: Hormigón y Albañilería (`HOR-01`) |
| *"retiro la chancha para hormigonado"* | `chancha` | `vibrador de hormigon` | Categoría: Hormigón (`VIB-01`) |
| *"anotame la sensitiva para soldadura"* | `sensitiva` | `sierra sensitiva` | Categoría: Corte y Amolado (`SEN-01`) |
| *"necesito la agujereadora"* | `agujereadora`| `taladro` | Categoría: Demolición y Perforación |
| *"anotame el torito para pallets"* | `torito` | `autoelevador` | Categoría: Logística y Elevación |

---

## 4. CONTRATO DE SALIDA DEL ROL C (JSON DE ENTIDADES HACIA IAN)
El pipeline de audio debe entregar a FastAPI (`POST /api/voice/process` o `POST /api/semantic/extract`) un objeto estructurado:

```json
{
  "transcripcion_bruta": "che capataz, soy Carlos Gomez legajo 1042, me llevo el trompito a losa 2",
  "intencion": "RETIRAR",
  "legajo_operario": 1042,
  "nombre_operario": "Carlos Gomez",
  "codigo_herramienta": null,
  "tipo_maquinaria": "hormigonera",
  "sector_destino": "Losa 2",
  "reporte_falla": {
    "tiene_falla": false,
    "descripcion": null,
    "severidad": "NINGUNA"
  },
  "confianza_extraccion": 0.98,
  "metricas_audio": {
    "duracion_segundos": 2.45,
    "decibeles_rms": -13.80,
    "confianza_asr_pct": 98.20
  }
}
```

### Detección de Severidad de Fallas Técnicas (Casos 12 a 16 de Ian)
- **CRÍTICA:** *"tira chispas por el motor y recalienta"*, *"cable pelado con los alambres al aire"*, *"se clavó, salió humo y no arranca ni a palos"*.
- **GRAVE / ALTA:** *"se le rompió la correa del motor y no gira el tambor"*.
- **LEVE:** *"funciona bien pero tiene el mandril medio flojo"*.
