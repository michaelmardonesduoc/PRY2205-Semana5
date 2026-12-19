/* =====================================================================
   EVALUACION FINAL TRANSVERSAL  -  PRY2205 Consulta de Bases de Datos
   Contexto: PANGOPLIN (Retail)                        Semana 9
   ---------------------------------------------------------------------
   Alumno : Michael

   ===================================================================== */


/* =====================================================================
   BLOQUE 0  ---  Conectado como: SYSTEM (XE local, PDB XEPDB1)
   CASO 1 - Estrategia de seguridad: usuarios, privilegios y roles
   ===================================================================== */

-- 0.1  USUARIOS  (contrasena 12+ car., >=1 minuscula, >=2 mayusculas,
--      >=2 numeros, sin el nombre de la cuenta; TABLESPACE USERS,
--      cuota 10M, TEMPORAL TEMP)
CREATE USER PRY2205_EFT     IDENTIFIED BY "Retail.Pango.2024.AA"
   DEFAULT TABLESPACE USERS  TEMPORARY TABLESPACE TEMP  QUOTA 10M ON USERS;

CREATE USER PRY2205_EFT_DES IDENTIFIED BY "Retail.Pango.2024.BB"
   DEFAULT TABLESPACE USERS  TEMPORARY TABLESPACE TEMP  QUOTA 10M ON USERS;

CREATE USER PRY2205_EFT_CON IDENTIFIED BY "Retail.Pango.2024.CC"
   DEFAULT TABLESPACE USERS  TEMPORARY TABLESPACE TEMP  QUOTA 10M ON USERS;

-- 0.2  Conexion para los tres
GRANT CREATE SESSION TO PRY2205_EFT;
GRANT CREATE SESSION TO PRY2205_EFT_DES;
GRANT CREATE SESSION TO PRY2205_EFT_CON;

-- 0.3  Privilegios de SISTEMA por perfil (principio de menor privilegio)
--      EFT = DUENO: crea tablas, indices, vistas, secuencias y sinonimos
GRANT CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE SYNONYM, CREATE PUBLIC SYNONYM, DROP PUBLIC SYNONYM
   TO PRY2205_EFT;

--      EFT_DES = DESARROLLADOR: crea secuencias, disparadores y tablas
GRANT CREATE SEQUENCE, CREATE TRIGGER, CREATE TABLE
   TO PRY2205_EFT_DES;

--      EFT_CON = CONSULTOR: solo se conecta y consulta via sinonimos/roles
--      (no requiere privilegios de creacion)

-- 0.4  ROLES de acceso a datos (conjuntos de privilegios relacionados)
CREATE ROLE PRY2205_ROL_D;   -- se asigna a EFT_DES (construye el informe)
CREATE ROLE PRY2205_ROL_C;   -- se asigna a EFT_CON (consulta informes)

GRANT PRY2205_ROL_D TO PRY2205_EFT_DES;
GRANT PRY2205_ROL_C TO PRY2205_EFT_CON;


/* =====================================================================
   BLOQUE 1  ---  Conectado como: PRY2205_EFT
   Sinonimos (publicos y privados) + permisos a los roles
   ===================================================================== */

-- 1.1  SINONIMOS PUBLICOS (para que EFT_DES y EFT_CON accedan sin el
--      nombre real ni el esquema del dueno)
CREATE PUBLIC SYNONYM PUB_CLIENTE                     FOR PRY2205_EFT.CLIENTE;
CREATE PUBLIC SYNONYM PUB_TARJETA_CLIENTE             FOR PRY2205_EFT.TARJETA_CLIENTE;
CREATE PUBLIC SYNONYM PUB_CUOTA_TRANSAC_TARJETA_CLIENTE FOR PRY2205_EFT.CUOTA_TRANSAC_TARJETA_CLIENTE;
CREATE PUBLIC SYNONYM PUB_PAGO_MENSUAL_TARJETA_CLIENTE  FOR PRY2205_EFT.PAGO_MENSUAL_TARJETA_CLIENTE;
CREATE PUBLIC SYNONYM PUB_COBRO_MENSUAL_TARJETA       FOR PRY2205_EFT.COBRO_MENSUAL_TARJETA;

-- 1.2  SINONIMOS PRIVADOS
--      Solo los usa EFT para construir la vista del CASO 3 (acceso local).
CREATE SYNONYM PRV_CLIENTE          FOR PRY2205_EFT.CLIENTE;
CREATE SYNONYM PRV_TIPO_CLIENTE     FOR PRY2205_EFT.TIPO_CLIENTE;
CREATE SYNONYM PRV_PROFESION_OFICIO FOR PRY2205_EFT.PROFESION_OFICIO;
CREATE SYNONYM PRV_COMUNA           FOR PRY2205_EFT.COMUNA;
CREATE SYNONYM PRV_REGION           FOR PRY2205_EFT.REGION;
CREATE SYNONYM PRV_TARJETA_CLIENTE  FOR PRY2205_EFT.TARJETA_CLIENTE;

-- 1.3  Contenido del ROL_D (perfil DESARROLLADOR / EFT_DES)
--      Menor privilegio: SOLO las tablas necesarias para el CASO 2.
GRANT SELECT ON CLIENTE                        TO PRY2205_ROL_D;
GRANT SELECT ON TARJETA_CLIENTE                TO PRY2205_ROL_D;
GRANT SELECT ON CUOTA_TRANSAC_TARJETA_CLIENTE  TO PRY2205_ROL_D;
GRANT SELECT ON PAGO_MENSUAL_TARJETA_CLIENTE   TO PRY2205_ROL_D;
GRANT SELECT, INSERT ON COBRO_MENSUAL_TARJETA  TO PRY2205_ROL_D;   -- construye y almacena el informe

-- 1.4  Contenido del ROL_C (perfil CONSULTOR / EFT_CON)
--      Solo lectura de los informes. (La vista se agrega en el BLOQUE 3.)
GRANT SELECT ON COBRO_MENSUAL_TARJETA          TO PRY2205_ROL_C;


/* =====================================================================
   BLOQUE 2  ---  Conectado como: PRY2205_EFT_DES
   CASO 2 - Informe de Cobro Mensual
   ===================================================================== */

SET DEFINE ON
DEFINE PERIODO_PROCESO = 202403
INSERT INTO PUB_COBRO_MENSUAL_TARJETA
      (fecha_proceso, nro_tarjeta, run_cliente, nombre_cliente,
       cupo_total_asignado, cupo_disponible_antes_pago, valor_pago_mes,
       saldo_pago_mes_ant, valor_total_pagar_mes, cupo_disponible_dp_pago,
       fecha_ultimo_pago)
SELECT
    TO_NUMBER('&PERIODO_PROCESO')                         AS fecha_proceso,
    t.nro_tarjeta                                         AS nro_tarjeta,
    -- RUN con guion  (funcion de caracteres / concatenacion)
    c.numrun || '-' || c.dvrun                            AS run_cliente,
    -- nombre: primer nombre + apellido paterno
    SUBSTR(c.pnombre || ' ' || c.appaterno, 1, 50)        AS nombre_cliente,
    -- cupo total asignado = cupo compra + cupo super avance
    (t.cupo_compra + t.cupo_super_avance)                 AS cupo_total_asignado,
    -- cupo disponible antes del pago = disp. compra + disp. super avance
    (t.cupo_disp_compra + t.cupo_disp_sp_avance)          AS cupo_disponible_antes_pago,
    -- valor del pago del mes = cuotas cuyo vencimiento cae en el periodo
    --   (funcion de grupo SUM; NVL por si no hubiese cuota en el mes)
    NVL(SUM(cu.valor_cuota), 0)                           AS valor_pago_mes,
    -- saldo pendiente del periodo (desde PAGO_MENSUAL)
    pg.saldo_por_pagar                                    AS saldo_pago_mes_ant,
    -- total a pagar = cuota del mes + saldo pendiente
    (NVL(SUM(cu.valor_cuota),0) + pg.saldo_por_pagar)     AS valor_total_pagar_mes,
    -- cupo disponible despues del pago = disponible antes + cuota pagada
    ((t.cupo_disp_compra + t.cupo_disp_sp_avance) + NVL(SUM(cu.valor_cuota),0))
                                                          AS cupo_disponible_dp_pago,
    -- fecha del ultimo pago = ultima fecha de vencimiento de cuotas de la
    --   tarjeta (SUBCONSULTA correlacionada)
    (SELECT MAX(cu2.fecha_venc_cuota)
       FROM PUB_CUOTA_TRANSAC_TARJETA_CLIENTE cu2
      WHERE cu2.nro_tarjeta = t.nro_tarjeta)              AS fecha_ultimo_pago
FROM PUB_PAGO_MENSUAL_TARJETA_CLIENTE pg
     -- JOINs de tablas
     JOIN PUB_TARJETA_CLIENTE t ON t.nro_tarjeta = pg.nro_tarjeta
     JOIN PUB_CLIENTE        c ON c.numrun      = t.numrun
     -- cuotas del periodo (LEFT JOIN + rango de fechas derivado del parametro)
     LEFT JOIN PUB_CUOTA_TRANSAC_TARJETA_CLIENTE cu
            ON cu.nro_tarjeta = t.nro_tarjeta
           AND cu.fecha_venc_cuota BETWEEN TO_DATE('&PERIODO_PROCESO','YYYYMM')
                                       AND LAST_DAY(TO_DATE('&PERIODO_PROCESO','YYYYMM'))
-- clientes a cobrar = tarjetas con pago registrado en el periodo
WHERE pg.anno_mes_pago = TO_NUMBER('&PERIODO_PROCESO')
GROUP BY t.nro_tarjeta, c.numrun, c.dvrun, c.pnombre, c.appaterno,
         t.cupo_compra, t.cupo_super_avance,
         t.cupo_disp_compra, t.cupo_disp_sp_avance, pg.saldo_por_pagar
ORDER BY fecha_proceso, t.nro_tarjeta;   -- ordenado por el periodo del informe

COMMIT;

-- Verificacion del informe almacenado:
SELECT * FROM PUB_COBRO_MENSUAL_TARJETA ORDER BY nro_tarjeta;


/* =====================================================================
   BLOQUE 3  ---  Conectado como: PRY2205_EFT
   CASO 3 - Vista e indices
   ===================================================================== */

/* ---------------------------------------------------------------------
   CASO 3.1 - Vista
   --------------------------------------------------------------------- */
CREATE OR REPLACE VIEW VW_INFO_CLIENTE_COMPLETA AS
SELECT
    -- correlativo automatico
    ROW_NUMBER() OVER (ORDER BY c.numrun)                 AS nro,
    -- RUN con puntos y guion: 12.345.678-9  (funciones de conversion)
    TO_CHAR(c.numrun,'FM999G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''') || '-' || c.dvrun
                                                          AS run_cliente,
    -- nombre: primer nombre + apellido paterno, en formato titulo
    INITCAP(c.pnombre || ' ' || c.appaterno)              AS nombre_cliente,
    tc.nombre_tipo_cliente                                AS nombre_tipo_cliente,
    po.nombre_prof_ofic                                   AS profesion,
    co.nombre_comuna                                      AS nombre_comuna,
    -- region mediante SUBCONSULTA escalar
    (SELECT re.nombre_region FROM PRV_REGION re
      WHERE re.cod_region = c.cod_region)                 AS nombre_region,
    -- segmento de ingreso segun el tipo de cliente (condicional)
    CASE WHEN c.cod_tipo_cliente BETWEEN 10 AND 20 THEN 'ALTO INGRESO'
         WHEN c.cod_tipo_cliente = 30               THEN 'MEDIO INGRESO'
         ELSE 'BAJO INGRESO'
    END                                                   AS segmento_ingreso,
    -- una de sus tarjetas (funcion de grupo: si tiene varias, muestra una)
    MAX(tj.nro_tarjeta)                                   AS numero_tarjeta
FROM PRV_CLIENTE c
     JOIN PRV_TIPO_CLIENTE     tc ON tc.cod_tipo_cliente = c.cod_tipo_cliente
     JOIN PRV_PROFESION_OFICIO po ON po.cod_prof_ofic    = c.cod_prof_ofic
     JOIN PRV_COMUNA           co ON co.cod_region    = c.cod_region
                                 AND co.cod_provincia = c.cod_provincia
                                 AND co.cod_comuna    = c.cod_comuna
     LEFT JOIN PRV_TARJETA_CLIENTE tj ON tj.numrun = c.numrun
GROUP BY c.numrun, c.dvrun, c.pnombre, c.appaterno,
         tc.nombre_tipo_cliente, po.nombre_prof_ofic,
         co.nombre_comuna, c.cod_region, c.cod_tipo_cliente
ORDER BY nro;

-- Sinonimo publico para que EFT_CON lea la vista sin el nombre real
CREATE PUBLIC SYNONYM PUB_VW_INFO_CLIENTE_COMPLETA FOR PRY2205_EFT.VW_INFO_CLIENTE_COMPLETA;

-- Permiso de lectura de la vista para el consultor (via su rol)
GRANT SELECT ON VW_INFO_CLIENTE_COMPLETA TO PRY2205_ROL_C;

-- Consulta de la vista:
SELECT * FROM VW_INFO_CLIENTE_COMPLETA;


/* ---------------------------------------------------------------------
   CASO 3.2 - Indices para mejorar el plan de ejecucion de la vista
   --------------------------------------------------------------------- */

-- Apoyan los JOIN de la vista por las columnas foraneas del CLIENTE
CREATE INDEX IDX_CLIENTE_TIPO   ON CLIENTE (cod_tipo_cliente);
CREATE INDEX IDX_CLIENTE_PROF   ON CLIENTE (cod_prof_ofic);
CREATE INDEX IDX_CLIENTE_COMUNA ON CLIENTE (cod_region, cod_provincia, cod_comuna);
-- Apoya la union de tarjetas por cliente
CREATE INDEX IDX_TARJETA_NUMRUN ON TARJETA_CLIENTE (numrun);


/* ===========================  FIN DEL SCRIPT  ======================= */
