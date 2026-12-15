# Producto de Datos 2: Telemetría IoT (Real-Time Streaming Pipeline)

Pipeline de procesamiento continuo en **Databricks** (Structured Streaming + Unity Catalog + Delta Lake) que ingesta lecturas de sensores de temperatura y humedad ante la llegada de nuevos archivos al volumen, aplicando limpieza, deduplicación idempotente y analítica con funciones de ventana.

---

## Arquitectura y Flujo de Datos

1. **Landing (`telemetria.landing.eventos`):** Llegada de micro-lotes CSV (`lecturas_001.csv` ... `lecturas_010.csv`) de sensores IoT (`sensor-01` a `sensor-04`).
2. **Bronce (`telemetria.bronce.lecturas`):** Ingesta con `spark.readStream` usando esquema explícito (`StructType`), columnas de auditoría (`_archivo`, `_fecha_ingesta`), checkpoint en `telemetria.bronce.checkpoints` y `trigger(availableNow=True)`.
3. **Plata (`telemetria.plata.lecturas`):** Stream sobre tabla Bronce con `foreachBatch` + `MERGE` idempotente por `LecturaId`, normalización de texto/tipos, filtrado de lecturas fuera de rango (-40°C a 80°C) y clasificación de `EstadoTermico` (`Alerta` si (> 30°C), `Normal` en caso contrario).
4. **Oro (`telemetria.oro`):** Tablas analíticas recalculadas en cada ejecución:
   * `ultima_lectura_dispositivo`: Último estado por sensor (`ROW_NUMBER()` + `QUALIFY`).
   * `tendencia_lecturas`: Variación térmica y media móvil de 4 lecturas (`LAG`, `ROWS BETWEEN 3 PRECEDING AND CURRENT ROW`).
   * `resumen_10_minutos`: Agregación por sensor y ventana tumbling de 10 minutos (`window(FechaLectura, '10 minutes')`).

---

## Estructura del Proyecto

```text
Telemetria/
├── README.md
└── resources/
    ├── common/      # Utilidades de streaming, validaciones y constantes
    ├── notebook/    # Cuadernos de ingesta, transformación, oro y reinicio
    └── sql/         # Definiciones DDL en PascalCase con COMMENT por columna