-- CASO 1: REPORTERÍA DE CLIENTES
-- Nota: Al ejecutar, SQL Developer pedirá el valor para &min_transacciones (ej: 3)

SELECT 
    INITCAP(TRIM(c.pnombre || ' ' || c.appaterno || ' ' || c.apmaterno)) AS "Nombre Cliente",
    TO_CHAR(c.numrun, '99G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') || '-' || UPPER(c.dvrun) AS "RUT Cliente",
    UPPER(TO_CHAR(c.fecha_inscripcion, 'MON-YYYY', 'NLS_DATE_LANGUAGE=SPANISH')) AS "Fecha Inscripción",
    CASE 
        WHEN c.cod_region IN (1, 2, 3, 4, 15) THEN 'Zona Norte'
        WHEN c.cod_region IN (5, 6, 7, 8, 13, 16) THEN 'Zona Centro'
        WHEN c.cod_region IN (9, 10, 11, 12, 14) THEN 'Zona Sur'
        ELSE 'Sin Clasificar'
    END AS "Zona Cliente",
    tc.nombre_tipo_cliente AS "Tipo Cliente",
    COUNT(tr.nro_transaccion) AS "Transacciones",
    tar.nro_tarjeta AS "Número Tarjeta",
    TO_CHAR(tar.cupo_compra, '$999G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo Compra",
    TO_CHAR(tar.cupo_disp_compra, '$999G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo Disponible",
    ROUND((tar.cupo_disp_compra / NULLIF(tar.cupo_compra, 0)) * 100) AS "Disponibilidad %"
FROM 
    CLIENTE c
JOIN 
    TIPO_CLIENTE tc ON c.cod_tipo_cliente = tc.cod_tipo_cliente
JOIN 
    TARJETA_CLIENTE tar ON c.numrun = tar.numrun
JOIN 
    TRANSACCION_TARJETA_CLIENTE tr ON tar.nro_tarjeta = tr.nro_tarjeta
WHERE 
    EXTRACT(YEAR FROM tr.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
    AND tar.nro_tarjeta IN (
        -- SUBCONSULTA CON OPERADOR SET (INTERSECT)
        -- Condición 1: Tarjetas con cantidad de transacciones >= al mínimo ingresado
        SELECT t1.nro_tarjeta
        FROM TRANSACCION_TARJETA_CLIENTE t1
        WHERE EXTRACT(YEAR FROM t1.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
        GROUP BY t1.nro_tarjeta
        HAVING COUNT(*) >= &min_transacciones
        
        INTERSECT
        
        -- Condición 2: Tarjetas con al menos un 'Avance en Efectivo' o 'Súper Avance en Efectivo'
        SELECT t2.nro_tarjeta
        FROM TRANSACCION_TARJETA_CLIENTE t2
        JOIN TIPO_TRANSACCION_TARJETA tp ON t2.cod_tptran_tarjeta = tp.cod_tptran_tarjeta
        WHERE EXTRACT(YEAR FROM t2.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
          AND tp.nombre_tptran_tarjeta IN ('Avance en Efectivo', 'Súper Avance en Efectivo')
    )
GROUP BY 
    c.pnombre, c.appaterno, c.apmaterno, c.numrun, c.dvrun, c.fecha_inscripcion, 
    c.cod_region, tc.nombre_tipo_cliente, tar.nro_tarjeta, tar.cupo_compra, tar.cupo_disp_compra
ORDER BY 
    "Transacciones" DESC,
    "Zona Cliente" ASC,
    "Nombre Cliente" ASC;
    
    -- CASO 2: RESUMEN DE COMPRA
-- Limpiamos la tabla antes de insertar para permitir re-ejecución del script
DELETE FROM RESUMEN_COMPRA_AVANCE_PUNTOS;

INSERT INTO RESUMEN_COMPRA_AVANCE_PUNTOS (
    run_cliente, 
    nombre_cliente, 
    monto_compras_avances, 
    categorizacion_cliente, 
    puntos
)
SELECT 
    TO_CHAR(c.numrun, '99G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') || '-' || LOWER(c.dvrun) AS run_cliente,
    INITCAP(TRIM(c.pnombre || ' ' || c.snombre || ' ' || c.appaterno || ' ' || c.apmaterno)) AS nombre_cliente,
    TO_CHAR(NVL(SUM(tr.monto_transaccion), 0), '$999G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') AS monto_compras_avances,
    CASE 
        WHEN NVL(SUM(tr.monto_transaccion), 0) BETWEEN 0 AND 99999 THEN 'SIN CATEGORIA'
        WHEN NVL(SUM(tr.monto_transaccion), 0) BETWEEN 100000 AND 1000000 THEN 'BRONCE'
        WHEN NVL(SUM(tr.monto_transaccion), 0) BETWEEN 1000001 AND 4000000 THEN 'PLATA'
        WHEN NVL(SUM(tr.monto_transaccion), 0) BETWEEN 4000001 AND 8000000 THEN 'SILVER'
        WHEN NVL(SUM(tr.monto_transaccion), 0) BETWEEN 8000001 AND 15000000 THEN 'GOLD'
        ELSE 'PLATINUM'
    END AS categorizacion_cliente,
    0 AS puntos
FROM 
    CLIENTE c
JOIN 
    TARJETA_CLIENTE tar ON c.numrun = tar.numrun
LEFT JOIN 
    TRANSACCION_TARJETA_CLIENTE tr 
    ON tar.nro_tarjeta = tr.nro_tarjeta 
    AND EXTRACT(YEAR FROM tr.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
WHERE 
    EXTRACT(YEAR FROM c.fecha_inscripcion) BETWEEN EXTRACT(YEAR FROM SYSDATE) - 10 AND EXTRACT(YEAR FROM SYSDATE) - 1
GROUP BY 
    c.numrun, c.dvrun, c.pnombre, c.snombre, c.appaterno, c.apmaterno;
