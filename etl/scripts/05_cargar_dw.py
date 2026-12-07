#!/usr/bin/env python3
"""ETL 05: consume salida Pentaho (103 columnas), audita atipicos y carga DW.

Python 3.10+; psycopg2-binary y python-dotenv. No depende de psql ni de Windows.
No se aceptan CSV DGT alternativos ni se genera un DW con datos antiguos.
"""
from __future__ import annotations

import argparse
import csv
from decimal import Decimal, InvalidOperation
import io
import os
from pathlib import Path
import re
import sys
from collections import Counter
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
SQL = ROOT / "sql"
PROCESSED = ROOT / "data" / "processed"
INTERIM = ROOT / "data" / "interim"
PENTAHO_OUTPUT = INTERIM / "dgt_ine_aemet_integrado.csv"
EXPECTED_COUNTS = {2023: 3887, 2024: 3758}
OTHER_SOURCES = [
    ("staging.ine_poblacion_raw", "INE_PROCESADO_ALICANTE_POBLACION_MUNICIPIOS_2023_2024.csv", ";", 6, 282),
    ("staging.aemet_mensual_raw", "AEMET_PROCESADO_ALICANTE_METEO_MENSUAL_ESTACIONES_2023_2024.csv", ";", 15, 48),
    ("staging.aemet_normales_raw", "AEMET_PROCESADO_ALICANTE_NORMALES_CLIMATICAS_1991_2020.csv", ";", 7, 24),
]
METRICS = ["TOTAL_VICTIMAS_24H", "TOTAL_VICTIMAS_30DF", "TOTAL_VEHICULOS", "TOTAL_MU24H", "TOTAL_HG24H", "KM"]


def expected_columns():
    """Extrae columnas del CREATE TABLE real: no duplicamos un esquema de 73 campos."""
    ddl = (SQL / "02g_crear_staging_dgt.sql").read_text(encoding="utf-8-sig")
    found = re.search(r"CREATE\s+TABLE\s+IF\s+NOT\s+EXISTS\s+staging\.dgt_accidentes_raw\s*\((.*?)\)\s*;", ddl, re.I | re.S)
    if not found:
        raise ValueError("No se pudo leer el esquema staging.dgt_accidentes_raw")
    cols = re.findall(r"^\s*([a-z0-9_]+)\s+TEXT\s*,?\s*$", found.group(1), re.I | re.M)
    if len(cols) != 73:
        raise ValueError(f"El staging DGT ya no tiene 73 columnas TEXT: {len(cols)}")
    return [c.upper() for c in cols]


def numeric_columns():
    """Normaliza campos numéricos de Pentaho Y los que PostgreSQL convierte.

    No basta con mirar los tipos de la primera KTR: otros campos, como ZONA,
    pueden salir de las KTR como cadenas '1,0' aunque la vista SQL real haga
    ::SMALLINT sobre ellos. Se deriva la lista adicional de 02g, no se
    hardcodean tipos ni se modifican códigos alfanuméricos o de municipio.
    """
    ktr = ET.parse(ROOT / "etl" / "transformaciones" / "01_dgt_extraccion.ktr").getroot()
    steps = ktr.findall(".//step")
    s = next(x for x in steps if x.findtext("name") == "CSV_DGT_ALICANTE")
    from_ktr = {
        f.findtext("name")
        for f in s.findall("./fields/field")
        if f.findtext("type") in ("Number", "Integer", "BigNumber")
    }
    ddl = (SQL / "02g_crear_staging_dgt.sql").read_text(encoding="utf-8-sig")
    cast_pattern = (
        r"NULLIF\s*\(\s*BTRIM\s*\(\s*([a-z0-9_]+)\s*\)"
        r"\s*,\s*''\s*\)\s*::\s*(SMALLINT|INTEGER|NUMERIC)"
    )
    from_sql = {name.upper() for name, _ in re.findall(cast_pattern, ddl, re.I)}
    if not from_sql or "ZONA" not in from_sql or "KM" not in from_sql:
        raise ValueError("No se pudieron identificar las columnas numéricas de la vista SQL")
    return from_ktr | from_sql


def numeric_normalize(value, field):
    value = value.strip()
    if not value:
        return ""
    # Pentaho puede exportar campos Number con separador decimal español
    # (por ejemplo ZONA='1,0', ANYO='2023,0' o KM='12,5').
    # Solo aceptamos coma decimal o punto decimal, sin separadores de miles,
    # para evitar reinterpretar valores ambiguos como 1.234,56.
    if ',' in value:
        if '.' in value or value.count(',') != 1:
            raise ValueError(f"Formato numérico ambiguo en {field}: {value!r}")
        normalizado = value.replace(',', '.')
    else:
        normalizado = value
    try:
        val = Decimal(normalizado)
    except InvalidOperation as exc:
        raise ValueError(f"No numérico en {field}: {value!r}") from exc
    if not val.is_finite():
        raise ValueError(f"Número no finito en {field}: {value!r}")
    # KM es decimal; las claves/códigos de la DGT son enteros (escritos a
    # menudo como '3.0' por las salidas de Spoon).
    if field != "KM":
        if val != val.to_integral_value():
            raise ValueError(f"Valor no entero en {field}: {value!r}")
        return str(int(val))
    return format(val, "f")


def percentile(values, p):
    """Percentil lineal estable, sin NumPy y conservando el máximo."""
    if not values:
        return None
    a = sorted(values)
    x = (len(a) - 1) * p
    i = int(x)
    return a[i] if i + 1 == len(a) else a[i] + (a[i + 1] - a[i]) * Decimal(str(x - i))


def prepare_dgt(outstream, report_path: Path):
    cols = expected_columns()
    nums = numeric_columns()
    records, peryear, seen = [], Counter(), set()
    if not PENTAHO_OUTPUT.is_file():
        raise FileNotFoundError(f"No existe la salida de Pentaho: {PENTAHO_OUTPUT}. Ejecuta antes las KTR 01-04.")
    if not (ROOT / 'etl/transformaciones/04_dgt_integracion_aemet.ktr').is_file():
        raise FileNotFoundError("Falta la transformación 04")
    with PENTAHO_OUTPUT.open("r", encoding="utf-8-sig", newline="") as source:
        rdr = csv.DictReader(source, delimiter=";")
        headers = rdr.fieldnames or []
        if len(headers) != 103 or len(set(headers)) != len(headers):
            raise ValueError(f"Salida 04 no compatible: se esperaban 103 cabeceras únicas, hay {len(headers)}")
        missing = [c for c in cols if c not in headers]
        if missing:
            raise ValueError("Faltan columnas DGT en la salida de Pentaho: " + ", ".join(missing))
        for n, row in enumerate(rdr, start=2):
            if None in row:
                raise ValueError(f"Fila {n} con más campos de los esperados")
            values = {}
            for col in cols:
                raw = row[col]
                if raw is None:
                    raise ValueError(f"Fila {n}: campo ausente {col}")
                values[col] = numeric_normalize(raw, col) if col in nums else raw.strip()
            try:
                year = int(values["ANYO"])
                province = int(values["COD_PROVINCIA"])
                month, day, hour = (int(values[c]) for c in ("MES", "DIA_SEMANA", "HORA"))
                key = (year, int(values["ID_ACCIDENTE"]))
            except (ValueError, KeyError) as exc:
                raise ValueError(f"Fila {n}: identificador/fecha inválido") from exc
            if province != 3 or year not in EXPECTED_COUNTS or not (1 <= month <= 12 and 1 <= day <= 7 and 0 <= hour <= 23):
                raise ValueError(f"Fila {n}: provincia/fecha/hora fuera de dominio")
            if key in seen:
                raise ValueError(f"Accidente duplicado (año, ID) {key}")
            seen.add(key)
            if not re.fullmatch(r"\d{5}", values["COD_MUNICIPIO"]):
                raise ValueError(f"Fila {n}: código de municipio inválido {values['COD_MUNICIPIO']!r}")
            peryear[year] += 1
            records.append(values)
    if peryear != EXPECTED_COUNTS:
        raise ValueError(f"Recuentos anuales inesperados en salida Pentaho: {dict(peryear)}; esperado: {EXPECTED_COUNTS}")

    # Auditoría de atípicos, sin borrado ni imputación: la gravedad alta es
    # información relevante. Umbral exploratorio: percentil 99 por variable.
    thresholds = {}
    for metric in METRICS:
        data = [Decimal(r[metric]) for r in records if r[metric] != ""]
        thresholds[metric] = percentile(data, Decimal("0.99"))
    report_path.parent.mkdir(parents=True, exist_ok=True)
    audit = []
    for row in records:
        for metric in METRICS:
            value = row[metric]
            if not value:
                continue
            num = Decimal(value)
            if num < 0:
                audit.append([row["ANYO"], row["ID_ACCIDENTE"], metric, value, "NEGATIVO_NO_PLAUSIBLE", "REVISAR_ORIGEN"])
            elif thresholds[metric] is not None and num > thresholds[metric]:
                audit.append([row["ANYO"], row["ID_ACCIDENTE"], metric, value, "SUPERIOR_P99", "CONSERVADO_PARA_REVISION"])
        for metric in ("TOTAL_VICTIMAS_24H", "TOTAL_VICTIMAS_30DF"):
            if row[metric] and Decimal(row[metric]) < 1:
                audit.append([row["ANYO"], row["ID_ACCIDENTE"], metric, row[metric], "VICTIMAS_MENOR_1", "REVISAR_ORIGEN"])
        for metric in ("TOTAL_MU24H", "TOTAL_HG24H", "TOTAL_VEHICULOS"):
            if not row[metric]:
                audit.append([row["ANYO"], row["ID_ACCIDENTE"], metric, "", "MEDIDA_OBLIGATORIA_VACIA", "REVISAR_ORIGEN"])
    # Inconsistencias internas informativas (hay al menos una en el origen).
    for row in records:
        total = row["TOTAL_VICTIMAS_24H"]
        parts = [row[c] for c in ("TOTAL_MU24H", "TOTAL_HG24H", "TOTAL_HL24H")]
        if total and all(x != "" for x in parts) and Decimal(total) != sum((Decimal(x) for x in parts), Decimal(0)):
            audit.append([row["ANYO"], row["ID_ACCIDENTE"], "TOTAL_VICTIMAS_24H", total, "NO_COINCIDE_SUMA_CATEGORIAS_24H", "CONSERVADO_PARA_REVISION"])
    # Documento autocontenido: los umbrales exactos constan en un segundo CSV.
    tmp_report = report_path.with_suffix(".csv.part")
    with tmp_report.open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, delimiter=";")
        w.writerow(["ANYO", "ID_ACCIDENTE", "VARIABLE", "VALOR", "REGLA", "ACCION"])
        w.writerows(audit)
    os.replace(tmp_report, report_path)
    with report_path.with_name("dgt_outliers_umbrales.csv").open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, delimiter=";")
        w.writerow(["VARIABLE", "PERCENTIL_99", "METODO"])
        w.writerows((k, str(v), "P99_GLOBAL_2023_2024") for k, v in thresholds.items())

    writer = csv.writer(outstream, delimiter=",", lineterminator="\n")
    writer.writerow(cols)
    for row in records:
        writer.writerow([row[c] for c in cols])
    outstream.flush()
    print(f"DGT: {len(records)} filas de 103 columnas Pentaho -> 73 columnas staging (2023={peryear[2023]}, 2024={peryear[2024]})")
    print(f"Outliers: {len(audit)} incidencias descriptivas; informes en {report_path.parent}")
    if any(item[-1] == "REVISAR_ORIGEN" for item in audit):
        raise ValueError("Hay incidencias de dominio/obligatoriedad. Revisar auditoría antes de cargar datos")
    return len(records)


def csv_verify(path, delim, ncols, nrows):
    if not path.is_file():
        raise FileNotFoundError(path)
    with path.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f, delimiter=delim)
        header = next(reader, [])
        if len(header) != ncols:
            raise ValueError(f"{path.name}: se esperaban {ncols} columnas, hay {len(header)}")
        count = 0
        for row in reader:
            if len(row) != ncols:
                raise ValueError(f"{path.name}: fila {count+2} con {len(row)} columnas")
            count += 1
        if count != nrows:
            raise ValueError(f"{path.name}: se esperaban {nrows} filas, hay {count}")
    print(f"Fuente verificada: {path.name} ({count} filas)")


def get_connection():
    try:
        import psycopg2
        from dotenv import load_dotenv
    except ImportError as exc:
        raise RuntimeError("Instala las dependencias: python -m pip install -r requirements.txt") from exc
    # Si existe .env, se usa localmente (gitignore); nunca se imprime contraseña.
    load_dotenv(ROOT / ".env")
    kwargs = dict(
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "5432")),
        dbname=os.getenv("DB_NAME", "accidentes_alicante"),
        user=os.getenv("DB_USER", "postgres"),
        connect_timeout=10,
    )
    # Si no hay DB_PASSWORD ni PGPASSWORD, libpq puede leer pgpass.conf/.pgpass.
    pwd = os.getenv("DB_PASSWORD") or os.getenv("PGPASSWORD")
    if pwd:
        kwargs["password"] = pwd
    return psycopg2.connect(**kwargs)


def run_sql(conn, filename):
    sqlpath = SQL / filename
    print("Ejecutando:", filename, flush=True)
    with conn.cursor() as cur:
        cur.execute(sqlpath.read_text(encoding="utf-8-sig"))
    # Los scripts SQL originales tienen BEGIN/COMMIT; mantener su contrato.
    conn.commit()


def count_check(conn):
    expected = {
        "dw.fact_accidente": 7645,
        "dw.fact_poblacion_municipal": 282,
        "dw.fact_clima_mensual": 48,
        "dw.fact_normal_climatologica": 24,
        "dw.dim_municipio": 142,
        "dw.dim_estacion": 2,
    }
    with conn.cursor() as cur:
        for table, n in expected.items():
            cur.execute(f"SELECT COUNT(*) FROM {table}")
            actual = cur.fetchone()[0]
            if actual != n:
                raise ValueError(f"{table}: {actual} filas, esperadas {n}")
            print(f"  {table}: {actual}")
        cur.execute("SELECT a.anio, COUNT(*) FROM dw.fact_accidente f JOIN dw.dim_anio a ON a.id_anio=f.id_anio GROUP BY a.anio")
        by_year = dict(cur.fetchall())
        if by_year != EXPECTED_COUNTS:
            raise ValueError(f"Recuento anual DW incorrecto: {by_year}")
        cur.execute("SELECT COUNT(*) FROM (SELECT id_anio,id_accidente_dgt FROM dw.fact_accidente GROUP BY 1,2 HAVING COUNT(*) > 1) d")
        if cur.fetchone()[0]:
            raise ValueError("El DW contiene accidentes duplicados")
    conn.commit()


def load_db(stage_text):
    conn = get_connection()
    try:
        for f in ("02b_cargar_dimensiones_temporales.sql", "02c_crear_staging_ine.sql", "02e_crear_staging_aemet.sql", "02g_crear_staging_dgt.sql"):
            run_sql(conn, f)
        # Una transacción: si falla cualquier COPY, se revierte el TRUNCATE.
        try:
            with conn.cursor() as cur:
                cur.execute("TRUNCATE TABLE staging.ine_poblacion_raw, staging.aemet_mensual_raw, staging.aemet_normales_raw, staging.dgt_accidentes_raw")
                for table, filename, delim, _, _ in OTHER_SOURCES:
                    with (PROCESSED / filename).open("r", encoding="utf-8-sig", newline="") as f:
                        cur.copy_expert(f"COPY {table} FROM STDIN WITH (FORMAT CSV, HEADER TRUE, DELIMITER '{delim}', ENCODING 'UTF8')", f)
                    print("  COPY", table)
                stage_text.seek(0)
                cur.copy_expert("COPY staging.dgt_accidentes_raw FROM STDIN WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',', ENCODING 'UTF8')", stage_text)
                print("  COPY staging.dgt_accidentes_raw <= Pentaho 04")
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        for f in ("02d_cargar_municipios_y_poblacion.sql", "02f_cargar_aemet.sql", "02h_cargar_dgt.sql", "05c_validacion_postcarga.sql"):
            run_sql(conn, f)
        count_check(conn)
    finally:
        conn.close()


def main():
    parser = argparse.ArgumentParser(description="Carga DW desde la salida real 04 de Pentaho y audita outliers")
    parser.add_argument("--solo-validar", action="store_true", help="Prepara y audita la salida Pentaho sin conectar con PostgreSQL")
    args = parser.parse_args()
    import tempfile
    with tempfile.TemporaryFile(mode="w+", encoding="utf-8", newline="") as stage:
        prepare_dgt(stage, INTERIM / "dgt_outliers_auditoria.csv")
        for _, fn, delimiter, cols, rows in OTHER_SOURCES:
            csv_verify(PROCESSED / fn, delimiter, cols, rows)
        if args.solo_validar:
            print("OK: salida Pentaho verificada y atípicos auditados; base de datos no modificada")
            return 0
        load_db(stage)
    print("OK: salida Pentaho auditada, cargada y comprobada en el Data Warehouse")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        print(f"ERROR ETL: {exc}", file=sys.stderr)
        sys.exit(1)
