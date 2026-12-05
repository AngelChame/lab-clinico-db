-- =====================================================================
-- 03_indexes.sql
-- Índices secundarios. Las PK y UNIQUE ya crean su propio índice:
--   uq_se_solicitud_estudio (id_solicitud, id_estudio) sirve a la FK id_solicitud
--   uq_proc_intento (id_solicitud_estudio, intento)    sirve a la FK id_solicitud_estudio
--   uq_resultado_proc (id_procesamiento)               sirve a la FK id_procesamiento
-- Cada índice indica la consulta (Q1..Q8, ver tests) a la que sirve.
-- =====================================================================

\set ON_ERROR_STOP on
SET search_path TO lab, public;

-- Q1/Q7 Historial de estudios y de resultados de un paciente.
CREATE INDEX ix_solicitud_paciente_fecha ON solicitud (id_paciente, fecha_solicitud DESC);

-- Q2 Estudios solicitados por un médico (normalmente en un rango de fechas).
CREATE INDEX ix_solicitud_medico_fecha ON solicitud (id_medico, fecha_solicitud DESC);

-- Q8 Estudios realizados en un periodo. Reportes diarios / mensuales.
CREATE INDEX ix_solicitud_fecha ON solicitud (fecha_solicitud);

-- FK y estadísticas por tipo de estudio.
CREATE INDEX ix_se_estudio ON solicitud_estudio (id_estudio);

-- Q4 Estudios pendientes de procesamiento. Índice PARCIAL: solo los renglones
-- que aún no se procesan (una fracción mínima de la tabla).
CREATE INDEX ix_se_pendientes ON solicitud_estudio (id_solicitud)
    WHERE estado IN ('pendiente','muestra_tomada');

-- FK muestra -> solicitud.
CREATE INDEX ix_muestra_solicitud ON muestra (id_solicitud);

-- Q5 Muestras pendientes de análisis (parcial).
CREATE INDEX ix_muestra_pendiente ON muestra (fecha_toma)
    WHERE estado IN ('tomada','en_analisis');

-- Búsqueda inversa: qué estudios usan una muestra.
CREATE INDEX ix_sem_muestra ON solicitud_estudio_muestra (id_muestra);

-- Q6 Estudios realizados por cada equipo (y en un periodo).
CREATE INDEX ix_proc_equipo_fecha ON procesamiento (id_equipo, fecha_inicio);

-- FK procesamiento -> personal (productividad por técnico).
CREATE INDEX ix_proc_personal ON procesamiento (id_personal);

-- Auditoría: versiones de un resultado.
CREATE INDEX ix_rh_resultado ON resultado_historial (id_resultado, version);

-- Recepción: búsqueda de paciente por apellidos y nombre sin distinguir mayúsculas.
CREATE INDEX ix_paciente_nombre ON paciente (lower(apellido_paterno), lower(apellido_materno), lower(nombre));

-- FK antecedentes.
CREATE INDEX ix_antecedente_paciente ON antecedente_paciente (id_paciente);

-- Historial de estados por equipo.
CREATE INDEX ix_eeh_equipo ON equipo_estado_historial (id_equipo, fecha_inicio DESC);

-- Búsqueda inversa N:M: qué estudios procesa un equipo.
CREATE INDEX ix_ee_equipo ON estudio_equipo (id_equipo);
