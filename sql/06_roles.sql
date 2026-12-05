-- =====================================================================
-- 06_roles.sql
-- Roles con privilegio mínimo. Los roles de grupo (NOLOGIN) reciben los
-- permisos y los usuarios de ejemplo (LOGIN) heredan de ellos.
-- Nadie fuera del administrador tiene DELETE: el historial se conserva.
-- Las contraseñas son de ejemplo para el entorno local.
-- =====================================================================

\set ON_ERROR_STOP on
SET search_path TO lab, public;

DO $$
DECLARE r text;
BEGIN
    FOREACH r IN ARRAY ARRAY['lab_admin','lab_recepcion','lab_tecnico','lab_medico_lectura'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', r);
        END IF;
    END LOOP;
    FOREACH r IN ARRAY ARRAY['u_admin','u_recepcion','u_tecnico','u_medico'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('CREATE ROLE %I LOGIN PASSWORD %L', r, r || '_2026');
        END IF;
    END LOOP;
END $$;

GRANT lab_admin          TO u_admin;
GRANT lab_recepcion      TO u_recepcion;
GRANT lab_tecnico        TO u_tecnico;
GRANT lab_medico_lectura TO u_medico;

-- Los usuarios trabajan en el esquema lab sin tener que calificar los nombres.
ALTER ROLE u_admin     SET search_path = lab, public;
ALTER ROLE u_recepcion SET search_path = lab, public;
ALTER ROLE u_tecnico   SET search_path = lab, public;
ALTER ROLE u_medico    SET search_path = lab, public;

-- Las funciones de los triggers que escriben en otras tablas (auditoría y
-- cambios de estado) se ejecutan con los permisos de su dueño. Así el
-- técnico no necesita INSERT sobre resultado_historial y no puede falsearlo.
-- fn_resultado_antes se queda como invocador para registrar al usuario real.
ALTER FUNCTION fn_equipo_historial()      SECURITY DEFINER SET search_path = lab, public;
ALTER FUNCTION fn_sem_actualiza_estado()  SECURITY DEFINER SET search_path = lab, public;
ALTER FUNCTION fn_procesamiento_estado()  SECURITY DEFINER SET search_path = lab, public;
ALTER FUNCTION fn_resultado_auditoria()   SECURITY DEFINER SET search_path = lab, public;
ALTER FUNCTION fn_resultado_flujo()       SECURITY DEFINER SET search_path = lab, public;

REVOKE ALL ON SCHEMA lab FROM PUBLIC;
GRANT USAGE ON SCHEMA lab TO lab_admin, lab_recepcion, lab_tecnico, lab_medico_lectura;

-- Administrador: todo dentro del esquema.
GRANT ALL ON ALL TABLES IN SCHEMA lab TO lab_admin;
GRANT ALL ON ALL SEQUENCES IN SCHEMA lab TO lab_admin;

-- Recepción: registra pacientes, solicitudes y toma de muestras.
GRANT SELECT ON ALL TABLES IN SCHEMA lab TO lab_recepcion;
REVOKE SELECT ON resultado, resultado_historial FROM lab_recepcion;
GRANT INSERT, UPDATE ON paciente, antecedente_paciente, solicitud, solicitud_estudio,
                        muestra, solicitud_estudio_muestra TO lab_recepcion;

-- Técnico: procesa, captura y valida resultados; cambia el estado de equipos.
GRANT SELECT ON ALL TABLES IN SCHEMA lab TO lab_tecnico;
GRANT INSERT, UPDATE ON procesamiento, resultado TO lab_tecnico;
GRANT UPDATE (estado, motivo_rechazo) ON muestra TO lab_tecnico;
GRANT UPDATE (estado) ON equipo TO lab_tecnico;
REVOKE SELECT ON paciente FROM lab_tecnico;
GRANT SELECT (id_paciente, sexo, fecha_nacimiento) ON paciente TO lab_tecnico;   -- lo necesario para el rango

-- Médico: solo lectura y solo de resultados validados.
GRANT SELECT ON v_resultados_medico, estudio, valor_referencia TO lab_medico_lectura;

-- Permisos por omisión para tablas que se creen después.
ALTER DEFAULT PRIVILEGES IN SCHEMA lab GRANT ALL ON TABLES TO lab_admin;
