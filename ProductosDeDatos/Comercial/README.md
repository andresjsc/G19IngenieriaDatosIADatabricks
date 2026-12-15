# Producto de Datos 1: Comercial (Batch Medallion Pipeline)

Pipeline de ingeniería de datos en **Databricks** (Unity Catalog + Delta Lake + Serverless Compute) que ingesta, limpia, historiza (SCD Tipo 2) y modela información comercial de clientes, productos y ventas mediante una arquitectura Medallón de tres capas (`bronce` → `plata` → `oro`).

---

## Arquitectura y Flujo de Datos

1. **Landing (`comercial.landing.archivos`):** Recepción diaria de archivos CSV (`clientes_AAAAMMDD.csv`, `productos_AAAAMMDD.csv`, `ventas_AAAAMMDD.csv`).
2. **Bronce (`comercial.bronce`):** Ingesta incremental e idempotente con `COPY INTO`, auditoría de origen (`_archivo`, `_fecha_ingesta`) y *Schema Evolution* (`mergeSchema`) para incorporar la columna `marca` a partir del día 6.
3. **Plata (`comercial.plata`):**
   * `clientes` y `productos`: Limpieza estricta (`trim`, `initcap`, validaciones de negocio), deduplicación por marca temporal más reciente y control histórico **SCD Tipo 2** mediante `MERGE` (patrón de fuente duplicada y comparación *null-safe* `<=>`).
   * `ventas`: Cruce temporal contra la versión vigente de cliente y producto en la fecha exacta de la transacción (`FechaInicio <= fecha_venta < FechaFin`) e inserción idempotente con `MERGE`.
4. **Oro (`comercial.oro`):** Tablas analíticas recalculadas (`CREATE OR REPLACE TABLE`) con funciones de ventana (`SUM() OVER`, `DENSE_RANK()`, `ROW_NUMBER()`):
   * `ventas_diarias`
   * `ventas_por_ciudad`
   * `ranking_productos`
   * `clientes_top`

---

## Estructura del Proyecto

```text
Comercial/
├── README.md
└── resources/
    ├── common/      # Utilidades compartidas (widgets, limpieza, control de marcas de agua)
    ├── notebook/    # Cuadernos de orquestación por capa y reinicio controlado
    └── sql/         # Consultas DDL/DML desacopladas (esquemas PascalCase + COMMENT)