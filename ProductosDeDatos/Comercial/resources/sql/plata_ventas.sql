CREATE TABLE IF NOT EXISTS ${catalogo}.plata.ventas (
     VentaId STRING NOT NULL COMMENT 'Identificador único de la transacción de venta'
    ,FechaVenta TIMESTAMP NOT NULL COMMENT 'Fecha y hora exacta de la venta'
    ,ClienteId STRING NOT NULL COMMENT 'Identificador del cliente validado contra plata.clientes'
    ,ProductoId STRING NOT NULL COMMENT 'Identificador del producto validado contra plata.productos'
    ,Cantidad INT NOT NULL COMMENT 'Unidades vendidas (estrictamente mayores a cero)'
    ,PrecioUnitario DECIMAL(12,2) NOT NULL COMMENT 'Precio histórico vigente del producto al momento de la venta'
    ,Monto DECIMAL(18,2) NOT NULL COMMENT 'Importe total calculado (Cantidad * PrecioUnitario)'
    ,_fecha_ingesta TIMESTAMP NOT NULL COMMENT 'Marca temporal exacta de carga en Plata'
) USING DELTA
COMMENT 'Tabla de hechos limpia de ventas con integridad referencial y precios históricos SCD2';

WITH marca_agua AS (
    SELECT COALESCE(MAX(_fecha_ingesta), TIMESTAMP('1900-01-01 00:00:00')) AS ultima_carga
    FROM ${catalogo}.plata.ventas
),
ventas_dedup AS (
    SELECT
         UPPER(TRIM(b.venta_id)) AS VentaId
        ,CAST(TRIM(b.fecha_venta) AS TIMESTAMP) AS FechaVenta
        ,UPPER(TRIM(b.cliente_id)) AS ClienteId
        ,UPPER(TRIM(b.producto_id)) AS ProductoId
        ,TRY_CAST(TRIM(b.cantidad) AS INT) AS Cantidad
        ,ROW_NUMBER() OVER (
            PARTITION BY UPPER(TRIM(b.venta_id))
            ORDER BY b._fecha_ingesta ASC
        ) AS rn
    FROM ${catalogo}.bronce.ventas b
    CROSS JOIN marca_agua m
    WHERE b._fecha_ingesta > m.ultima_carga
      AND TRIM(b.venta_id) IS NOT NULL
      AND TRIM(b.venta_id) <> ''
      AND TRY_CAST(TRIM(b.cantidad) AS INT) > 0
),
ventas_enriquecidas AS (
    SELECT v.VentaId
        ,v.FechaVenta
        ,v.ClienteId
        ,v.ProductoId
        ,v.Cantidad
        ,p.Precio AS PrecioUnitario
        ,CAST(v.Cantidad * p.Precio AS DECIMAL(18,2)) AS Monto
    FROM ventas_dedup v
    INNER JOIN ${catalogo}.plata.clientes c ON v.ClienteId = c.ClienteId
    AND c.FechaInicio <= v.FechaVenta
    AND (c.FechaFin IS NULL OR v.FechaVenta < c.FechaFin)
    INNER JOIN ${catalogo}.plata.productos p ON v.ProductoId = p.ProductoId
    AND p.FechaInicio <= v.FechaVenta
    AND (p.FechaFin IS NULL OR v.FechaVenta < p.FechaFin)
    WHERE v.rn = 1
)
MERGE INTO ${catalogo}.plata.ventas AS destino
USING ventas_enriquecidas AS fuente
ON destino.VentaId = fuente.VentaId
WHEN NOT MATCHED THEN INSERT (
     VentaId
    ,FechaVenta
    ,ClienteId
    ,ProductoId
    ,Cantidad
    ,PrecioUnitario
    ,Monto
    ,_fecha_ingesta
) VALUES (
     fuente.VentaId
    ,fuente.FechaVenta
    ,fuente.ClienteId
    ,fuente.ProductoId
    ,fuente.Cantidad
    ,fuente.PrecioUnitario
    ,fuente.Monto
    ,current_timestamp()
);