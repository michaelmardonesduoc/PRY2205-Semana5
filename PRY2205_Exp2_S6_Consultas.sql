/* ============================================================
   PRY2205 - Consulta de Bases de Datos - Semana 6
   Actividad sumativa: Insertando, eliminando y manipulando datos
   Empresa: BANK OF BONK (tarjetas BCARD)
   ============================================================ */


/* ------------------------------------------------------------
   CASO 1 - Reportería de Clientes
   Tablas: cliente, tipo_cliente, tarjeta_cliente,
           transaccion_tarjeta_cliente, tipo_transaccion_tarjeta
   - Tarjetas con actividad durante el año calendario anterior
   - Deben cumplir, resuelto con un operador SET (INTERSECT):
       a) alcanzar el mínimo de transacciones (variable de sustitución)
       b) tener al menos un Avance o Súper Avance en Efectivo
   - Clasificación de zona según la región del cliente
   - Año anterior obtenido dinámicamente con SYSDATE
   - Orden: transacciones desc, zona asc, nombre asc
   - Variable de sustitución: CANTIDAD_MINIMA_TRANSACCIONES
   ------------------------------------------------------------ */

SELECT
    INITCAP(c.pnombre) || ' ' || INITCAP(c.appaterno) || ' ' || INITCAP(c.apmaterno)           AS "Nombre Cliente",
    TO_CHAR(c.numrun, 'FM999G999G990', 'NLS_NUMERIC_CHARACTERS='',.''') || '-' || UPPER(c.dvrun)  AS "RUT Cliente",
    UPPER(TO_CHAR(c.fecha_inscripcion, 'MON-YYYY', 'NLS_DATE_LANGUAGE=SPANISH'))                 AS "Fecha Inscripción",
    CASE
        WHEN c.cod_region IN (1,2,3,4,15)    THEN 'Zona Norte'
        WHEN c.cod_region IN (5,6,7,8,13,16) THEN 'Zona Centro'
        WHEN c.cod_region IN (9,10,11,12,14) THEN 'Zona Sur'
        ELSE 'Sin Clasificar'
    END                                                                                         AS "Zona cliente",
    tc.nombre_tipo_cliente                                                                      AS "Tipo cliente",
    COUNT(tt.nro_transaccion)                                                                   AS "Transacciones",
    ta.nro_tarjeta                                                                              AS "Número tarjeta",
    TO_CHAR(ta.cupo_compra, 'FM$999G999G990', 'NLS_NUMERIC_CHARACTERS='',.''')                   AS "Cupo compra",
    TO_CHAR(ta.cupo_disp_compra, 'FM$999G999G990', 'NLS_NUMERIC_CHARACTERS='',.''')              AS "Cupo disponible",
    CASE WHEN ta.cupo_compra = 0 THEN 0
         ELSE ROUND(ta.cupo_disp_compra / ta.cupo_compra * 100)
    END                                                                                         AS "Disponibilidad %"
FROM cliente c
JOIN tipo_cliente tc                 ON tc.cod_tipo_cliente = c.cod_tipo_cliente
JOIN tarjeta_cliente ta              ON ta.numrun = c.numrun
JOIN transaccion_tarjeta_cliente tt  ON tt.nro_tarjeta = ta.nro_tarjeta
     AND EXTRACT(YEAR FROM tt.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
WHERE ta.nro_tarjeta IN (
        -- Tarjetas con el mínimo de transacciones en el año anterior
        SELECT nro_tarjeta
        FROM transaccion_tarjeta_cliente
        WHERE EXTRACT(YEAR FROM fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
        GROUP BY nro_tarjeta
        HAVING COUNT(*) >= &CANTIDAD_MINIMA_TRANSACCIONES
        INTERSECT
        -- Tarjetas con al menos un Avance o Súper Avance en el año anterior
        SELECT nro_tarjeta
        FROM transaccion_tarjeta_cliente
        WHERE EXTRACT(YEAR FROM fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
          AND cod_tptran_tarjeta IN (
                SELECT cod_tptran_tarjeta
                FROM tipo_transaccion_tarjeta
                WHERE nombre_tptran_tarjeta IN ('Avance en Efectivo', 'Súper Avance en Efectivo')
          )
)
GROUP BY c.numrun, c.dvrun, c.pnombre, c.appaterno, c.apmaterno, c.fecha_inscripcion,
         c.cod_region, tc.nombre_tipo_cliente, ta.nro_tarjeta, ta.cupo_compra, ta.cupo_disp_compra
ORDER BY "Transacciones" DESC, "Zona cliente" ASC, "Nombre Cliente" ASC;


/* ------------------------------------------------------------
   CASO 2 - Resumen de Compra
   Tablas: cliente, tarjeta_cliente, transaccion_tarjeta_cliente
   - Clientes inscritos en los 10 años anteriores (sin el año actual)
     que tengan al menos una tarjeta BCARD
   - Acumula las transacciones del año anterior (todas sus tarjetas)
   - Categoriza al cliente según el monto acumulado
   - Almacena el resultado en RESUMEN_COMPRA_AVANCE_PUNTOS (DML)
   - Períodos obtenidos dinámicamente con SYSDATE
   ------------------------------------------------------------ */

-- Limpio la tabla antes de poblarla (permite re-ejecutar el proceso)
DELETE FROM resumen_compra_avance_puntos;

INSERT INTO resumen_compra_avance_puntos (run_cliente, nombre_cliente, monto_compras_avances, categorizacion_cliente, puntos)
SELECT
    TO_CHAR(c.numrun, 'FM999G999G990', 'NLS_NUMERIC_CHARACTERS='',.''') || '-' || LOWER(c.dvrun),
    INITCAP(c.pnombre) || ' ' || INITCAP(c.snombre) || ' ' || INITCAP(c.appaterno) || ' ' || INITCAP(c.apmaterno),
    TO_CHAR(NVL(SUM(tt.monto_total_transaccion), 0), 'FM$999G999G990', 'NLS_NUMERIC_CHARACTERS='',.'''),
    CASE
        WHEN NVL(SUM(tt.monto_total_transaccion), 0) <= 99999    THEN 'SIN CATEGORIA'
        WHEN NVL(SUM(tt.monto_total_transaccion), 0) <= 1000000  THEN 'BRONCE'
        WHEN NVL(SUM(tt.monto_total_transaccion), 0) <= 4000000  THEN 'PLATA'
        WHEN NVL(SUM(tt.monto_total_transaccion), 0) <= 8000000  THEN 'SILVER'
        WHEN NVL(SUM(tt.monto_total_transaccion), 0) <= 15000000 THEN 'GOLD'
        ELSE 'PLATINUM'
    END,
    0
FROM cliente c
JOIN tarjeta_cliente ta ON ta.numrun = c.numrun
LEFT JOIN transaccion_tarjeta_cliente tt
       ON tt.nro_tarjeta = ta.nro_tarjeta
      AND EXTRACT(YEAR FROM tt.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
WHERE EXTRACT(YEAR FROM c.fecha_inscripcion) BETWEEN EXTRACT(YEAR FROM SYSDATE) - 10 AND EXTRACT(YEAR FROM SYSDATE) - 1
GROUP BY c.numrun, c.dvrun, c.pnombre, c.snombre, c.appaterno, c.apmaterno;

COMMIT;

-- Verificación del resumen, ordenado por nombre de cliente
SELECT * FROM resumen_compra_avance_puntos ORDER BY nombre_cliente ASC;


/* ------------------------------------------------------------
   CASO 3 - Cálculo de Puntos
   Tabla: resumen_compra_avance_puntos (actualización DML)
   - Actualiza los puntos solo de los clientes que:
       a) tengan categoría distinta de SIN CATEGORIA
       b) posean al menos una tarjeta con cupo de compra >= 1.000.000
          (resuelto con subconsulta en el WHERE)
   - Puntos = 250 por cada 10.000 de transacciones del año anterior,
     calculado con una subconsulta correlacionada en el SET
   - Los que no cumplen conservan sus 0 puntos
   ------------------------------------------------------------ */

UPDATE resumen_compra_avance_puntos r
SET puntos = (
        -- Subconsulta correlacionada: puntos según el monto del año anterior
        SELECT ROUND(NVL(SUM(tt.monto_total_transaccion), 0) / 10000 * 250)
        FROM cliente c
        JOIN tarjeta_cliente ta             ON ta.numrun = c.numrun
        JOIN transaccion_tarjeta_cliente tt ON tt.nro_tarjeta = ta.nro_tarjeta
             AND EXTRACT(YEAR FROM tt.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
        WHERE TO_CHAR(c.numrun, 'FM999G999G990', 'NLS_NUMERIC_CHARACTERS='',.''') || '-' || LOWER(c.dvrun) = r.run_cliente
)
WHERE r.categorizacion_cliente <> 'SIN CATEGORIA'
  AND r.run_cliente IN (
        -- Subconsulta en WHERE: clientes con al menos una tarjeta de cupo de compra >= 1.000.000
        SELECT TO_CHAR(c.numrun, 'FM999G999G990', 'NLS_NUMERIC_CHARACTERS='',.''') || '-' || LOWER(c.dvrun)
        FROM cliente c
        JOIN tarjeta_cliente ta ON ta.numrun = c.numrun
        WHERE ta.cupo_compra >= 1000000
  );

COMMIT;

-- Verificación de los puntos actualizados, ordenado por nombre de cliente
SELECT * FROM resumen_compra_avance_puntos ORDER BY nombre_cliente ASC;
