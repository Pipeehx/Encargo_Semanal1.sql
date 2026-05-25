SET SERVEROUTPUT ON;

DECLARE
    -- [PL/SQL] Definicion de parametros de entrada mediante variables de sustitucion
    v_param_nro_cliente   NUMBER := &Ingrese_Numero_Cliente;   
    v_param_solicitud     NUMBER := &Ingrese_Numero_Solicitud; 
    v_param_cant_posterg  NUMBER := &Cantidad_A_Postergar; 

    -- [PL/SQL] Variables para almacenar datos de la consulta del cliente
    v_nombre_cliente      VARCHAR2(250);   
    v_nombre_credito      VARCHAR2(100);
    
    -- [PL/SQL] Variables para almacenar el estado de la ultima cuota existente
    v_ultima_nro_cuota    NUMBER;          
    v_ultimo_valor_cuota  NUMBER;
    v_ultima_fecha_venc   DATE;            
    
    -- [PL/SQL] Variables de control para calculos financieros y validacion del año anterior
    v_tasa_interes        NUMBER := 0;
    v_cant_creditos_anio  NUMBER := 0;     
    
    -- [PL/SQL] Variables correlativas para las nuevas cuotas a insertar
    v_nuevo_nro_cuota     NUMBER;
    v_nuevo_valor_cuota   NUMBER;          
    v_nueva_fecha_venc    DATE;
BEGIN
    -- [SQL SELECT] Obtener nombre del cliente y tipo de credito uniendo tablas bases
    SELECT c.pnombre || ' ' || c.appaterno, cr.nombre_credito
    INTO v_nombre_cliente, v_nombre_credito FROM CREDITO_CLIENTE cc
    JOIN CLIENTE c ON cc.nro_cliente = c.nro_cliente
    JOIN CREDITO cr ON cc.cod_credito = cr.cod_credito
    WHERE cc.nro_solic_credito = v_param_solicitud AND cc.nro_cliente = v_param_nro_cliente;

    -- [SQL SELECT] Identificar el numero correlativo de la ultima cuota vigente
    SELECT MAX(nro_cuota) INTO v_ultima_nro_cuota FROM CUOTA_CREDITO_CLIENTE WHERE nro_solic_credito = v_param_solicitud;

    -- [SQL SELECT] Extraer los valores monetarios y fecha limite de la ultima cuota encontrada
    SELECT valor_cuota, fecha_venc_cuota INTO v_ultimo_valor_cuota, v_ultima_fecha_venc
    FROM CUOTA_CREDITO_CLIENTE WHERE nro_solic_credito = v_param_solicitud AND nro_cuota = v_ultima_nro_cuota;

    -- [SQL SELECT] Contar creditos del año anterior de forma dinamica usando el año del sistema
    SELECT COUNT(*) INTO v_cant_creditos_anio FROM CREDITO_CLIENTE
    WHERE nro_cliente = v_param_nro_cliente 
      AND EXTRACT(YEAR FROM fecha_solic_cred) = EXTRACT(YEAR FROM SYSDATE) - 1;

    -- [PL/SQL Condicional] Evaluar el tipo de credito y aplicar la tasa correspondiente segun las cuotas
    IF UPPER(v_nombre_credito) LIKE '%HIPOTECARIO%' THEN
        IF v_param_cant_posterg = 1 THEN v_tasa_interes := 0.00; ELSIF v_param_cant_posterg <= 2 THEN v_tasa_interes := 0.02; END IF;
    ELSIF UPPER(v_nombre_credito) LIKE '%CONSUMO%' THEN
        IF v_param_cant_posterg = 1 THEN v_tasa_interes := 0.03; ELSIF v_param_cant_posterg = 2 THEN v_tasa_interes := 0.045; ELSIF v_param_cant_posterg <= 3 THEN v_tasa_interes := 0.06; END IF;
    ELSIF UPPER(v_nombre_credito) LIKE '%AUTOMOTRIZ%' THEN
        IF v_param_cant_posterg = 1 THEN v_tasa_interes := 0.038; END IF;
    END IF;

    -- [PL/SQL FOR Loop] Generar e insertar de forma masiva las nuevas cuotas extendidas en el tiempo
    FOR i IN 1..v_param_cant_posterg LOOP
        v_nuevo_nro_cuota   := v_ultima_nro_cuota + i;
        v_nuevo_valor_cuota := v_ultimo_valor_cuota + (v_ultimo_valor_cuota * v_tasa_interes);
        v_nueva_fecha_venc  := ADD_MONTHS(v_ultima_fecha_venc, i);

        -- [SQL INSERT] Registrar la nueva cuota proyectada con valores iniciales nulos
        INSERT INTO CUOTA_CREDITO_CLIENTE (nro_solic_credito, nro_cuota, fecha_venc_cuota, valor_cuota, fecha_pago_cuota, monto_pagado, saldo_por_pagar, cod_forma_pago) 
        VALUES (v_param_solicitud, v_nuevo_nro_cuota, v_nueva_fecha_venc, v_nuevo_valor_cuota, NULL, NULL, NULL, NULL);
    END LOOP;

    -- [PL/SQL Condicional] Validar si corresponde aplicar el beneficio de condonacion de deuda
    IF v_cant_creditos_anio > 1 THEN
        -- [SQL UPDATE] Marcar como pagada la ultima cuota original del cliente usando sus propios valores vigentes
        UPDATE CUOTA_CREDITO_CLIENTE SET fecha_pago_cuota = fecha_venc_cuota, monto_pagado = v_ultimo_valor_cuota
        WHERE nro_solic_credito = v_param_solicitud AND nro_cuota = v_ultima_nro_cuota;
    END IF;

    -- [PL/SQL Salida] Mostrar reporte por pantalla formateado segun requerimientos corporativos
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('PROCESO TERMINADO CON EXITO');
    DBMS_OUTPUT.PUT_LINE('Cliente: ' || v_nombre_cliente || ' | Credito: ' || v_nombre_credito);
    DBMS_OUTPUT.PUT_LINE('Nuevas cuotas anadidas: ' || v_param_cant_posterg);
    IF v_cant_creditos_anio > 1 THEN 
        DBMS_OUTPUT.PUT_LINE('-> Beneficio de condonacion aplicado.');
    ELSE 
        DBMS_OUTPUT.PUT_LINE('-> No aplica condonacion.'); 
    END IF;
    DBMS_OUTPUT.PUT_LINE('============================================================');
EXCEPTION
    -- [PL/SQL Manejo de Errores] Controlar excepciones en caso de inconsistencia o datos no hallados
    WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Error: Datos no encontrados.');
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Error inesperado: ' || SQLERRM); ROLLBACK;
END;
/