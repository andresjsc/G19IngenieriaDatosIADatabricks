CREATE OR REPLACE TABLE ${catalogo}.oro.ventas_por_cliente AS
SELECT c.ClienteId
    ,c.Nombre AS NombreCliente
    ,c.Ciudad
    ,c.Segmento
    ,COUNT(DISTINCT v.VentaId) AS TotalOrdenes
    ,SUM(v.Cantidad) AS TotalUnidades
    ,CAST(SUM(v.Monto) AS DECIMAL(18,2)) AS MontoTotal
    ,CAST(AVG(v.Monto) AS DECIMAL(18,2)) AS TicketPromedio
    ,MAX(v.FechaVenta) AS UltimaCompra
    ,current_timestamp() AS _fecha_calculo
FROM ${catalogo}.plata.ventas v
INNER JOIN ${catalogo}.plata.clientes c ON v.ClienteId = c.ClienteId AND c.EsActual = true
GROUP BY c.ClienteId,c.Nombre,c.Ciudad,c.Segmento;

CREATE OR REPLACE TABLE ${catalogo}.oro.ventas_por_producto AS
SELECT p.ProductoId
    ,p.Nombre AS NombreProducto
    ,p.Categoria
    ,COALESCE(p.Marca, 'Sin Marca') AS Marca
    ,p.Precio AS PrecioActual
    ,COUNT(DISTINCT v.VentaId) AS TotalOrdenes
    ,SUM(v.Cantidad) AS TotalUnidades
    ,CAST(SUM(v.Monto) AS DECIMAL(18,2)) AS IngresoTotal
    ,current_timestamp() AS _fecha_calculo
FROM ${catalogo}.plata.ventas v
INNER JOIN ${catalogo}.plata.productos p ON v.ProductoId = p.ProductoId AND p.EsActual = true
GROUP BY  p.ProductoId,p.Nombre,p.Categoria,COALESCE(p.Marca, 'Sin Marca'),p.Precio;

CREATE OR REPLACE TABLE ${catalogo}.oro.ventas_mensuales AS
SELECT DATE_TRUNC('MONTH', v.FechaVenta) AS Mes
    ,c.Segmento
    ,p.Categoria
    ,COUNT(DISTINCT v.VentaId) AS TotalOrdenes
    ,SUM(v.Cantidad) AS TotalUnidades
    ,CAST(SUM(v.Monto) AS DECIMAL(18,2)) AS IngresoMensual
    ,current_timestamp() AS _fecha_calculo
FROM ${catalogo}.plata.ventas v
INNER JOIN ${catalogo}.plata.clientes c ON v.ClienteId = c.ClienteId AND c.EsActual = true
INNER JOIN ${catalogo}.plata.productos p ON v.ProductoId = p.ProductoId AND p.EsActual = true
GROUP BY DATE_TRUNC('MONTH', v.FechaVenta),c.Segmento,p.Categoria;