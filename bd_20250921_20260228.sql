SHOW USER;
-----------------
--caso 1
-----------------
SET SERVEROUTPUT ON;
--habilitamos la salida por dbms
--creacion del trigger
CREATE OR REPLACE TRIGGER trg_actualizar_total_consumos AFTER
    INSERT OR UPDATE OR DELETE ON consumo
    FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    -- caso INSERT
    IF inserting THEN
        dbms_output.put_line('**** Procesando consumo para huesped ID: ' || :new.id_huesped);
        SELECT
            COUNT(*)
        INTO v_count
        FROM
            total_consumos
        WHERE
            id_huesped = :new.id_huesped;

        IF v_count = 0 THEN
            INSERT INTO total_consumos (
                id_huesped,
                monto_consumos
            ) VALUES ( :new.id_huesped,
                       :new.monto );

            dbms_output.put_line('===== Registro nuevo creado con monto inicial: ' || :new.monto);
        ELSE
            UPDATE total_consumos
            SET
                monto_consumos = monto_consumos + :new.monto
            WHERE
                id_huesped = :new.id_huesped;

            dbms_output.put_line('===== Monto de $'
                                 || :new.monto
                                 || ' sumado al total acumulado.');
        END IF;

    -- caso UPDATE
    ELSIF updating THEN
        dbms_output.put_line('**** Modificando consumo de huesped ID: ' || :new.id_huesped);
        UPDATE total_consumos
        SET
            monto_consumos = monto_consumos - :old.monto + :new.monto
        WHERE
            id_huesped = :new.id_huesped;

        dbms_output.put_line('===== Reajuste realizado. Valor anterior: '
                             || :old.monto
                             || ' | Nuevo valor: '
                             || :new.monto);

    -- caso DELETE
    ELSIF deleting THEN
        dbms_output.put_line('**** Retirando consumo del huesped ID: ' || :old.id_huesped);
        UPDATE total_consumos
        SET
            monto_consumos = monto_consumos - :old.monto
        WHERE
            id_huesped = :old.id_huesped;

        dbms_output.put_line('===== Monto de $'
                             || :old.monto
                             || ' rebajado del total acumulado.');
    END IF;
END;
/
-- mostrar las tablas antes/despues de los cambios
SELECT
    *
FROM
    consumo
WHERE
    id_huesped IN ( 340003, 340004, 340006, 340008, 340009 )
ORDER BY
    id_huesped;

SELECT
    *
FROM
    total_consumos
WHERE
    id_huesped IN ( 340003, 340004, 340006, 340008, 340009 )
ORDER BY
    id_huesped;

-- configuracion de variables de prueba
VARIABLE b_nuevo_monto NUMBER;
VARIABLE b_id_eliminar NUMBER;
VARIABLE b_id_actualizar NUMBER;
VARIABLE b_id_huesped_nuevo NUMBER;
VARIABLE b_id_reserva_nueva NUMBER;

EXEC :b_nuevo_monto := 150;
EXEC :b_id_eliminar := 11473;
EXEC :b_id_actualizar := 10688;
EXEC :b_id_huesped_nuevo := 340006;
EXEC :b_id_reserva_nueva := 1587;

DECLARE
    v_next_id NUMBER;
BEGIN
    -- obtener el siguiente id para el nuevo consumo
    SELECT
        MAX(id_consumo) + 1
    INTO v_next_id
    FROM
        consumo;

    -- INSERTAR nuevo consumo
    INSERT INTO consumo (
        id_consumo,
        id_reserva,
        id_huesped,
        monto
    ) VALUES ( v_next_id,
               :b_id_reserva_nueva,
               :b_id_huesped_nuevo,
               :b_nuevo_monto );

    -- ELIMINAR consumo especifico
    DELETE FROM consumo
    WHERE
        id_consumo = :b_id_eliminar;

    -- ACTUALIZAR monto de consumo
    UPDATE consumo
    SET
        monto = 95
    WHERE
        id_consumo = :b_id_actualizar;

    COMMIT;
END;
/

-------------------
--Caso 2
-------------------


-- funcion para recuperar el nombre de la agencia
CREATE OR REPLACE FUNCTION fn_nombre_agencia (
    p_id_huesped NUMBER
) RETURN VARCHAR2 IS
    v_nom_agencia agencia.nom_agencia%TYPE;
    v_existe      NUMBER;
    v_msg_err     VARCHAR2(200);
BEGIN
    -- verificar existencia
    SELECT
        COUNT(*)
    INTO v_existe
    FROM
        huesped
    WHERE
        id_huesped = p_id_huesped;

    IF v_existe = 0 THEN
        v_msg_err := 'Error al recuperar agencia del huesped: ' || p_id_huesped;
        -- se usa EXECUTE IMMEDIATE para que la secuencia ni genere error
        EXECUTE IMMEDIATE 'INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
                           VALUES (sq_error.NEXTVAL, ''fn_nombre_agencia'', :1)'
            USING v_msg_err;
        RETURN 'DESCONOCIDA';
    END IF;

    -- obtener nombre de la agencia y si no tiene se deja como "SIN AGENCIA"
    SELECT
        nvl(a.nom_agencia, 'SIN AGENCIA')
    INTO v_nom_agencia
    FROM
        huesped h
        LEFT JOIN agencia a ON h.id_agencia = a.id_agencia
    WHERE
        h.id_huesped = p_id_huesped;

    RETURN v_nom_agencia;
EXCEPTION
    WHEN OTHERS THEN
        v_msg_err := 'Error inesperado: ' || sqlerrm;
        EXECUTE IMMEDIATE 'INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
                           VALUES (sq_error.NEXTVAL, ''fn_nombre_agencia'', :1)'
            USING v_msg_err;
        RETURN 'ERROR';
END;
/


-- funcion para recuperar monto de consumos
CREATE OR REPLACE FUNCTION fn_monto_consumos (
    p_id_huesped NUMBER
) RETURN NUMBER IS
    v_monto   NUMBER;
    v_existe  NUMBER;
    v_msg_err VARCHAR2(200);
BEGIN
    -- se verificar si el huesped tiene registros en TOTAL_CONSUMOS
    SELECT
        COUNT(*)
    INTO v_existe
    FROM
        total_consumos
    WHERE
        id_huesped = p_id_huesped;

    IF v_existe = 0 THEN
        v_msg_err := 'Error al recuperar consumos del huesped: ' || p_id_huesped;
        EXECUTE IMMEDIATE 'INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
                           VALUES (sq_error.NEXTVAL, ''fn_monto_consumos'', :1)'
            USING v_msg_err;
        RETURN 0;
    END IF;

    SELECT
        monto_consumos
    INTO v_monto
    FROM
        total_consumos
    WHERE
        id_huesped = p_id_huesped;

    RETURN v_monto;
EXCEPTION
    WHEN OTHERS THEN
        v_msg_err := 'Error inesperado: ' || sqlerrm;
        EXECUTE IMMEDIATE 'INSERT INTO reg_errores (id_error, nomsubprograma, msg_error)
                           VALUES (sq_error.NEXTVAL, ''fn_monto_consumos'', :1)'
            USING v_msg_err;
        RETURN 0;
END;
/
-- creacion del PACKAGE pkg_liquidacion
CREATE OR REPLACE PACKAGE pkg_liquidacion IS
    -- calcula descuento sobre consumos (0%, 5%, 12%, 17%)
    FUNCTION fn_calcular_dcto_consumo (
        p_monto NUMBER
    ) RETURN NUMBER;
    
    -- calcula descuento si la agencia es VIAJES ALBERTI
    FUNCTION fn_calcular_dcto_agencia (
        p_nom_agencia VARCHAR2,
        p_subtotal    NUMBER
    ) RETURN NUMBER;

END pkg_liquidacion;
/

CREATE OR REPLACE PACKAGE BODY pkg_liquidacion IS

    -- descuento por consumos (tramos)
    FUNCTION fn_calcular_dcto_consumo (
        p_monto NUMBER
    ) RETURN NUMBER IS
        v_pct NUMBER := 0;
    BEGIN
        -- buscamos el porcentaje que corresponde al monto de consumo
        SELECT
            nvl(pct, 0)
        INTO v_pct
        FROM
            tramos_consumos
        WHERE
            p_monto BETWEEN vmin_tramo AND vmax_tramo;
        
        -- retornamos el valor del descuento redondeado
        RETURN round(p_monto * v_pct);
    EXCEPTION
        WHEN no_data_found THEN
            RETURN 0;
        WHEN OTHERS THEN
            RETURN 0;
    END fn_calcular_dcto_consumo;

    -- descuento por agencia especial
    FUNCTION fn_calcular_dcto_agencia (
        p_nom_agencia VARCHAR2,
        p_subtotal    NUMBER
    ) RETURN NUMBER IS
    BEGIN
        -- si es Viajes Alberti se aplica 12% sobre el subtotal acumulado
        IF upper(p_nom_agencia) = 'VIAJES ALBERTI' THEN
            RETURN round(p_subtotal * 0.12);
        ELSE
            RETURN 0;
        END IF;
    END fn_calcular_dcto_agencia;

END pkg_liquidacion;
/
-- procedimiento sp_liquidar_diario
CREATE OR REPLACE PROCEDURE sp_liquidar_diario (
    p_fecha       DATE,
    p_valor_dolar NUMBER
) IS
    -- creacion de cursor c_salidas
    CURSOR c_salidas IS
    SELECT
        h.id_huesped,
        h.nom_huesped
        || ' '
        || h.appat_huesped
        || ' '
        || h.apmat_huesped AS nombre_completo,
        r.id_reserva,
        r.estadia
    FROM
             huesped h
        JOIN reserva r ON h.id_huesped = r.id_huesped
    WHERE
        ( r.ingreso + r.estadia ) = p_fecha;

    v_nom_agencia       VARCHAR2(100);
    v_monto_consumo     NUMBER;
    v_alojamiento       NUMBER;
    v_tours             NUMBER;
    v_subtotal          NUMBER;
    v_dcto_consumo      NUMBER;
    v_dcto_agencia      NUMBER;
    v_total_final       NUMBER;
    v_num_personas      NUMBER;
    v_cargo_persona_usd NUMBER := round(35000 / p_valor_dolar);
BEGIN
    -- truncado de tablas
    EXECUTE IMMEDIATE 'TRUNCATE TABLE detalle_diario_huespedes';
    EXECUTE IMMEDIATE 'TRUNCATE TABLE reg_errores';
    FOR reg IN c_salidas LOOP
        -- obtener agencia y consumos
        v_nom_agencia := fn_nombre_agencia(reg.id_huesped);
        v_monto_consumo := fn_monto_consumos(reg.id_huesped);

        -- calcular el numero de personas
        SELECT
            nvl(
                max(num_personas),
                1
            )
        INTO v_num_personas
        FROM
            huesped_tour
        WHERE
            id_huesped = reg.id_huesped;

        -- calculo de alojamiento
        SELECT
            nvl(
                sum((hab.valor_habitacion + hab.valor_minibar) * reg.estadia),
                0
            ) + ( v_cargo_persona_usd * v_num_personas )
        INTO v_alojamiento
        FROM
                 detalle_reserva dr
            JOIN habitacion hab ON dr.id_habitacion = hab.id_habitacion
        WHERE
            dr.id_reserva = reg.id_reserva;

        -- suma de todos los tours tomados por el huesped
        SELECT
            nvl(
                sum(t.valor_tour * ht.num_personas),
                0
            )
        INTO v_tours
        FROM
                 huesped_tour ht
            JOIN tour t ON ht.id_tour = t.id_tour
        WHERE
            ht.id_huesped = reg.id_huesped;

        -- calculos financieros usando el PACKAGE
        v_subtotal := v_alojamiento + v_monto_consumo + v_tours;
        v_dcto_consumo := pkg_liquidacion.fn_calcular_dcto_consumo(v_monto_consumo);
        v_dcto_agencia := pkg_liquidacion.fn_calcular_dcto_agencia(v_nom_agencia, v_subtotal);
        v_total_final := v_subtotal - v_dcto_consumo - v_dcto_agencia;

        -- insert para la tabla detalle_diario_huespedes
        INSERT INTO detalle_diario_huespedes (
            id_huesped,
            nombre,
            agencia,
            alojamiento,
            consumos,
            tours,
            subtotal_pago,
            descuento_consumos,
            descuentos_agencia,
            total
        ) VALUES ( reg.id_huesped,
                   reg.nombre_completo,
                   v_nom_agencia,
                   round(v_alojamiento * p_valor_dolar),
                   round(v_monto_consumo * p_valor_dolar),
                   round(v_tours * p_valor_dolar),
                   round(v_subtotal * p_valor_dolar),
                   round(v_dcto_consumo * p_valor_dolar),
                   round(v_dcto_agencia * p_valor_dolar),
                   round(v_total_final * p_valor_dolar) );

    END LOOP;

    COMMIT;
END sp_liquidar_diario;
/


-- declaracion de variables bind
VARIABLE b_fecha_proceso VARCHAR2(20);
VARIABLE b_valor_dolar NUMBER;

-- asignacion de valores
EXEC :b_fecha_proceso := '18/08/2021';
EXEC :b_valor_dolar := 915;

-- bloque de ejecucion principal
BEGIN
    sp_liquidar_diario(TO_DATE(:b_fecha_proceso, 'DD/MM/YYYY'), :b_valor_dolar);
    dbms_output.put_line('----------------------------------------------------');
    dbms_output.put_line('PROCESO FINALIZADO EXITOSAMENTE');
    dbms_output.put_line('Fecha Procesada: ' || :b_fecha_proceso);
    dbms_output.put_line('Valor Dolar Aplicado: $' || :b_valor_dolar);
    dbms_output.put_line('----------------------------------------------------');
END;
/

-- 4. verificacion de resultados
SELECT
    *
FROM
    detalle_diario_huespedes
ORDER BY
    total DESC;

-- 5. verificacion de errores registrados (si hubo alguno)
SELECT
    *
FROM
    reg_errores;