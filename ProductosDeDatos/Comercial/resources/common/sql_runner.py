import os
import json
from pyspark.sql import SparkSession


def ejecutar_archivo_sql(nombre_archivo: str, parametros: dict) -> list:
    """
    Lee un script .sql (o .sql.dbquery.ipynb creado desde el editor SQL de Databricks)
    en resources/sql/, sustituye los parámetros (${catalogo}, ${volumen}) y ejecuta en Spark.
    """
    spark = SparkSession.builder.getOrCreate()
    ruta_base = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "sql"))
    ruta_sql = os.path.join(ruta_base, nombre_archivo)

    if os.path.exists(ruta_sql):
        with open(ruta_sql, "r", encoding="utf-8") as f:
            contenido = f.read()
    elif os.path.exists(ruta_sql + ".dbquery.ipynb"):
        with open(ruta_sql + ".dbquery.ipynb", "r", encoding="utf-8") as f:
            nb = json.load(f)
        contenido = "\n".join(
            "".join(celda.get("source", []))
            for celda in nb.get("cells", [])
            if celda.get("cell_type") == "code"
        )
    else:
        raise FileNotFoundError(f"No se encontró {ruta_sql} ni {ruta_sql}.dbquery.ipynb")

    for clave, valor in parametros.items():
        contenido = contenido.replace(f"${{{clave}}}", str(valor))

    sentencias = [s.strip() for s in contenido.split(";") if s.strip()]
    resultados = []
    for sql in sentencias:
        resultados.append(spark.sql(sql))

    return resultados