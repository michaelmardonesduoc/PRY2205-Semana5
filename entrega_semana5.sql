--CASO !: Listado de Clientes
SELECT
    TO_CHAR (
        c.numrun,
        'FM999G999G990',
        'NLS_NUMERIC_CHARACTERS='',.'''
    ) || '-' || c.dvrun AS "RUT Cliente",
    INITCAP (c.pnombre) || ' ' || INITCAP (c.appaterno) AS "Nombre Cliente",
    UPPER(po.nombre_prof_ofic) AS "Profesion Cliene",
    TO_CHAR (fecha_inscripcion, 'DD-MM-YYYY') AS "Fecha de Inscripcion",
    c.direccion AS "Direccion Cliente"
FROM
    cliente c
    JOIN profesion_oficio po ON c.cod_prof_ofic = po.cod_prof_ofic
WHERE
    c.cod_tipo_cliente = 10
    AND (
        po.nombre_prof_ofic = 'Contador'
        OR po.nombre_prof_ofic = 'Vendedor'
    )
    AND EXTRACT(YEAR FROM c.fecha_inscripcion
    ) > (
        SELECT
            ROUND( AVG(EXTRACT(YEAR FROM fecha_inscripcion)))
        FROM
            cliente
    )
ORDER BY c.numrun ASC;

--CASO 2: Aumento de credito
--se crea una nueva tabla clientes_cupos_compra
CREATE TABLE clientes_cupos_compra AS
SELECT
    TO_CHAR(
        c.numrun,
        'FM999G999G990',
        'NLS_NUMERIC_CHARACTERS='',.'''
    ) || '-' || UPPER(c.dvrun) AS "RUT_CLIENTE",
    EXTRACT(YEAR FROM SYSDATE) - EXTRACT( YEAR FROM c.fecha_nacimiento) AS "EDAD",
    TO_CHAR(
        tjc.cupo_disp_compra,
        'FM999G999G990',
        'NLS_NUMERIC_CHARACTERS='',.'''
    ) AS "CUPO_DISPONIBLE_COMPRA",
    tc.nombre_tipo_cliente AS "TIPO_CLIENTE"
FROM
    cliente c
    JOIN tarjeta_cliente tjc ON c.numrun = tjc.numrun
    JOIN tipo_cliente tc ON c.cod_tipo_cliente = tc.cod_tipo_cliente
WHERE
    tjc.cupo_disp_compra >= (
        SELECT
            MAX(cupo_disp_compra)
        FROM
            tarjeta_cliente
        WHERE
            EXTRACT(
                YEAR FROM fecha_solic_tarjeta
            ) = (
                EXTRACT(YEAR FROM SYSDATE) -1
            )
    )
ORDER BY EDAD ASC;

--Consulta la tabla creada
SELECT * FROM clientes_cupos_compra;