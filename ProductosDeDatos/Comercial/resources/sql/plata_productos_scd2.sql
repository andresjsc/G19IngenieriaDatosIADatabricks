CREATE TABLE IF NOT EXISTS ${catalogo}.plata.productos (
     ProductoId STRING NOT NULL COMMENT 'Identificador único de negocio del producto'
    ,Nombre STRING COMMENT 'Nombre del producto normalizado en InitCap'
    ,Categoria STRING COMMENT 'Categoría comercial normalizada en InitCap'
    ,Precio DECIMAL(12,2) NOT NULL COMMENT 'Precio unitario vigente del producto'
    ,Marca STRING COMMENT 'Marca comercial del producto (evolución de esquema desde día 6)'
    ,FechaInicio TIMESTAMP NOT NULL COMMENT 'Inicio de vigencia del registro SCD2'
    ,FechaFin TIMESTAMP COMMENT 'Cierre de vigencia, NULL indica versión actual'
    ,EsActual BOOLEAN NOT NULL COMMENT 'Indicador de versión vigente'
    ,_fecha_ingesta TIMESTAMP NOT NULL COMMENT 'Marca temporal exacta de carga/actualización en Plata'
) USING DELTA
COMMENT 'Dimensión histórica de productos con control SCD Tipo 2 y evolución de marca';

WITH marca_agua AS (
    SELECT COALESCE(MAX(_fecha_ingesta), TIMESTAMP('1900-01-01 00:00:00')) AS ultima_carga
    FROM ${catalogo}.plata.productos
),
productos_limpios AS (
    SELECT
         UPPER(TRIM(b.producto_id)) AS ProductoId
        ,INITCAP(TRIM(b.nombre)) AS Nombre
        ,INITCAP(TRIM(b.categoria)) AS Categoria
        ,TRY_CAST(TRIM(b.precio) AS DECIMAL(12,2)) AS Precio
        ,${expr_marca} AS Marca
        ,CAST(TRIM(b.fecha_actualizacion) AS TIMESTAMP) AS FechaActualizacion
        ,ROW_NUMBER() OVER (
            PARTITION BY UPPER(TRIM(b.producto_id))
            ORDER BY CAST(TRIM(b.fecha_actualizacion) AS TIMESTAMP) DESC, b._fecha_ingesta DESC
        ) AS rn
    FROM ${catalogo}.bronce.productos b
    CROSS JOIN marca_agua m
    WHERE b._fecha_ingesta > m.ultima_carga
      AND TRIM(b.producto_id) IS NOT NULL
      AND TRIM(b.producto_id) <> ''
      AND TRY_CAST(TRIM(b.precio) AS DECIMAL(12,2)) > 0
),
origen_dedup AS (
    SELECT
         ProductoId
        ,Nombre
        ,Categoria
        ,Precio
        ,Marca
        ,FechaActualizacion
    FROM productos_limpios
    WHERE rn = 1
),
fuente_scd2 AS (
    SELECT ProductoId AS merge_key, * FROM origen_dedup
    UNION ALL
    SELECT NULL AS merge_key, o.*
    FROM origen_dedup o
    INNER JOIN ${catalogo}.plata.productos p ON o.ProductoId = p.ProductoId AND p.EsActual = true
    WHERE NOT (o.Nombre <=> p.Nombre
        AND o.Categoria <=> p.Categoria
        AND o.Precio <=> p.Precio
        AND o.Marca <=> p.Marca
    )
)
MERGE INTO ${catalogo}.plata.productos AS destino
USING fuente_scd2 AS fuente
ON destino.ProductoId = fuente.merge_key AND destino.EsActual = true
WHEN MATCHED AND NOT (
    fuente.Nombre <=> destino.Nombre
    AND fuente.Categoria <=> destino.Categoria
    AND fuente.Precio <=> destino.Precio
    AND fuente.Marca <=> destino.Marca
) THEN UPDATE SET
     destino.FechaFin = fuente.FechaActualizacion
    ,destino.EsActual = false
    ,destino._fecha_ingesta = current_timestamp()
WHEN NOT MATCHED THEN INSERT (
     ProductoId
    ,Nombre
    ,Categoria
    ,Precio
    ,Marca
    ,FechaInicio
    ,FechaFin
    ,EsActual
    ,_fecha_ingesta
) VALUES (
     fuente.ProductoId
    ,fuente.Nombre
    ,fuente.Categoria
    ,fuente.Precio
    ,fuente.Marca
    ,fuente.FechaActualizacion
    ,NULL
    ,true
    ,current_timestamp()
);