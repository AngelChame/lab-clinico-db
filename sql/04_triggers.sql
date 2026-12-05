-- =====================================================================
-- 04_triggers.sql
-- Reglas de negocio que un CHECK no puede expresar porque dependen de
-- otras tablas o de la fecha actual.
--
-- Motivo de un cambio: la aplicación lo pasa en la sesión con
--   SET lab.motivo = 'texto';   (o set_config('lab.motivo', 'texto', true))
-- =====================================================================

\set ON_ERROR_STOP on
SET search_path TO lab, public;

-- ---------------------------------------------------------------------
-- T1. paciente: la fecha de nacimiento no puede ser futura.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_paciente_valida_fecha() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.fecha_nacimiento > current_date THEN
        RAISE EXCEPTION 'La fecha de nacimiento % es posterior a hoy', NEW.fecha_nacimiento
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_paciente_valida_fecha
    BEFORE INSERT OR UPDATE OF fecha_nacimiento ON paciente
    FOR EACH ROW EXECUTE FUNCTION fn_paciente_valida_fecha();

-- ---------------------------------------------------------------------
-- T2. equipo: cada cambio de estado abre un periodo en equipo_estado_historial
--     y cierra el anterior.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_equipo_historial() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.estado IS NOT DISTINCT FROM OLD.estado THEN
            RETURN NEW;
        END IF;
        UPDATE equipo_estado_historial
           SET fecha_fin = clock_timestamp()
         WHERE id_equipo = NEW.id_equipo AND fecha_fin IS NULL;
    END IF;
    INSERT INTO equipo_estado_historial (id_equipo, estado, fecha_inicio, motivo)
    VALUES (NEW.id_equipo, NEW.estado, clock_timestamp(),
            COALESCE(NULLIF(current_setting('lab.motivo', true), ''),
                     CASE WHEN TG_OP = 'INSERT' THEN 'Alta del equipo' END));
    RETURN NEW;
END $$;

CREATE TRIGGER trg_equipo_historial
    AFTER INSERT OR UPDATE OF estado ON equipo
    FOR EACH ROW EXECUTE FUNCTION fn_equipo_historial();

-- ---------------------------------------------------------------------
-- T3. muestra asignada a un estudio: el estudio pasa a 'muestra_tomada'
--     y la solicitud a 'en_proceso'.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_sem_actualiza_estado() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE solicitud_estudio
       SET estado = 'muestra_tomada'
     WHERE id_solicitud_estudio = NEW.id_solicitud_estudio
       AND estado = 'pendiente';

    UPDATE solicitud s
       SET estado = 'en_proceso'
      FROM solicitud_estudio se
     WHERE se.id_solicitud_estudio = NEW.id_solicitud_estudio
       AND s.id_solicitud = se.id_solicitud
       AND s.estado = 'registrada';
    RETURN NEW;
END $$;

CREATE TRIGGER trg_sem_actualiza_estado
    AFTER INSERT ON solicitud_estudio_muestra
    FOR EACH ROW EXECUTE FUNCTION fn_sem_actualiza_estado();

-- ---------------------------------------------------------------------
-- T4. procesamiento: validaciones antes de procesar.
--   a) el estudio debe tener al menos una muestra asignada;
--   b) el estudio no debe estar cancelado;
--   c) el equipo debe estar 'operativo' (requerimiento: equipo fuera de servicio);
--   d) el equipo debe estar autorizado para ese estudio (estudio_equipo);
--   e) una repetición (intento > 1) exige que exista el intento anterior.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_procesamiento_valida() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_estudio   smallint;
    v_estado_se varchar;
    v_estado_eq varchar;
BEGIN
    SELECT id_estudio, estado INTO v_estudio, v_estado_se
      FROM solicitud_estudio WHERE id_solicitud_estudio = NEW.id_solicitud_estudio;

    IF v_estado_se = 'cancelado' THEN
        RAISE EXCEPTION 'El estudio solicitado % está cancelado', NEW.id_solicitud_estudio;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM solicitud_estudio_muestra
                    WHERE id_solicitud_estudio = NEW.id_solicitud_estudio) THEN
        RAISE EXCEPTION 'El estudio solicitado % no tiene muestra tomada', NEW.id_solicitud_estudio
            USING HINT = 'Registre la toma de muestra antes de procesar.';
    END IF;

    IF NEW.id_equipo IS NOT NULL THEN
        SELECT estado INTO v_estado_eq FROM equipo WHERE id_equipo = NEW.id_equipo;
        IF v_estado_eq <> 'operativo' THEN
            RAISE EXCEPTION 'El equipo % no está operativo (estado: %)', NEW.id_equipo, v_estado_eq
                USING HINT = 'Use otro equipo autorizado para el estudio.';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM estudio_equipo
                        WHERE id_estudio = v_estudio AND id_equipo = NEW.id_equipo) THEN
            RAISE EXCEPTION 'El equipo % no está autorizado para el estudio %', NEW.id_equipo, v_estudio;
        END IF;
    END IF;

    IF NEW.intento > 1 AND NOT EXISTS (
        SELECT 1 FROM procesamiento
         WHERE id_solicitud_estudio = NEW.id_solicitud_estudio AND intento = NEW.intento - 1) THEN
        RAISE EXCEPTION 'No existe el intento % para repetir', NEW.intento - 1;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_procesamiento_valida
    BEFORE INSERT ON procesamiento
    FOR EACH ROW EXECUTE FUNCTION fn_procesamiento_valida();

-- Al iniciar un procesamiento, el estudio pasa a 'en_proceso' y sus muestras a 'en_analisis'.
CREATE OR REPLACE FUNCTION fn_procesamiento_estado() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE solicitud_estudio SET estado = 'en_proceso'
     WHERE id_solicitud_estudio = NEW.id_solicitud_estudio
       AND estado IN ('pendiente','muestra_tomada');

    UPDATE muestra m SET estado = 'en_analisis'
      FROM solicitud_estudio_muestra sem
     WHERE sem.id_solicitud_estudio = NEW.id_solicitud_estudio
       AND m.id_muestra = sem.id_muestra
       AND m.estado = 'tomada';
    RETURN NEW;
END $$;

CREATE TRIGGER trg_procesamiento_estado
    AFTER INSERT ON procesamiento
    FOR EACH ROW EXECUTE FUNCTION fn_procesamiento_estado();

-- ---------------------------------------------------------------------
-- T5. resultado (BEFORE): marca fuera_rango con el valor de referencia que
--     corresponde al sexo y edad del paciente, y versiona los cambios.
--     Un resultado validado solo puede cambiarse con un motivo y queda como
--     'corregido'.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_resultado_antes() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_min numeric;
    v_max numeric;
    v_motivo text := NULLIF(current_setting('lab.motivo', true), '');
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.valor_numerico IS NOT DISTINCT FROM OLD.valor_numerico
           AND NEW.valor_texto IS NOT DISTINCT FROM OLD.valor_texto
           AND NEW.estado = OLD.estado THEN
            RETURN NEW;                         -- nada relevante cambió
        END IF;
        IF OLD.estado IN ('validado','corregido')
           AND (NEW.valor_numerico IS DISTINCT FROM OLD.valor_numerico
                OR NEW.valor_texto IS DISTINCT FROM OLD.valor_texto) THEN
            IF v_motivo IS NULL THEN
                RAISE EXCEPTION 'Modificar un resultado validado requiere un motivo (SET lab.motivo)';
            END IF;
            NEW.estado := 'corregido';
        END IF;
        NEW.version := OLD.version + 1;
    END IF;

    -- Esta función NO es SECURITY DEFINER: current_user es quien hace el cambio.
    NEW.usuario_modifica := current_user;

    IF NEW.valor_numerico IS NOT NULL THEN
        SELECT vr.valor_min, vr.valor_max INTO v_min, v_max
          FROM procesamiento pr
          JOIN solicitud_estudio se ON se.id_solicitud_estudio = pr.id_solicitud_estudio
          JOIN solicitud s          ON s.id_solicitud = se.id_solicitud
          JOIN paciente p           ON p.id_paciente = s.id_paciente
          JOIN valor_referencia vr  ON vr.id_estudio = se.id_estudio
                                   AND vr.sexo IN (p.sexo, 'A')
                                   AND date_part('year', age(s.fecha_solicitud, p.fecha_nacimiento))
                                       BETWEEN vr.edad_min AND vr.edad_max
         WHERE pr.id_procesamiento = NEW.id_procesamiento
         ORDER BY (vr.sexo = 'A')          -- primero el rango específico por sexo
         LIMIT 1;
        NEW.fuera_rango := (NEW.valor_numerico < v_min OR NEW.valor_numerico > v_max);
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_resultado_antes
    BEFORE INSERT OR UPDATE ON resultado
    FOR EACH ROW EXECUTE FUNCTION fn_resultado_antes();

-- ---------------------------------------------------------------------
-- T6. resultado (AFTER): auditoría. Cada versión queda en resultado_historial.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_resultado_auditoria() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_fecha timestamptz;
BEGIN
    IF TG_OP = 'INSERT' THEN
        v_fecha := COALESCE(NEW.fecha_validacion, NEW.fecha_resultado);
    ELSIF NEW.version = OLD.version THEN
        RETURN NEW;
    ELSIF NEW.fecha_validacion IS DISTINCT FROM OLD.fecha_validacion THEN
        v_fecha := NEW.fecha_validacion;
    ELSE
        v_fecha := now();
    END IF;
    INSERT INTO resultado_historial
        (id_resultado, version, operacion, valor_numerico, valor_texto, estado, motivo, usuario_bd, fecha_cambio)
    VALUES
        (NEW.id_resultado, NEW.version, TG_OP, NEW.valor_numerico, NEW.valor_texto, NEW.estado,
         NULLIF(current_setting('lab.motivo', true), ''),
         COALESCE(NEW.usuario_modifica, session_user), v_fecha);
    RETURN NEW;
END $$;

CREATE TRIGGER trg_resultado_auditoria
    AFTER INSERT OR UPDATE ON resultado
    FOR EACH ROW EXECUTE FUNCTION fn_resultado_auditoria();

-- ---------------------------------------------------------------------
-- T7. resultado (AFTER): al validar, el estudio queda 'validado', el
--     procesamiento 'terminado', y si ya no quedan estudios abiertos la
--     solicitud pasa a 'completada'.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_resultado_flujo() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_se  bigint;
    v_sol bigint;
BEGIN
    IF NEW.estado NOT IN ('validado','corregido') THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'UPDATE' AND OLD.estado IN ('validado','corregido') THEN
        RETURN NEW;                              -- ya estaba cerrado
    END IF;

    UPDATE procesamiento SET estado = 'terminado', fecha_fin = COALESCE(fecha_fin, NEW.fecha_resultado)
     WHERE id_procesamiento = NEW.id_procesamiento
    RETURNING id_solicitud_estudio INTO v_se;

    UPDATE solicitud_estudio SET estado = 'validado'
     WHERE id_solicitud_estudio = v_se
    RETURNING id_solicitud INTO v_sol;

    UPDATE muestra m SET estado = 'analizada'
      FROM solicitud_estudio_muestra sem
     WHERE sem.id_solicitud_estudio = v_se
       AND m.id_muestra = sem.id_muestra
       AND m.estado IN ('tomada','en_analisis')
       AND NOT EXISTS (SELECT 1 FROM solicitud_estudio_muestra s2
                         JOIN solicitud_estudio se2 ON se2.id_solicitud_estudio = s2.id_solicitud_estudio
                        WHERE s2.id_muestra = m.id_muestra
                          AND se2.estado NOT IN ('validado','cancelado'));

    UPDATE solicitud SET estado = 'completada'
     WHERE id_solicitud = v_sol
       AND NOT EXISTS (SELECT 1 FROM solicitud_estudio
                        WHERE id_solicitud = v_sol AND estado NOT IN ('validado','cancelado'));
    RETURN NEW;
END $$;

CREATE TRIGGER trg_resultado_flujo
    AFTER INSERT OR UPDATE OF estado ON resultado
    FOR EACH ROW EXECUTE FUNCTION fn_resultado_flujo();

-- ---------------------------------------------------------------------
-- T8. Los resultados y su historial no se borran ni se reescriben.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_bloquea_borrado() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'No se permite % en %: los resultados forman parte del historial clínico',
        TG_OP, TG_TABLE_NAME
        USING HINT = 'Para invalidar un resultado cambie su estado a ''anulado''.';
END $$;

CREATE TRIGGER trg_resultado_no_borrar
    BEFORE DELETE ON resultado
    FOR EACH ROW EXECUTE FUNCTION fn_bloquea_borrado();

CREATE TRIGGER trg_historial_inmutable
    BEFORE UPDATE OR DELETE ON resultado_historial
    FOR EACH ROW EXECUTE FUNCTION fn_bloquea_borrado();

-- ---------------------------------------------------------------------
-- Las funciones fijan su search_path: así funcionan igual sin importar el
-- search_path de la sesión que dispare el trigger (hallazgo de la prueba CP-21).
-- ---------------------------------------------------------------------
ALTER FUNCTION fn_paciente_valida_fecha() SET search_path = lab, public;
ALTER FUNCTION fn_equipo_historial()      SET search_path = lab, public;
ALTER FUNCTION fn_sem_actualiza_estado()  SET search_path = lab, public;
ALTER FUNCTION fn_procesamiento_valida()  SET search_path = lab, public;
ALTER FUNCTION fn_procesamiento_estado()  SET search_path = lab, public;
ALTER FUNCTION fn_resultado_antes()       SET search_path = lab, public;
ALTER FUNCTION fn_resultado_auditoria()   SET search_path = lab, public;
ALTER FUNCTION fn_resultado_flujo()       SET search_path = lab, public;
ALTER FUNCTION fn_bloquea_borrado()       SET search_path = lab, public;
