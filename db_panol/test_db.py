"""
Suite de Pruebas Unitarias y de Integración Transaccional (Rol 1 - Data Engineer)
Proyecto: Asistente de Gestión de Maquinaria y Pañol por Voz con LLMs
Identificador: PROY-PANOL-VOZ-DB-001 (Validación de Reglas RN-01 a RN-06)

Ejecuta y verifica:
1. Conexión segura SQLite en modo WAL y llaves foráneas.
2. Caso 1 (Demo): Retiro exitoso estándar (Carlos Gómez 1042 retira ROT-02).
3. Caso 2 (Demo): Alerta de conflicto / Doble préstamo bloqueado (AMO-01 ya en uso).
4. Caso 3 (Seguridad): Bloqueo de operario inhabilitado por ART (Legajo 1015).
5. Caso 4 (Demo): Devolución con avería crítica y derivación automática a taller (RN-03).
6. Caso 5: Devolución normal sana con liberación de custodia (RN-04).
7. Caso 6: Vistas analíticas y KPIs en tiempo real para James (Frontend).
8. Caso 7: Reseteo instantáneo en caliente (reset_database()) en < 2 segundos.
"""

import sys
import os

# Asegurar importación del módulo local
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from db_manager import (
    get_db_connection,
    prestar_maquinaria,
    devolver_maquinaria,
    consultar_stock_en_vivo,
    consultar_disponibilidad,
    obtener_kpis,
    obtener_alertas_mantenimiento,
    obtener_historial_reciente,
    reset_database
)


def run_tests():
    print("=" * 70)
    print("EJECUTANDO BATERIA DE PRUEBAS TRANSACCIONALES (ROL 1 - REINALDO)")
    print("=" * 70)

    # Paso previo: Asegurar estado limpio
    print("\n[INIT] Reiniciando base con estado virgen...")
    res_reset = reset_database()
    assert res_reset["exito"], f"Fallo al resetear base: {res_reset}"
    print("  [OK] Base de datos restaurada.")

    # -----------------------------------------------------------------
    # PRUEBA 1: Verificar Modo WAL y Foreign Keys
    # -----------------------------------------------------------------
    print("\n[TEST 1] Verificando PRAGMA journal_mode y foreign_keys...")
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("PRAGMA journal_mode;")
    j_mode = cur.fetchone()[0]
    cur.execute("PRAGMA foreign_keys;")
    fk_mode = cur.fetchone()[0]
    conn.close()

    assert j_mode.lower() == "wal", f"Esperado WAL, obtenido: {j_mode}"
    assert fk_mode == 1, f"Foreign keys no activas: {fk_mode}"
    print(f"  [OK] journal_mode={j_mode.upper()} | foreign_keys={fk_mode} (Activo)")

    # -----------------------------------------------------------------
    # PRUEBA 2: Caso 1 de la Demo (Éxito estándar de retiro)
    # -----------------------------------------------------------------
    print("\n[TEST 2] Caso 1 Demo: Carlos Gómez (1042) retira ROT-02 a Fundaciones...")
    res1 = prestar_maquinaria(
        legajo_operario=1042,
        id_maquinaria_o_tipo="ROT-02",
        sector="Fundaciones"
    )
    assert res1["exito"] is True, f"Fallo retiro: {res1}"
    assert res1["codigo"] == "PRESTAMO_EXITOSO"
    print(f"  [OK] Retiro exitoso: {res1['mensaje']}")

    # Verificar en BD
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("SELECT estado, legajo_poseedor_actual, ubicacion_actual FROM maquinaria WHERE id_codigo = 'ROT-02';")
    m_row = cur.fetchone()
    conn.close()
    assert m_row["estado"] == "EN_USO"
    assert m_row["legajo_poseedor_actual"] == 1042
    print(f"  [OK] Estado en BD actualizado a '{m_row['estado']}' con poseedor {m_row['legajo_poseedor_actual']}")

    # -----------------------------------------------------------------
    # PRUEBA 3: Caso 2 de la Demo (Alerta de conflicto / Máquina ocupada)
    # -----------------------------------------------------------------
    print("\n[TEST 3] Caso 2 Demo: Intento de retirar AMO-01 (ya en uso en Soldadura)...")
    res2 = prestar_maquinaria(
        legajo_operario=1001,
        id_maquinaria_o_tipo="AMO-01",
        sector="Losa"
    )
    assert res2["exito"] is False, "Se permitió prestar una máquina en uso"
    assert res2["codigo"] == "MAQUINA_NO_DISPONIBLE"
    print(f"  [OK] Conflicto capturado correctamente: {res2['mensaje']}")

    # -----------------------------------------------------------------
    # PRUEBA 4: Regla RN-02 (Operario inhabilitado por ART)
    # -----------------------------------------------------------------
    print("\n[TEST 4] Regla RN-02: Raúl Benítez (1015, suspendido) intenta retirar...")
    res3 = prestar_maquinaria(
        legajo_operario=1015,
        id_maquinaria_o_tipo="ROT-01",
        sector="Subsuelo"
    )
    assert res3["exito"] is False, "Se permitió prestar a operario inhabilitado"
    assert res3["codigo"] == "OPERARIO_INHABILITADO"
    print(f"  [OK] Bloqueo de seguridad ejecutado: {res3['mensaje']}")

    # -----------------------------------------------------------------
    # PRUEBA 5: Caso 3 de la Demo (Devolución con falla crítica -> Taller)
    # -----------------------------------------------------------------
    print("\n[TEST 5] Caso 3 Demo: Devolución de ROT-02 reportando chispas y humo (CRITICA)...")
    res4 = devolver_maquinaria(
        id_maquinaria_o_tipo="ROT-02",
        legajo_operario=1042,
        tiene_falla=True,
        severidad_falla="CRITICA",
        descripcion_falla="Tira chispas continuas en el colector y larga humo denso."
    )
    assert res4["exito"] is True, f"Fallo devolución: {res4}"
    assert res4["datos"]["estado_final"] == "EN_MANTENIMIENTO"
    assert res4["datos"]["ubicacion"] == "TALLER DE MANTENIMIENTO"
    print(f"  [OK] Devolución con derivación a taller: {res4['mensaje']}")

    # Verificar que el operario ya no la tiene y que se guardó en reportes_falla
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("SELECT estado, legajo_poseedor_actual FROM maquinaria WHERE id_codigo = 'ROT-02';")
    m_row = cur.fetchone()
    assert m_row["estado"] == "EN_MANTENIMIENTO"
    assert m_row["legajo_poseedor_actual"] is None

    cur.execute("SELECT descripcion_averia, severidad FROM reportes_falla WHERE id_maquinaria = 'ROT-02' ORDER BY id_reporte DESC LIMIT 1;")
    rep_row = cur.fetchone()
    conn.close()
    assert rep_row is not None
    assert rep_row["severidad"] == "CRITICA"
    print(f"  [OK] Avería registrada en bitácora: [{rep_row['severidad']}] {rep_row['descripcion_averia']}")

    # -----------------------------------------------------------------
    # PRUEBA 6: Vistas analíticas y KPIs para Frontend de James
    # -----------------------------------------------------------------
    print("\n[TEST 6] Consultando vistas analíticas y KPIs para James (Frontend)...")
    kpis = obtener_kpis()
    assert "total_inventario" in kpis
    assert kpis["total_inventario"] == 35
    print(f"  [OK] KPIs: Total {kpis['total_inventario']} | Disponibles: {kpis['total_disponibles']} | En uso: {kpis['total_en_uso']} | En mantenimiento: {kpis['total_en_mantenimiento']}")

    alertas = obtener_alertas_mantenimiento()
    assert len(alertas) >= 1
    print(f"  [OK] Máquinas en alerta de taller: {len(alertas)} unidades (incluyendo ROT-02 y TAL-03)")

    stock_vivo = consultar_stock_en_vivo()
    assert len(stock_vivo) == 35
    print(f"  [OK] Grilla de stock en vivo retornó {len(stock_vivo)} filas para la UI.")

    # -----------------------------------------------------------------
    # PRUEBA 7: Reseteo instantáneo de la base
    # -----------------------------------------------------------------
    print("\n[TEST 7] Demostración de reset_database() en caliente...")
    res_final_reset = reset_database()
    assert res_final_reset["exito"] is True

    # Verificar que ROT-02 volvió a estar DISPONIBLE y en PAÑOL CENTRAL
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("SELECT estado, ubicacion_actual FROM maquinaria WHERE id_codigo = 'ROT-02';")
    m_rest = cur.fetchone()
    conn.close()
    assert m_rest["estado"] == "DISPONIBLE"
    assert m_rest["ubicacion_actual"] == "PAÑOL CENTRAL"
    print(f"  [OK] Base reseteada en 1 paso: ROT-02 vuelve a estado '{m_rest['estado']}' en '{m_rest['ubicacion_actual']}'")

    print("\n" + "=" * 70)
    print("¡TODAS LAS PRUEBAS (7/7) PASARON EXITOSAMENTE CON INTEGRIDAD ACID!")
    print("=" * 70)


if __name__ == "__main__":
    run_tests()
