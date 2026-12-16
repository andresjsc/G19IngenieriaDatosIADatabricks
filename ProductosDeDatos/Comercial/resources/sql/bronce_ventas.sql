CREATE TABLE IF NOT EXISTS ${catalogo}.bronce.ventas (
     _archivo STRING COMMENT 'Nombre del archivo CSV de origen'
    ,_fecha_ingesta TIMESTAMP COMMENT 'Marca temporal exacta de ingesta en Bronce'
) USING DELTA
COMMENT 'Capa Bronce: datos crudos de ventas con auditoría de ingesta';

COPY INTO ${catalogo}.bronce.ventas
FROM (
    SELECT
         *
        ,_metadata.file_name AS _archivo
        ,current_timestamp() AS _fecha_ingesta
    FROM '/Volumes/${catalogo}/${volumen}/archivos/ventas/'
)
FILEFORMAT = CSV
FORMAT_OPTIONS (
     'header' = 'true'
    ,'mergeSchema' = 'true'
)
COPY_OPTIONS (
     'mergeSchema' = 'true'
);