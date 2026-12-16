CREATE TABLE IF NOT EXISTS ${catalogo}.bronce.clientes (
     cliente_id STRING COMMENT 'Identificador crudo del cliente'
    ,nombre STRING COMMENT 'Nombre crudo del cliente'
    ,email STRING COMMENT 'Correo electrónico crudo'
    ,ciudad STRING COMMENT 'Ciudad cruda'
    ,segmento STRING COMMENT 'Segmento crudo'
    ,fecha_actualizacion STRING COMMENT 'Fecha de actualización cruda'
    ,_archivo STRING COMMENT 'Nombre del archivo CSV de origen'
    ,_fecha_ingesta TIMESTAMP COMMENT 'Marca temporal exacta de ingesta en Bronce'
) USING DELTA
COMMENT 'Capa Bronce: datos crudos de clientes con auditoría de ingesta';

COPY INTO ${catalogo}.bronce.clientes
FROM (
    SELECT
         cliente_id
        ,nombre
        ,email
        ,ciudad
        ,segmento
        ,fecha_actualizacion
        ,_metadata.file_name AS _archivo
        ,current_timestamp() AS _fecha_ingesta
    FROM '/Volumes/${catalogo}/${volumen}/archivos/clientes/'
)
FILEFORMAT = CSV
FORMAT_OPTIONS ('header' = 'true');