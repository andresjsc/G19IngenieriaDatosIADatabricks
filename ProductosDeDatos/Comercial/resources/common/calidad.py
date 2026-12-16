from pyspark.sql import SparkSession
from pyspark.sql import functions as F


def auditar_calidad_bronce(tabla_completa: str) -> dict:
    """
    Audita nulos, cadenas vacías y espacios en los bordes de todas las columnas
    de negocio en un único escaneo columnar distribuido (apto para tablas de 50+ GB).
    """
    spark = SparkSession.builder.getOrCreate()
    df = spark.table(tabla_completa)
    columnas_negocio = [c for c in df.columns if not c.startswith("_")]

    expresiones = [F.count("*").alias("total_filas")]
    for col in columnas_negocio:
        c = F.col(col).cast("string")
        expresiones.extend([
            F.sum(F.when(c.isNull(), 1).otherwise(0)).alias(f"{col}__nulos"),
            F.sum(F.when(F.trim(c) == "", 1).otherwise(0)).alias(f"{col}__vacios"),
            F.sum(F.when(c != F.trim(c), 1).otherwise(0)).alias(f"{col}__con_espacios_borde"),
        ])

    metricas = df.agg(*expresiones).collect()[0].asDict()

    print(f"📊 Auditoría de: {tabla_completa} | Total filas: {metricas['total_filas']}")
    print("-" * 72)
    print(f"{'Columna':<22} | {'Nulos':>8} | {'Vacíos':>8} | {'Espacios borde':>15}")
    print("-" * 72)
    for col in columnas_negocio:
        print(
            f"{col:<22} | "
            f"{metricas[f'{col}__nulos']:>8} | "
            f"{metricas[f'{col}__vacios']:>8} | "
            f"{metricas[f'{col}__con_espacios_borde']:>15}"
        )

    return metricas