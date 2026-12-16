CREATE TABLE IF NOT EXISTS ${catalogo}.plata.clientes (
     ClienteId STRING NOT NULL COMMENT 'Identificador único de negocio del cliente'
    ,Nombre STRING COMMENT 'Nombre completo normalizado en formato InitCap'
    ,Email STRING COMMENT 'Correo electrónico en minúsculas validado'
    ,Ciudad STRING COMMENT 'Ciudad de residencia normalizada en InitCap'
    ,Segmento STRING COMMENT 'Segmento comercial asignado al cliente'
    ,FechaInicio TIMESTAMP NOT NULL COMMENT 'Inicio de vigencia del registro SCD2'
    ,FechaFin TIMESTAMP COMMENT 'Cierre de vigencia, NULL indica versión actual'
    ,EsActual BOOLEAN NOT NULL COMMENT 'Indicador de versión vigente'
    ,_fecha_ingesta TIMESTAMP NOT NULL COMMENT 'Marca temporal exacta de carga/actualización en Plata'
) USING DELTA
COMMENT 'Dimensión histórica de clientes con control SCD Tipo 2 y auditoría de ingesta';

WITH marca_agua AS (
    SELECT COALESCE(MAX(_fecha_ingesta), TIMESTAMP('1900-01-01 00:00:00')) AS ultima_carga
    FROM ${catalogo}.plata.clientes
),
clientes_limpios AS (
    SELECT UPPER(TRIM(b.cliente_id)) AS ClienteId
        ,INITCAP(TRIM(b.nombre)) AS Nombre
        ,CASE WHEN TRIM(b.email) LIKE '%@%' THEN LOWER(TRIM(b.email)) ELSE NULL END AS Email
        ,INITCAP(TRIM(b.ciudad)) AS Ciudad
        ,INITCAP(TRIM(b.segmento)) AS Segmento
        ,COALESCE(
             TRY_CAST(TRIM(b.fecha_actualizacion) AS TIMESTAMP)
            ,b._fecha_ingesta
            ,current_timestamp()
         ) AS FechaActualizacion
        ,ROW_NUMBER() OVER (
             PARTITION BY UPPER(TRIM(b.cliente_id))
             ORDER BY COALESCE(
                 TRY_CAST(TRIM(b.fecha_actualizacion) AS TIMESTAMP)
                ,b._fecha_ingesta
                ,current_timestamp()
             ) DESC
            ,b._fecha_ingesta DESC
         ) AS rn
    FROM ${catalogo}.bronce.clientes b
    CROSS JOIN marca_agua m
    WHERE b._fecha_ingesta > m.ultima_carga
      AND TRIM(b.cliente_id) IS NOT NULL
      AND TRIM(b.cliente_id) <> ''
),
origen_dedup AS (
    SELECT
         ClienteId
        ,Nombre
        ,Email
        ,Ciudad
        ,Segmento
        ,FechaActualizacion
    FROM clientes_limpios
    WHERE rn = 1
),
fuente_scd2 AS (
    SELECT ClienteId AS merge_key
        ,*
    FROM origen_dedup
    UNION ALL
    SELECT NULL AS merge_key
        ,o.*
    FROM origen_dedup o
    INNER JOIN ${catalogo}.plata.clientes p
        ON o.ClienteId = p.ClienteId
       AND p.EsActual = true
    WHERE NOT (
             o.Nombre <=> p.Nombre
         AND o.Email <=> p.Email
         AND o.Ciudad <=> p.Ciudad
         AND o.Segmento <=> p.Segmento
    )
)
MERGE INTO ${catalogo}.plata.clientes AS destino
USING fuente_scd2 AS fuente
   ON destino.ClienteId = fuente.merge_key
  AND destino.EsActual = true
WHEN MATCHED AND NOT (
         fuente.Nombre <=> destino.Nombre
     AND fuente.Email <=> destino.Email
     AND fuente.Ciudad <=> destino.Ciudad
     AND fuente.Segmento <=> destino.Segmento
) THEN
UPDATE SET
     destino.FechaFin = fuente.FechaActualizacion
    ,destino.EsActual = false
    ,destino._fecha_ingesta = current_timestamp()
WHEN NOT MATCHED THEN
INSERT (
     ClienteId
    ,Nombre
    ,Email
    ,Ciudad
    ,Segmento
    ,FechaInicio
    ,FechaFin
    ,EsActual
    ,_fecha_ingesta
) VALUES (
     fuente.ClienteId
    ,fuente.Nombre
    ,fuente.Email
    ,fuente.Ciudad
    ,fuente.Segmento
    ,fuente.FechaActualizacion
    ,NULL
    ,true
    ,current_timestamp()
);