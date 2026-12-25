# Smart Pañol — OLTP 3FN, Data Warehouse Estrella (Kimball) & Persistencia ACID Multi-Rol

Proyecto integrador de ingeniería y modelado de datos desarrollado en el **IFTS N.º 33** (Rol: **Data Engineer & DBA**). Combina:

1. **Entorno Dual OLTP → Data Warehouse Estrella (`sql/`):**
   - Esquema transaccional **3FN** (13 tablas con `FOREIGN KEY` y `CHECK`).
   - **Data Warehouse Estrella (Kimball)** con 2 tablas de hechos (`fact_prestamos_movimientos`, `fact_mantenimiento_taller`) y 7 dimensiones conformadas (`dim_tiempo`, `dim_hora`, `dim_maquinaria`, `dim_operario`, `dim_sector_obra`, `dim_fase_obra`, `dim_tipo_falla`).
   - **14 vistas SQL analíticas** organizadas en 3 ejes estratégicos (Custodia, Parque/Mantenimiento, Operación Tótem y Seguridad) + KPIs de cabecera.
   - Script consolidado *one-click* para MySQL/MariaDB (`sql/dw_panol_completo_para_phpmyadmin.sql`).
2. **Capa Transaccional ACID en SQLite 3 (`db_panol/`):**
   - `PRAGMA journal_mode = WAL;` y `PRAGMA foreign_keys = ON;`.
   - `db_manager.py`: módulo Python desacoplado para backend REST (FastAPI), ASR/Whisper y frontend.
   - `seed_data.py`: generador determinista reproducible.
   - `test_db.py`: suite de pruebas automatizadas de negocio y seguridad (**7/7 superadas**).
   - Backup virgen para reseteo en caliente (`db_panol/data/panol_obra_backup.db`).
3. **Contratos Multi-Rol (`entregables_roles/`):**
   - Contrato OpenAPI/REST (Backend), guía de mapeo de las 14 vistas (Frontend) y léxico acústico (ML/Whisper).

## Reglas de negocio implementadas (Guardrails)

- **RN-01:** Exclusividad temporal de custodia (cero solapamiento de préstamos por herramienta).
- **RN-02:** Bloqueo preventivo de retiro por estado ART / suspensión médica.
- **RN-03:** Derivación automática a `EN_MANTENIMIENTO` ante avería crítica en devolución.
- **RN-04:** Alertas de mantenimiento preventivo por horómetro (> 100 hs).
- **RN-05:** Auditoría legal de comandos de voz y *fallback* manual.
- **RN-06:** Control de herramientas "dormidas" u ociosas (> 48–72 hs).

## Estructura del repositorio

```text
├── sql/                   # OLTP 3FN, DW Estrella, poblado, 14 vistas y master MySQL
├── db_panol/              # Persistencia SQLite WAL, db_manager.py, seed_data.py y test_db.py
├── entregables_roles/     # Contratos API REST, Frontend UI y léxico Whisper ML
├── docs/                  # Informe técnico maestro y memoria de trabajo DBA
└── demo/                  # Demo HTML y panel de control Smart Pañol
```

## Cómo ejecutar las pruebas ACID localmente

```bash
cd db_panol
python test_db.py
```

## Autor
**Reinaldo Márquez** — Estudiante avanzado, Tecnicatura Superior en Ciencia de Datos e IA (IFTS N.º 33).
