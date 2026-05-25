-- =============================================================================
-- ACTIVIDAD: Creando mi primer bloque PL/SQL anónimo simple
-- CASO: Cordillera Capital - Programa de Lealtad Bonifica+
-- =============================================================================

-- Habilitar salida de datos en consola local
SET SERVEROUTPUT ON;

DECLARE
    ----------------------------------------------------------------------------
    -- 1. VARIABLES DE ENTRADA (Sustitución dinámica con '&')
    ----------------------------------------------------------------------------
    v_run_ingresado       NUMBER       := &ingrese_numrun_cliente;
    
    -- Factores de asignación de pesos por cada $100.000
    v_p_normal            NUMBER       := &param_peso_normal_1900;
    v_p_extra_tramo1      NUMBER       := &param_peso_extra_250;
    v_p_extra_tramo2      NUMBER       := &param_peso_extra_400;
    v_p_extra_tramo3      NUMBER       := &param_peso_extra_750;
    
    -- Límites monetarios para evaluar los tramos
    v_tramo_limite1       NUMBER       := &param_limite_monto_1500000;
    v_tramo_limite2       NUMBER       := &param_limite_monto_3500000;

    ----------------------------------------------------------------------------
    -- 2. VARIABLES INTERNAS DE PROCESAMIENTO
    ----------------------------------------------------------------------------
    v_nro_cliente         NUMBER;
    v_nombre_completo     VARCHAR2(250);
    v_tipo_cliente        VARCHAR2(50);
    
    -- Variables acumuladoras y de cálculo matemático
    v_suma_creditos_anio  NUMBER       := 0;
    v_pesos_normales      NUMBER       := 0;
    v_pesos_extras        NUMBER       := 0;
    v_total_pesos_bonif   NUMBER       := 0;
    
    -- Manejo dinámico de fechas: Año anterior al año actual del sistema
    v_anio_anterior       NUMBER       := EXTRACT(YEAR FROM SYSDATE) - 1;

BEGIN
    ----------------------------------------------------------------------------
    -- 3. EXTRACCIÓN Y SELECCIÓN DE DATOS (Sentencias SQL con JOINs)
    ----------------------------------------------------------------------------
    
    -- [SQL] Obtener identificación, nombre estructurado y clasificación laboral del cliente
    SELECT c.nro_cliente,
           c.pnombre || ' ' || c.snombre || ' ' || c.appaterno || ' ' || c.apmaterno,
           tc.nombre_tipo_cliente
    INTO v_nro_cliente, v_nombre_completo, v_tipo_cliente
    FROM cliente c
    JOIN tipo_cliente tc ON c.cod_tipo_cliente = tc.cod_tipo_cliente
    WHERE c.numrun = v_run_ingresado;

    -- [SQL] Recuperar la sumatoria total de los montos de créditos aprobados en el año anterior
    SELECT NVL(SUM(cc.monto_solicitado), 0)
    INTO v_suma_creditos_anio
    FROM credito_cliente cc
    WHERE cc.nro_cliente = v_nro_cliente
      AND EXTRACT(YEAR FROM cc.fecha_solic_cred) = v_anio_anterior;

    ----------------------------------------------------------------------------
    -- 4. CONTROL DE LÓGICA FINANCIERA (Sentencias PL/SQL)
    ----------------------------------------------------------------------------
    
    -- Bifurcación principal: Validar si el cliente posee transacciones en el periodo evaluado
    IF v_suma_creditos_anio > 0 THEN
        
        -- Cálculo de bonificación base: se trunca el monto en bloques de $100.000
        v_pesos_normales := TRUNC(v_suma_creditos_anio / 100000) * v_p_normal;
        
        -- Evaluación condicional restrictiva: Solo aplica extra si es dependiente laboral
        IF UPPER(v_tipo_cliente) LIKE '%DEPENDIENTE%' THEN
            
            -- Estructura condicional anidada para determinar tramos de montos acumulados
            IF v_suma_creditos_anio < v_tramo_limite1 THEN
                v_pesos_extras := TRUNC(v_suma_creditos_anio / 100000) * v_p_extra_tramo1;
                
            ELSIF v_suma_creditos_anio BETWEEN (v_tramo_limite1 + 1) AND v_tramo_limite2 THEN
                v_pesos_extras := TRUNC(v_suma_creditos_anio / 100000) * v_p_extra_tramo2;
                
            ELSIF v_suma_creditos_anio > v_tramo_limite2 THEN
                v_pesos_extras := TRUNC(v_suma_creditos_anio / 100000) * v_p_extra_tramo3;
            END IF;
            
        ELSE
            -- Clientes independientes o pensionados no perciben asignaciones extra
            v_pesos_extras := 0;
        END IF;
        
        -- Consolidación final de fondos del Programa Bonifica+
        v_total_pesos_bonif := v_pesos_normales + v_pesos_extras;

        ----------------------------------------------------------------------------
        -- 5. PRESENTACIÓN DE RESULTADOS - CLIENTE CON ACTIVIDAD (Figura 1)
        ----------------------------------------------------------------------------
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('   PROGRAMA DE LEALTAD BONIFICA+ - INFORME ANUAL SBIF');
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('Año de Procesamiento : ' || v_anio_anterior);
        DBMS_OUTPUT.PUT_LINE('Cliente              : ' || v_nombre_completo);
        DBMS_OUTPUT.PUT_LINE('RUN                  : ' || v_run_ingresado);
        DBMS_OUTPUT.PUT_LINE('Tipo de Contrato     : ' || v_tipo_cliente);
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Monto Total Créditos : $' || TO_CHAR(v_suma_creditos_anio, '999,999,999'));
        DBMS_OUTPUT.PUT_LINE('Pesos Normales (+)   : $' || TO_CHAR(v_pesos_normales, '999,999,999'));
        DBMS_OUTPUT.PUT_LINE('Pesos Extras (+)     : $' || TO_CHAR(v_pesos_extras, '999,999,999'));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('TOTAL BONIFICACIÓN   : $' || TO_CHAR(v_total_pesos_bonif, '999,999,999'));
        DBMS_OUTPUT.PUT_LINE('============================================================');

    ELSE
        ----------------------------------------------------------------------------
        -- 6. PRESENTACIÓN DE RESULTADOS - CLIENTE SIN ACTIVIDAD (Figura 2)
        ----------------------------------------------------------------------------
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('Cliente: ' || v_nombre_completo || ' (RUN: ' || v_run_ingresado || ')');
        DBMS_OUTPUT.PUT_LINE('No registra créditos solicitados para el período ' || v_anio_anterior || '.');
        DBMS_OUTPUT.PUT_LINE('============================================================');
    END IF;

EXCEPTION
    -- Captura preventiva ante RUNs no existentes en el padrón del banco
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('ATENCIÓN: El RUN ' || v_run_ingresado || ' no existe en la base de datos.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ERROR OPERACIONAL: ' || SQLERRM);
END;
/