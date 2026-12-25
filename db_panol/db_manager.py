"""
Módulo de Gestión de Base de Datos SQLite (Rol 1 - Data Engineer / Reinaldo)
Proyecto: Asistente de Gestión de Maquinaria y Pañol por Voz con LLMs
Identificador: PROY-PANOL-VOZ-DB-001 (Versión 2 Consolidada)

Maneja conexiones de alta concurrencia (modo WAL), transacciones atómicas (ACID),
reglas de negocio industriales (RN-01 a RN-06), consultas analíticas para el
dashboard de James y la función de reseteo instantáneo de demostración.
"""

import os
import shutil
import sqlite3
from typing import Dict, Any, List, Optional
from datetime import datetime

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, "data")
DB_PATH = os.path.join(DATA_DIR, "panol_obra.db")
BACKUP_PATH = os.path.join(DATA_DIR, "panol_obra_backup.db")


def get_db_connection() -> sqlite3.Connection:
    """
    Retorna una conexión a SQLite configurada con modo WAL, Row Factory
    y verificación obligatoria de claves foráneas.
    """
    conn = sqlite3.connect(DB_PATH, timeout=10.0)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    conn.execute("PRAGMA journal_mode = WAL;")
    return conn


def _normalizar_sector(cursor: sqlite3.Cursor, sector_texto: Optional[str]) -> str:
    """
    Mapea nombres informales de sector al ID canónico de la tabla sectores_obra.
    """
    if not sector_texto:
        return "FUNDACIONES"

    st = sector_texto.upper().strip()
    cursor.execute("SELECT id_sector FROM sectores_obra WHERE id_sector = ?", (st,))
    row = cursor.fetchone()
    if row:
        return row["id_sector"]

    # Mapeo semántico por aproximación
    mapeo = {
        "FUNDACION": "FUNDACIONES",
        "PILOTES": "FUNDACIONES",
        "LOSA": "LOSA_P2",
        "PISO 2": "LOSA_P2",
        "SEGUNDO PISO": "LOSA_P2",
        "TORRE": "TORRE_A",
        "SOLDADOR": "SOLDADURA",
        "HERRERIA": "SOLDADURA",
        "REDES": "INSTALACIONES",
        "PLOMERIA": "INSTALACIONES",
        "SANITARIA": "INSTALACIONES",
        "ESTACIONAMIENTO": "SUBSUELO",
        "SUB": "SUBSUELO"
    }
    for k, v in mapeo.items():
        if k in st:
            return v

    # Si no coincide exactamente, buscar si coincide parcialmente con nombre_sector
    cursor.execute("SELECT id_sector FROM sectores_obra WHERE UPPER(nombre_sector) LIKE ?", (f"%{st}%",))
    row = cursor.fetchone()
    if row:
        return row["id_sector"]

    return "FUNDACIONES"


def _resolver_maquina_disponible(cursor: sqlite3.Cursor, id_o_tipo: str) -> Optional[sqlite3.Row]:
    """
    Busca una máquina por código exacto (ROT-02) o encuentra una unidad disponible
    por tipo canónico (rotomartillo, amoladora, hormigonera, trompito, etc.).
    """
    identificador = id_o_tipo.strip().upper()

    # 1. Búsqueda por código exacto
    cursor.execute("SELECT * FROM maquinaria WHERE id_codigo = ?", (identificador,))
    maquina = cursor.fetchone()
    if maquina:
        return maquina

    # 2. Si no es un código exacto, buscar por tipo/nombre disponible
    termino = id_o_tipo.strip().lower()
    if termino in ("trompito", "trompillo"):
        termino = "hormigonera"
    elif termino == "agujereadora":
        termino = "taladro"
    elif termino == "chancha":
        termino = "vibrador"
    elif termino == "torito":
        termino = "autoelevador"

    cursor.execute("""
        SELECT * FROM maquinaria 
        WHERE estado = 'DISPONIBLE' AND (LOWER(nombre) LIKE ? OR LOWER(id_codigo) LIKE ?)
        ORDER BY id_codigo ASC LIMIT 1
    """, (f"%{termino}%", f"%{termino}%"))
    return cursor.fetchone()


# =====================================================================
# OPERACIONES TRANSACCIONALES (ACID)
# =====================================================================

def prestar_maquinaria(
    legajo_operario: int,
    id_maquinaria_o_tipo: str,
    sector: Optional[str] = "FUNDACIONES"
) -> Dict[str, Any]:
    """
    Registra el retiro de una máquina aplicando una transacción atómica (ACID).
    
    Reglas de negocio aplicadas:
    - RN-01: La máquina DEBE estar en estado 'DISPONIBLE'.
    - RN-02: El operario DEBE existir y tener 'habilitado == 1'.
    - Inserción en 'transacciones' (tipo_accion = 'RETIRO').
    """
    conn = get_db_connection()
    try:
        with conn:
            cursor = conn.cursor()

            # 1. Validar operario
            cursor.execute(
                "SELECT id_legajo, nombre, apellido, habilitado FROM operarios WHERE id_legajo = ?",
                (legajo_operario,)
            )
            operario = cursor.fetchone()
            if not operario:
                return {
                    "exito": False,
                    "codigo": "OPERARIO_NO_EXISTE",
                    "mensaje": f"El legajo {legajo_operario} no figura registrado en el personal de obra."
                }
            if not operario["habilitado"]:
                return {
                    "exito": False,
                    "codigo": "OPERARIO_INHABILITADO",
                    "mensaje": f"El operario {operario['nombre']} {operario['apellido']} (Legajo {legajo_operario}) está inhabilitado por ART/HyS."
                }

            # 2. Validar máquina
            maquina = _resolver_maquina_disponible(cursor, id_maquinaria_o_tipo)
            if not maquina:
                return {
                    "exito": False,
                    "codigo": "MAQUINA_NO_EXISTE_O_AGOTADA",
                    "mensaje": f"No se encontró stock disponible para la herramienta solicitada ('{id_maquinaria_o_tipo}')."
                }

            cod_maquina = maquina["id_codigo"]

            # Si se buscó por código exacto y no está DISPONIBLE, dar detalle
            if maquina["estado"] != "DISPONIBLE":
                poseedor = "otro operario"
                if maquina["legajo_poseedor_actual"]:
                    cursor.execute("SELECT nombre, apellido FROM operarios WHERE id_legajo = ?", (maquina["legajo_poseedor_actual"],))
                    op_row = cursor.fetchone()
                    if op_row:
                        poseedor = f"{op_row['nombre']} {op_row['apellido']}"

                return {
                    "exito": False,
                    "codigo": "MAQUINA_NO_DISPONIBLE",
                    "mensaje": (
                        f"La herramienta {maquina['nombre']} ({cod_maquina}) no está disponible. "
                        f"Estado: {maquina['estado']}, en sector {maquina['ubicacion_actual']}, asignada a {poseedor}."
                    )
                }

            # 3. Normalizar sector
            sector_valido = _normalizar_sector(cursor, sector)

            # 4. Actualizar maquinaria (Transición atómica a EN_USO)
            cursor.execute("""
                UPDATE maquinaria 
                SET estado = 'EN_USO', ubicacion_actual = ?, legajo_poseedor_actual = ?
                WHERE id_codigo = ?
            """, (sector_valido, legajo_operario, cod_maquina))

            # 5. Registrar en libro diario de transacciones (RN-05)
            cursor.execute("""
                INSERT INTO transacciones (legajo_operario, id_maquinaria, tipo_accion, id_sector, canal_origen)
                VALUES (?, ?, 'RETIRO', ?, 'VOZ_TOTEM')
            """, (legajo_operario, cod_maquina, sector_valido))

            nombre_completo = f"{operario['nombre']} {operario['apellido']}"
            return {
                "exito": True,
                "codigo": "PRESTAMO_EXITOSO",
                "mensaje": f"Préstamo confirmado. {maquina['nombre']} ({cod_maquina}) asignada a {nombre_completo} para el sector {sector_valido}.",
                "datos": {
                    "id_maquinaria": cod_maquina,
                    "nombre_maquinaria": maquina["nombre"],
                    "legajo": legajo_operario,
                    "operario": nombre_completo,
                    "sector": sector_valido
                }
            }

    except Exception as e:
        return {"exito": False, "codigo": "ERROR_DATABASE", "mensaje": f"Error transaccional en préstamo: {str(e)}"}
    finally:
        conn.close()


def devolver_maquinaria(
    id_maquinaria_o_tipo: str,
    legajo_operario: Optional[int] = None,
    tiene_falla: bool = False,
    severidad_falla: str = "NINGUNA",
    descripcion_falla: Optional[str] = None
) -> Dict[str, Any]:
    """
    Registra la devolución de una herramienta.
    
    Reglas de negocio:
    - RN-03: Si hay reporte de avería (MODERADA, GRAVE o CRITICA), la máquina
      pasa automáticamente a 'EN_MANTENIMIENTO' y se guarda en 'reportes_falla'.
    - RN-04: Se libera la custodia del operario (legajo_poseedor_actual = NULL).
    - Inserción en 'transacciones' (tipo_accion = 'DEVOLUCION').
    """
    conn = get_db_connection()
    try:
        with conn:
            cursor = conn.cursor()

            # 1. Buscar la máquina (por código o por tenencia del operario)
            identificador = id_maquinaria_o_tipo.strip().upper()
            cursor.execute("SELECT * FROM maquinaria WHERE id_codigo = ?", (identificador,))
            maquina = cursor.fetchone()

            if not maquina and legajo_operario:
                # Buscar qué máquina tiene prestada este operario
                cursor.execute("""
                    SELECT * FROM maquinaria 
                    WHERE legajo_poseedor_actual = ? AND estado = 'EN_USO'
                    ORDER BY id_codigo ASC LIMIT 1
                """, (legajo_operario,))
                maquina = cursor.fetchone()

            if not maquina:
                return {
                    "exito": False,
                    "codigo": "MAQUINA_NO_ENCONTRADA",
                    "mensaje": f"No se pudo identificar la herramienta a devolver ('{id_maquinaria_o_tipo}')."
                }

            cod_maquina = maquina["id_codigo"]
            legajo_responsable = legajo_operario or maquina["legajo_poseedor_actual"] or 1042

            # 2. Evaluar severidad y aplicar Regla RN-03 (Derivación a taller)
            severidad_normalizada = severidad_falla.upper().strip() if severidad_falla else "NINGUNA"
            es_falla_activa = tiene_falla or (severidad_normalizada in ("LEVE", "MODERADA", "GRAVE", "CRITICA"))

            if es_falla_activa and severidad_normalizada in ("MODERADA", "GRAVE", "CRITICA"):
                nuevo_estado = "EN_MANTENIMIENTO"
                nueva_ubicacion = "TALLER DE MANTENIMIENTO"
                motivo = "Derivada preventivamente a taller de mantenimiento."
            elif es_falla_activa and severidad_normalizada == "LEVE":
                nuevo_estado = "DISPONIBLE"
                nueva_ubicacion = "PAÑOL CENTRAL"
                motivo = "Devuelta a pañol con nota de observación preventiva leve."
            else:
                nuevo_estado = "DISPONIBLE"
                nueva_ubicacion = "PAÑOL CENTRAL"
                motivo = "Ingresada operativamente al stock de pañol."

            # 3. Actualizar estado y liberar custodia (RN-04)
            cursor.execute("""
                UPDATE maquinaria 
                SET estado = ?, ubicacion_actual = ?, legajo_poseedor_actual = NULL
                WHERE id_codigo = ?
            """, (nuevo_estado, nueva_ubicacion, cod_maquina))

            # 4. Registrar en libro diario de transacciones
            cursor.execute("""
                INSERT INTO transacciones (legajo_operario, id_maquinaria, tipo_accion, id_sector, canal_origen)
                VALUES (?, ?, 'DEVOLUCION', 'PANOL_CENTRAL', 'VOZ_TOTEM')
            """, (legajo_responsable, cod_maquina))

            # 5. Si hay avería, registrar en bitácora de reportes_falla
            if es_falla_activa:
                desc = descripcion_falla or "Desperfecto reportado al momento de la devolución verbal."
                cursor.execute("""
                    INSERT INTO reportes_falla (id_maquinaria, legajo_reporta, descripcion_averia, severidad, estado_reparacion)
                    VALUES (?, ?, ?, ?, 'PENDIENTE')
                """, (cod_maquina, legajo_responsable, desc, severidad_normalizada if severidad_normalizada != "NINGUNA" else "LEVE"))

            return {
                "exito": True,
                "codigo": "DEVOLUCION_EXITOSA",
                "mensaje": f"Devolución de {maquina['nombre']} ({cod_maquina}) registrada. {motivo}",
                "datos": {
                    "id_maquinaria": cod_maquina,
                    "nombre_maquinaria": maquina["nombre"],
                    "estado_final": nuevo_estado,
                    "ubicacion": nueva_ubicacion,
                    "reporte_falla_registrado": es_falla_activa
                }
            }

    except Exception as e:
        return {"exito": False, "codigo": "ERROR_DATABASE", "mensaje": f"Error transaccional en devolución: {str(e)}"}
    finally:
        conn.close()


def registrar_falla_directa(
    id_maquinaria: str,
    legajo_reporta: int,
    descripcion: str,
    severidad: str = "GRAVE"
) -> Dict[str, Any]:
    """
    Registra una falla reportada directamente y bloquea la máquina si procede.
    """
    conn = get_db_connection()
    try:
        with conn:
            cursor = conn.cursor()
            cursor.execute("SELECT * FROM maquinaria WHERE id_codigo = ?", (id_maquinaria.upper(),))
            maq = cursor.fetchone()
            if not maq:
                return {"exito": False, "codigo": "MAQUINA_NO_EXISTE", "mensaje": f"Herramienta {id_maquinaria} no encontrada."}

            sev = severidad.upper().strip()
            if sev in ("MODERADA", "GRAVE", "CRITICA"):
                cursor.execute("""
                    UPDATE maquinaria 
                    SET estado = 'EN_MANTENIMIENTO', ubicacion_actual = 'TALLER DE MANTENIMIENTO'
                    WHERE id_codigo = ?
                """, (maq["id_codigo"],))

            cursor.execute("""
                INSERT INTO reportes_falla (id_maquinaria, legajo_reporta, descripcion_averia, severidad, estado_reparacion)
                VALUES (?, ?, ?, ?, 'PENDIENTE')
            """, (maq["id_codigo"], legajo_reporta, descripcion, sev))

            return {
                "exito": True,
                "codigo": "FALLA_REGISTRADA",
                "mensaje": f"Falla para {maq['nombre']} ({maq['id_codigo']}) registrada con severidad {sev}."
            }
    except Exception as e:
        return {"exito": False, "codigo": "ERROR_DATABASE", "mensaje": str(e)}
    finally:
        conn.close()


# =====================================================================
# CONSULTAS DE LECTURA Y ANALÍTICAS (Para James - Frontend & BI)
# =====================================================================

def consultar_stock_en_vivo() -> List[Dict[str, Any]]:
    """Alimenta la grilla en tiempo real del frontend del pañolero."""
    conn = get_db_connection()
    try:
        cursor = conn.cursor()
        cursor.execute("""
            SELECT 
                m.id_codigo,
                m.nombre,
                m.marca,
                m.modelo,
                c.nombre_categoria AS categoria,
                m.estado,
                m.ubicacion_actual,
                COALESCE(o.nombre || ' ' || o.apellido, '—') AS poseedor_actual,
                COALESCE(o.id_legajo, '') AS legajo_poseedor
            FROM maquinaria m
            JOIN categorias_maquinaria c ON m.id_categoria = c.id_categoria
            LEFT JOIN operarios o ON m.legajo_poseedor_actual = o.id_legajo
            ORDER BY m.id_codigo ASC;
        """)
        return [dict(row) for row in cursor.fetchall()]
    finally:
        conn.close()


def consultar_disponibilidad(termino_busqueda: str) -> List[Dict[str, Any]]:
    """Consulta máquinas disponibles según código o término de búsqueda."""
    conn = get_db_connection()
    try:
        cursor = conn.cursor()
        t = f"%{termino_busqueda.strip().lower()}%"
        cursor.execute("""
            SELECT id_codigo, nombre, marca, modelo, ubicacion_actual
            FROM maquinaria
            WHERE estado = 'DISPONIBLE' 
              AND (LOWER(nombre) LIKE ? OR LOWER(marca) LIKE ? OR LOWER(id_codigo) LIKE ?)
            ORDER BY id_codigo ASC;
        """, (t, t, t))
        return [dict(row) for row in cursor.fetchall()]
    finally:
        conn.close()


def obtener_kpis() -> Dict[str, Any]:
    """Retorna los indicadores clave (KPIs) ejecutivos del pañol."""
    conn = get_db_connection()
    try:
        cursor = conn.cursor()
        cursor.execute("SELECT * FROM vista_kpis_resumen;")
        kpi_row = dict(cursor.fetchone() or {})

        cursor.execute("SELECT COUNT(*) FROM operarios WHERE habilitado = 1;")
        kpi_row["operarios_habilitados"] = cursor.fetchone()[0]

        cursor.execute("SELECT COUNT(*) FROM transacciones;")
        kpi_row["total_movimientos_historicos"] = cursor.fetchone()[0]

        cursor.execute("SELECT COUNT(*) FROM reportes_falla WHERE estado_reparacion = 'PENDIENTE';")
        kpi_row["averias_pendientes"] = cursor.fetchone()[0]

        return kpi_row
    finally:
        conn.close()


def obtener_alertas_mantenimiento() -> List[Dict[str, Any]]:
    """Retorna las máquinas actualmente averiadas con su nivel de criticidad."""
    conn = get_db_connection()
    try:
        cursor = conn.cursor()
        cursor.execute("SELECT * FROM vista_alertas_mantenimiento;")
        return [dict(row) for row in cursor.fetchall()]
    finally:
        conn.close()


def obtener_historial_reciente(limite: int = 15) -> List[Dict[str, Any]]:
    """Retorna los últimos movimientos registrados para el feed de eventos."""
    conn = get_db_connection()
    try:
        cursor = conn.cursor()
        cursor.execute("""
            SELECT 
                t.id_transaccion,
                t.fecha_hora,
                t.tipo_accion,
                t.id_maquinaria,
                m.nombre AS maquina_nombre,
                t.legajo_operario,
                o.nombre || ' ' || o.apellido AS operario_nombre,
                t.id_sector
            FROM transacciones t
            JOIN maquinaria m ON t.id_maquinaria = m.id_codigo
            JOIN operarios o ON t.legajo_operario = o.id_legajo
            ORDER BY t.id_transaccion DESC
            LIMIT ?;
        """, (limite,))
        return [dict(row) for row in cursor.fetchall()]
    finally:
        conn.close()


# =====================================================================
# RESETEO INSTANTÁNEO EN CALIENTE (Para demostraciones académicas)
# =====================================================================

def reset_database() -> Dict[str, Any]:
    """
    Restaura la base de datos a su estado virgen inicial en menos de 2 segundos,
    copiando panol_obra_backup.db sobre panol_obra.db.
    Permite reiniciar el escenario tantas veces como sea necesario durante la demo.
    """
    if not os.path.exists(BACKUP_PATH):
        return {
            "exito": False,
            "mensaje": f"No se encontró el archivo de backup en {BACKUP_PATH}."
        }

    try:
        # Cerrar posibles checkpoints o conexiones y sobreescribir archivo
        shutil.copyfile(BACKUP_PATH, DB_PATH)
        return {
            "exito": True,
            "mensaje": "Base de datos restaurada exitosamente a su estado inicial de demostración."
        }
    except Exception as e:
        return {
            "exito": False,
            "mensaje": f"Error al restaurar base de datos: {str(e)}"
        }
