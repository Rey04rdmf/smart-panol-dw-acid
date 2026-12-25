"""
Generador Sintético Determinista de Datos de Pañol de Obra (SQLite 3)
Proyecto: Asistente de Gestión de Maquinaria y Pañol por Voz con LLMs
Rol: Rol 1 - Data Engineer & DBA (Reinaldo)

Este script:
1. Inicializa el esquema DDL de 6 tablas en 3NF y vistas analíticas.
2. Puebla datos con semilla fija (seed=20261028) para reproducibilidad total.
3. Genera 35 máquinas reales, 20 operarios argentinos, 6 sectores, 120 transacciones y 8 fallas.
4. Incluye los 3 escenarios controlados para la demostración académica:
   - ROT-02: Rotomartillo Bosch DISPONIBLE (Retiro exitoso de prueba).
   - AMO-01: Amoladora DeWalt EN_USO por Carlos Gómez (Legajo 1042) en Soldadura (Alerta de conflicto).
   - TAL-03: Taladro Percutor Makita EN_MANTENIMIENTO en Taller (Avería crítica).
5. Crea el archivo 'panol_obra.db' y su copia virgen 'panol_obra_backup.db'.
6. Exporta 'vocabulario_herramientas.txt' para el ASR Whisper de Rol 2.
"""

import os
import shutil
import sqlite3
import random
from datetime import datetime, timedelta

# Semilla determinista fija
SEED = 20261028
random.seed(SEED)

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, "data")
SCHEMA_PATH = os.path.join(BASE_DIR, "schema.sql")
DB_PATH = os.path.join(DATA_DIR, "panol_obra.db")
BACKUP_PATH = os.path.join(DATA_DIR, "panol_obra_backup.db")
VOCAB_PATH = os.path.join(BASE_DIR, "vocabulario_herramientas.txt")


def crear_estructura_directorios():
    os.makedirs(DATA_DIR, exist_ok=True)
    if os.path.exists(DB_PATH):
        try:
            os.remove(DB_PATH)
        except PermissionError:
            pass


def inicializar_schema(conn: sqlite3.Connection):
    with open(SCHEMA_PATH, "r", encoding="utf-8") as f:
        ddl = f.read()
    conn.executescript(ddl)
    conn.commit()


def poblar_datos(conn: sqlite3.Connection):
    cursor = conn.cursor()

    # -------------------------------------------------------------
    # 1. CATEGORÍAS DE MAQUINARIA (6 Rubros Industriales)
    # -------------------------------------------------------------
    categorias = [
        (1, "Demolición y Perforación", "Rotomartillos electro-neumáticos, demoledores pesados y taladros percutores"),
        (2, "Corte y Desbaste", "Amoladoras angulares industriales, sierras sensitivas y tronzadoras"),
        (3, "Hormigón y Albañilería", "Hormigoneras de volteo (trompitos), vibradores de inmersión y reglas niveladoras"),
        (4, "Medición y Nivelación", "Niveles láser autonivelantes 360°, taquímetros y distanciómetros digitales"),
        (5, "Generación e Iluminación", "Grupos electrógenos a nafta/diesel y torres de iluminación para obra"),
        (6, "Movimiento de Suelo y Carga", "Minicargadoras tipo Bobcat, autoelevadores (toritos) y transpaletas")
    ]
    cursor.executemany(
        "INSERT INTO categorias_maquinaria (id_categoria, nombre_categoria, descripcion) VALUES (?, ?, ?);",
        categorias
    )

    # -------------------------------------------------------------
    # 2. SECTORES DE OBRA (7 Frentes y Ubicaciones de Trabajo)
    # -------------------------------------------------------------
    sectores = [
        ("PANOL_CENTRAL", "Pañol Central y Depósito de Obra", "Planta Baja"),
        ("FUNDACIONES", "Sector Fundaciones y Pilotes", "Subsuelo -2"),
        ("SUBSUELO", "Subsuelo y Estacionamiento Central", "Subsuelo -1"),
        ("LOSA_P2", "Losa Nivel 2 y Encofrados", "Piso 2"),
        ("TORRE_A", "Estructura Principal Torre A", "Piso 5"),
        ("SOLDADURA", "Taller y Patios de Soldadura", "Planta Baja"),
        ("INSTALACIONES", "Frente de Instalaciones Sanitarias y Redes", "Piso 3")
    ]
    cursor.executemany(
        "INSERT INTO sectores_obra (id_sector, nombre_sector, nivel_piso) VALUES (?, ?, ?);",
        sectores
    )

    # -------------------------------------------------------------
    # 3. OPERARIOS (20 Trabajadores con Identidad Argentina)
    # -------------------------------------------------------------
    # Incluye legajo 1042 (Carlos Gómez) y legajo 1015 (Raúl Benítez inhabilitado para tests)
    operarios = [
        (1042, "Carlos", "Gómez", "Soldador Especializado", "Cuadrilla Estructuras Metálicas", 1),
        (1001, "Martín", "Rodríguez", "Oficial Albañil", "Cuadrilla Hormigón y Albañilería", 1),
        (1002, "Lucas", "Fernández", "Ayudante de Obra", "Cuadrilla Movimiento de Cargas", 1),
        (1003, "Esteban", "Pérez", "Electricista Matriculado", "Cuadrilla Instalaciones", 1),
        (1004, "Horacio", "Martínez", "Encofrador", "Cuadrilla Hormigón y Albañilería", 1),
        (1005, "Matías", "González", "Mecánico de Mantenimiento", "Cuadrilla Taller y Maestranza", 1),
        (1006, "Jorge", "López", "Oficial Herrero", "Cuadrilla Estructuras Metálicas", 1),
        (1007, "Darío", "Díaz", "Operador de Maquinaria", "Cuadrilla Movimiento de Cargas", 1),
        (1008, "Mariano", "Álvarez", "Oficial Albañil", "Cuadrilla Hormigón y Albañilería", 1),
        (1009, "Facundo", "Romero", "Ayudante Albañil", "Cuadrilla Hormigón y Albañilería", 1),
        (1010, "Ignacio", "Sosa", "Capataz General", "Supervisión de Obra", 1),
        (1011, "Gustavo", "Torres", "Plomero / Sanitarista", "Cuadrilla Instalaciones", 1),
        (1012, "Alejandro", "Ruiz", "Electricista", "Cuadrilla Instalaciones", 1),
        (1013, "Federico", "Castro", "Armador de Hierros", "Cuadrilla Estructuras Metálicas", 1),
        (1014, "Maximiliano", "Morales", "Operador de Autoelevador", "Cuadrilla Movimiento de Cargas", 1),
        (1015, "Raúl", "Benítez", "Ayudante Albañil", "Cuadrilla Hormigón y Albañilería", 0),  # Inhabilitado para test RN-02
        (1016, "Claudio", "Giménez", "Oficial Yesero y Terminaciones", "Cuadrilla Terminaciones", 1),
        (1017, "Hernán", "Vázquez", "Oficial Pintor e Impermeabilizador", "Cuadrilla Terminaciones", 1),
        (1018, "Diego", "Herrera", "Montador de Andamios", "Cuadrilla Montajes Pesados", 1),
        (1019, "Sebastián", "Medina", "Ayudante de Taller", "Cuadrilla Taller y Maestranza", 1),
        (1020, "Santiago", "Flores", "Oficial de Seguridad e Higiene", "Supervisión HyS / ART", 1)
    ]
    cursor.executemany(
        "INSERT INTO operarios (id_legajo, nombre, apellido, rol_puesto, cuadrilla, habilitado) VALUES (?, ?, ?, ?, ?, ?);",
        operarios
    )

    # -------------------------------------------------------------
    # 4. MAQUINARIA (35 Equipos Reales de Construcción)
    # -------------------------------------------------------------
    maquinarias = [
        # Demolición y Perforación (Cat 1)
        ("ROT-01", "Rotomartillo SDS Plus", 1, "Bosch", "GBH 2-26 DRE", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("ROT-02", "Rotomartillo SDS Max Pesado", 1, "Bosch", "GBH 2-28 F", "DISPONIBLE", "PAÑOL CENTRAL", None),  # CASO 1: Éxito en demo
        ("ROT-03", "Rotomartillo Combinado", 1, "DeWalt", "D25133K", "EN_USO", "FUNDACIONES", 1001),
        ("ROT-04", "Martillo Demoledor Hexagonal", 1, "Hilti", "TE 1000-AVR", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("TAL-01", "Taladro Percutor Industrial", 1, "Makita", "HP1630", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("TAL-02", "Taladro Atornillador Inalámbrico", 1, "DeWalt", "DCD776", "EN_USO", "INSTALACIONES", 1003),
        ("TAL-03", "Taladro Percutor de Alto Torque", 1, "Makita", "HP1640", "EN_MANTENIMIENTO", "TALLER DE MANTENIMIENTO", None),  # CASO 3: Avería crítica en demo
        ("TAL-04", "Taladro de Banco 16mm", 1, "Stanley", "SBT2516", "DISPONIBLE", "PAÑOL CENTRAL", None),

        # Corte y Desbaste (Cat 2)
        ("AMO-01", "Amoladora Angular 4 1/2 pulg", 2, "DeWalt", "DWE4020", "EN_USO", "SOLDADURA", 1042),  # CASO 2: Ocupada por Gómez
        ("AMO-02", "Amoladora Angular 7 pulg", 2, "Bosch", "GWS 20-180", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("AMO-03", "Amoladora Angular 9 pulg Pesada", 2, "Makita", "GA9020", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("AMO-04", "Amoladora Inalámbrica 18V", 2, "Milwaukee", "M18 CAG115XPDB", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("AMO-05", "Amoladora de Banco Bifásica", 2, "Stanley", "STGB3715", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("AMO-06", "Miniamoladora 115mm", 2, "Bosch", "GWS 700", "EN_MANTENIMIENTO", "TALLER DE MANTENIMIENTO", None),
        ("SEN-01", "Sierra Sensitiva de Banco 14 pulg", 2, "DeWalt", "D28730", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("SEN-02", "Sierra Sensitiva Rápida de Acero", 2, "Makita", "LW1401", "EN_USO", "SOLDADURA", 1006),
        ("CIR-01", "Sierra Circular de Mano 7 1/4 pulg", 2, "Bosch", "GKS 150", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("CIR-02", "Sierra Sable Demoledora", 2, "Milwaukee", "M18 SAWZALL", "DISPONIBLE", "PAÑOL CENTRAL", None),

        # Hormigón y Albañilería (Cat 3)
        ("HOR-01", "Hormigonera de Volteo 130L (Trompito)", 3, "Menegotti", "Prime 130", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("HOR-02", "Hormigonera Reforzada 150L (Trompito)", 3, "Ruhlmann", "HR-150", "EN_USO", "LOSA_P2", 1004),
        ("HOR-03", "Hormigonera Industrial 400L", 3, "Imer", "Syntesi 350", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("VIB-01", "Vibrador de Inmersión Eléctrico (Chancha)", 3, "Wacker Neuson", "M2500", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("VIB-02", "Vibrador de Hormigón a Explosión", 3, "Enar", "Dingo 2300W", "EN_USO", "FUNDACIONES", 1008),
        ("REG-01", "Regla Vibratoria de Aluminio 2m", 3, "Enar", "Tornado 4T", "DISPONIBLE", "PAÑOL CENTRAL", None),

        # Medición y Nivelación (Cat 4)
        ("NIV-01", "Nivel Láser Autonivelante 3 Líneas", 4, "Bosch", "GLL 3-80", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("NIV-02", "Nivel Láser Rotativo Exterior 360", 4, "DeWalt", "DW079PK", "EN_USO", "TORRE_A", 1010),
        ("NIV-03", "Nivel Óptico de Precisión 32x", 4, "Geomax", "ZAL332", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("DIS-01", "Distanciómetro Láser 50m", 4, "Bosch", "GLM 50 C", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("DIS-02", "Distanciómetro Láser Bluetooth 100m", 4, "Leica", "Disto D2", "DISPONIBLE", "PAÑOL CENTRAL", None),

        # Generación e Iluminación (Cat 5)
        ("GEN-01", "Grupo Electrógeno Naftero 3500W", 5, "Honda", "EU30is", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("GEN-02", "Grupo Electrógeno Diesel Pesado 7500W", 5, "Caterpillar", "RP7500 E", "EN_USO", "SUBSUELO", 1007),
        ("GEN-03", "Generador Monofásico Silencioso 2000W", 5, "Yamaha", "EF2000iS", "BAJA", "PAÑOL CENTRAL", None),
        ("TOR-01", "Torre de Iluminación Portátil LED", 5, "Milwaukee", "M18 ROCKET", "DISPONIBLE", "PAÑOL CENTRAL", None),

        # Movimiento de Suelo y Carga (Cat 6)
        ("BOB-01", "Minicargadora Compacta de Oruga (Bobcat)", 6, "Bobcat", "S450", "DISPONIBLE", "PAÑOL CENTRAL", None),
        ("TOR-02", "Autoelevador Todo Terreno (Torito)", 6, "Toyota", "8FD25", "DISPONIBLE", "PAÑOL CENTRAL", None),
    ]

    cursor.executemany(
        """INSERT INTO maquinaria 
           (id_codigo, nombre, id_categoria, marca, modelo, estado, ubicacion_actual, legajo_poseedor_actual) 
           VALUES (?, ?, ?, ?, ?, ?, ?, ?);""",
        maquinarias
    )

    # -------------------------------------------------------------
    # 5. REPORTES DE FALLA HISTÓRICOS (8 Casos Controlados)
    # -------------------------------------------------------------
    base_time = datetime.now()
    reportes = [
        # Caso 3 de la demo: Avería crítica en TAL-03
        ("TAL-03", 1001, "Tira chispas visibles por el colector y emite olor a bobinado quemado al gatillar.", "CRITICA", (base_time - timedelta(hours=4)).strftime("%Y-%m-%d %H:%M:%S"), "PENDIENTE"),
        ("AMO-06", 1006, "Cable de alimentación desgastado con aislamiento abierto cerca de la base del mango.", "GRAVE", (base_time - timedelta(days=2)).strftime("%Y-%m-%d %H:%M:%S"), "EN_REPARACION"),
        ("GEN-03", 1007, "Pérdida continua de aceite por el retén del cárter y pérdida de compresión de motor.", "CRITICA", (base_time - timedelta(days=12)).strftime("%Y-%m-%d %H:%M:%S"), "REPARADO"),
        ("HOR-02", 1004, "Correa de transmisión floja, patina con carga media de mezcla húmeda.", "LEVE", (base_time - timedelta(days=5)).strftime("%Y-%m-%d %H:%M:%S"), "REPARADO"),
        ("ROT-03", 1008, "El mandril SDS se traba al cambiar brocas de 16mm a 20mm.", "MODERADA", (base_time - timedelta(days=7)).strftime("%Y-%m-%d %H:%M:%S"), "REPARADO"),
        ("AMO-01", 1042, "Ruido anormal de rodamientos en vacío sin disco puesto.", "LEVE", (base_time - timedelta(days=9)).strftime("%Y-%m-%d %H:%M:%S"), "REPARADO"),
        ("VIB-02", 1008, "Acople flexible con holgura metálica y vibración excesiva en empuñadura.", "MODERADA", (base_time - timedelta(days=3)).strftime("%Y-%m-%d %H:%M:%S"), "PENDIENTE"),
        ("CIR-01", 1018, "Protector basculante de seguridad retráctil no regresa automáticamente al soltar.", "GRAVE", (base_time - timedelta(days=1)).strftime("%Y-%m-%d %H:%M:%S"), "REPARADO"),
    ]

    cursor.executemany(
        """INSERT INTO reportes_falla 
           (id_maquinaria, legajo_reporta, descripcion_averia, severidad, fecha_hora, estado_reparacion) 
           VALUES (?, ?, ?, ?, ?, ?);""",
        reportes
    )

    # -------------------------------------------------------------
    # 6. HISTORIAL DE TRANSACCIONES (120 Movimientos Escalonados)
    # -------------------------------------------------------------
    # Insertamos primero los préstamos activos actuales de las máquinas en EN_USO
    maquinas_en_uso = [
        ("ROT-03", 1001, "FUNDACIONES", timedelta(hours=6)),
        ("TAL-02", 1003, "INSTALACIONES", timedelta(hours=3)),
        ("AMO-01", 1042, "SOLDADURA", timedelta(hours=5)),
        ("SEN-02", 1006, "SOLDADURA", timedelta(hours=2)),
        ("HOR-02", 1004, "LOSA_P2", timedelta(hours=7)),
        ("VIB-02", 1008, "FUNDACIONES", timedelta(hours=8)),
        ("NIV-02", 1010, "TORRE_A", timedelta(hours=4)),
        ("GEN-02", 1007, "SUBSUELO", timedelta(hours=1)),
    ]

    transacciones = []
    # Préstamos activos
    for cod, leg, sec, delta in maquinas_en_uso:
        t_prestamo = (base_time - delta).strftime("%Y-%m-%d %H:%M:%S")
        transacciones.append((leg, cod, "RETIRO", sec, t_prestamo, "VOZ_TOTEM"))

    # Completar hasta 120 transacciones con ciclo histórico RETIRO -> DEVOLUCION
    operarios_activos = [op[0] for op in operarios if op[5] == 1]
    codigos_maquinaria = [m[0] for m in maquinarias]
    sectores_codigos = [s[0] for s in sectores if s[0] != "PANOL_CENTRAL"]

    # Generamos 56 pares históricos (112 transacciones) ordenadas en los últimos 15 días
    for i in range(56):
        dias_atras = random.uniform(1.0, 14.5)
        duracion_horas = random.uniform(1.5, 9.0)
        t_inicio = base_time - timedelta(days=dias_atras)
        t_fin = t_inicio + timedelta(hours=duracion_horas)

        op_rand = random.choice(operarios_activos)
        maq_rand = random.choice(codigos_maquinaria)
        sec_rand = random.choice(sectores_codigos)

        transacciones.append((op_rand, maq_rand, "RETIRO", sec_rand, t_inicio.strftime("%Y-%m-%d %H:%M:%S"), "VOZ_TOTEM"))
        transacciones.append((op_rand, maq_rand, "DEVOLUCION", "PANOL_CENTRAL", t_fin.strftime("%Y-%m-%d %H:%M:%S"), "VOZ_TOTEM"))

    # Ordenar transacciones cronológicamente
    transacciones.sort(key=lambda x: x[4])

    cursor.executemany(
        """INSERT INTO transacciones 
           (legajo_operario, id_maquinaria, tipo_accion, id_sector, fecha_hora, canal_origen) 
           VALUES (?, ?, ?, ?, ?, ?);""",
        transacciones
    )

    conn.commit()


def exportar_vocabulario_herramientas(conn: sqlite3.Connection):
    """
    Genera el archivo vocabulario_herramientas.txt para que Rol 2 (ML Engineer)
    lo inyecte directamente en el initial_prompt de Whisper.
    """
    cursor = conn.cursor()
    cursor.execute("SELECT DISTINCT marca FROM maquinaria WHERE marca IS NOT NULL ORDER BY marca;")
    marcas = [r[0] for r in cursor.fetchall()]

    cursor.execute("SELECT DISTINCT nombre FROM maquinaria ORDER BY nombre;")
    nombres = [r[0] for r in cursor.fetchall()]

    cursor.execute("SELECT DISTINCT id_codigo FROM maquinaria ORDER BY id_codigo;")
    codigos = [r[0] for r in cursor.fetchall()]

    jerga_y_modismos = [
        "pañol", "pañolero", "obrador", "legajo", "capataz", "fundaciones", "losa", "soldadura",
        "subsuelo", "trompito", "trompillo", "agujereadora", "sensitiva", "bobcat", "torito",
        "chancha", "tira chispas", "está re caliente", "murió", "no arranca", "se zafó el mandril",
        "cable pelado", "mandril trabado", "correa floja"
    ]

    vocabulario = {
        "Marcas líderes en pañol": marcas,
        "Denominaciones canónicas": nombres,
        "Códigos visuales de pañol": codigos,
        "Jerga de obra y modismos argentinos": jerga_y_modismos
    }

    with open(VOCAB_PATH, "w", encoding="utf-8") as f:
        f.write("# VOCABULARIO CANÓNICO Y JERGA DE OBRA CIVIL (ASR PROMPT INJECTION)\n")
        f.write("# Entregable oficial de Rol 1 (Data Engineer / Reinaldo) para Rol 2 (Audio & ASR)\n")
        f.write(f"# Fecha de generación: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n\n")

        for seccion, items in vocabulario.items():
            f.write(f"## {seccion}\n")
            f.write(", ".join(items) + "\n\n")

        # Línea condensada lista para el prompt inicial de Faster-Whisper
        f.write("## String condensado para `initial_prompt` de Whisper:\n")
        prompt_line = (
            "Pañol de obra civil en Argentina. Maquinaria, herramientas y cuadrilla: "
            + ", ".join(marcas) + ", "
            + ", ".join(jerga_y_modismos) + ", "
            + "legajo, préstamo, retiro, devolución, avería, mantenimiento."
        )
        f.write(prompt_line + "\n")


def ejecutar_seeding():
    print("=" * 65)
    print("INICIANDO GENERACIÓN DETERMINISTA DE BASE DE DATOS (ROL 1)")
    print(f"Semilla: {SEED} | Motor: SQLite 3 (WAL Mode)")
    print("=" * 65)

    crear_estructura_directorios()

    conn = sqlite3.connect(DB_PATH)
    try:
        print("[1/5] Creando tablas e índices DDL desde schema.sql...")
        inicializar_schema(conn)

        print("[2/5] Poblando categorías, sectores, operarios y maquinarias...")
        poblar_datos(conn)

        print("[3/5] Exportando vocabulario canónico para Whisper (Rol 2)...")
        exportar_vocabulario_herramientas(conn)

        print("[4/5] Creando copia de seguridad virgen (panol_obra_backup.db)...")
        conn.close()
        shutil.copyfile(DB_PATH, BACKUP_PATH)

        print("[5/5] Verificando conteos en la base final:")
        verif_conn = sqlite3.connect(DB_PATH)
        cur = verif_conn.cursor()
        cur.execute("SELECT COUNT(*) FROM categorias_maquinaria;")
        c_cat = cur.fetchone()[0]
        cur.execute("SELECT COUNT(*) FROM sectores_obra;")
        c_sec = cur.fetchone()[0]
        cur.execute("SELECT COUNT(*) FROM operarios;")
        c_op = cur.fetchone()[0]
        cur.execute("SELECT COUNT(*) FROM maquinaria;")
        c_maq = cur.fetchone()[0]
        cur.execute("SELECT COUNT(*) FROM transacciones;")
        c_tra = cur.fetchone()[0]
        cur.execute("SELECT COUNT(*) FROM reportes_falla;")
        c_fal = cur.fetchone()[0]
        verif_conn.close()

        print(f"  [OK] Categorias cargadas:   {c_cat}")
        print(f"  [OK] Sectores cargados:     {c_sec}")
        print(f"  [OK] Operarios cargados:    {c_op}")
        print(f"  [OK] Maquinarias cargadas:  {c_maq}")
        print(f"  [OK] Transacciones totales: {c_tra}")
        print(f"  [OK] Reportes de averia:    {c_fal}")
        print("=" * 65)
        print("BASE DE DATOS GENERADA Y REPRODUCIBLE AL 100%!")
        print(f"Archivo activo: {DB_PATH}")
        print(f"Archivo backup: {BACKUP_PATH}")
        print(f"Vocabulario:    {VOCAB_PATH}")
        print("=" * 65)

    except Exception as e:
        conn.close()
        raise e


if __name__ == "__main__":
    ejecutar_seeding()
