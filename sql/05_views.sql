-- =====================================================================
-- 05_views.sql
-- Vistas para las consultas del caso y para el rol de solo lectura.
-- =====================================================================

\set ON_ERROR_STOP on
SET search_path TO lab, public;

-- Detalle de cada estudio solicitado: base de Q1, Q2 y Q8.
CREATE OR REPLACE VIEW v_estudio_solicitado AS
SELECT s.id_solicitud, s.fecha_solicitud, s.estado AS estado_solicitud,
       p.id_paciente, p.curp,
       p.nombre || ' ' || p.apellido_paterno || COALESCE(' ' || p.apellido_materno, '') AS paciente,
       m.id_medico, m.nombre || ' ' || m.apellidos AS medico, m.especialidad,
       se.id_solicitud_estudio, e.id_estudio, e.clave, e.nombre AS estudio, e.area,
       se.estado AS estado_estudio, se.precio
FROM solicitud s
JOIN paciente p           ON p.id_paciente = s.id_paciente
JOIN medico m             ON m.id_medico = s.id_medico
JOIN solicitud_estudio se ON se.id_solicitud = s.id_solicitud
JOIN estudio e            ON e.id_estudio = se.id_estudio;

-- Q3 / Q7: resultados con su referencia y el intento que los produjo.
CREATE OR REPLACE VIEW v_resultado_detalle AS
SELECT s.id_solicitud, s.fecha_solicitud, s.id_paciente,
       se.id_solicitud_estudio, e.clave, e.nombre AS estudio,
       pr.id_procesamiento, pr.intento, pr.es_repeticion, pr.motivo_repeticion,
       eq.nombre AS equipo,
       r.id_resultado, r.valor_numerico, r.valor_texto, r.unidad, r.fuera_rango,
       r.estado AS estado_resultado, r.version, r.fecha_resultado, r.fecha_validacion
FROM resultado r
JOIN procesamiento pr     ON pr.id_procesamiento = r.id_procesamiento
JOIN solicitud_estudio se ON se.id_solicitud_estudio = pr.id_solicitud_estudio
JOIN solicitud s          ON s.id_solicitud = se.id_solicitud
JOIN estudio e            ON e.id_estudio = se.id_estudio
LEFT JOIN equipo eq       ON eq.id_equipo = pr.id_equipo;

-- Q4: estudios pendientes de procesamiento (sin resultado validado), con
-- horas de espera y si ya tienen muestra.
CREATE OR REPLACE VIEW v_estudios_pendientes AS
SELECT se.id_solicitud_estudio, s.id_solicitud, s.fecha_solicitud, e.clave, e.nombre AS estudio, e.area,
       se.estado,
       EXISTS (SELECT 1 FROM solicitud_estudio_muestra sem
                WHERE sem.id_solicitud_estudio = se.id_solicitud_estudio) AS tiene_muestra,
       round(extract(epoch FROM now() - s.fecha_solicitud) / 3600, 1) AS horas_espera,
       e.tiempo_entrega_h
FROM solicitud_estudio se
JOIN solicitud s ON s.id_solicitud = se.id_solicitud
JOIN estudio e   ON e.id_estudio = se.id_estudio
WHERE se.estado IN ('pendiente','muestra_tomada');

-- Requerimiento adicional: estudios pendientes cuya muestra YA fue tomada.
CREATE OR REPLACE VIEW v_pendientes_con_muestra AS
SELECT se.id_solicitud_estudio, s.id_solicitud, e.clave, e.nombre AS estudio,
       m.codigo_barras, tm.nombre AS tipo_muestra, m.fecha_toma,
       round(extract(epoch FROM now() - m.fecha_toma) / 3600, 1) AS horas_desde_toma,
       se.estado
FROM solicitud_estudio se
JOIN solicitud s                    ON s.id_solicitud = se.id_solicitud
JOIN estudio e                      ON e.id_estudio = se.id_estudio
JOIN solicitud_estudio_muestra sem  ON sem.id_solicitud_estudio = se.id_solicitud_estudio
JOIN muestra m                      ON m.id_muestra = sem.id_muestra
JOIN tipo_muestra tm                ON tm.id_tipo_muestra = m.id_tipo_muestra
WHERE se.estado IN ('muestra_tomada','en_proceso')
  AND m.estado <> 'rechazada';

-- Q5: muestras pendientes de análisis.
CREATE OR REPLACE VIEW v_muestras_pendientes AS
SELECT m.id_muestra, m.codigo_barras, tm.nombre AS tipo_muestra, m.estado, m.fecha_toma,
       s.id_solicitud, p.curp,
       (SELECT string_agg(e.clave, ', ' ORDER BY e.clave)
          FROM solicitud_estudio_muestra sem
          JOIN solicitud_estudio se ON se.id_solicitud_estudio = sem.id_solicitud_estudio
          JOIN estudio e ON e.id_estudio = se.id_estudio
         WHERE sem.id_muestra = m.id_muestra) AS estudios
FROM muestra m
JOIN tipo_muestra tm ON tm.id_tipo_muestra = m.id_tipo_muestra
JOIN solicitud s     ON s.id_solicitud = m.id_solicitud
JOIN paciente p      ON p.id_paciente = s.id_paciente
WHERE m.estado IN ('tomada','en_analisis');

-- Estado actual de los equipos y desde cuándo.
CREATE OR REPLACE VIEW v_equipo_estado AS
SELECT eq.id_equipo, eq.nombre, eq.marca, eq.modelo, eq.area, eq.estado,
       h.fecha_inicio AS estado_desde, h.motivo
FROM equipo eq
LEFT JOIN equipo_estado_historial h ON h.id_equipo = eq.id_equipo AND h.fecha_fin IS NULL;

-- Vista para el médico: solo resultados validados, sin datos de contacto.
CREATE OR REPLACE VIEW v_resultados_medico AS
SELECT s.id_solicitud, s.id_medico, s.fecha_solicitud, p.curp,
       p.nombre || ' ' || p.apellido_paterno AS paciente,
       e.nombre AS estudio, r.valor_numerico, r.valor_texto, r.unidad, r.fuera_rango,
       r.estado, r.fecha_validacion
FROM resultado r
JOIN procesamiento pr     ON pr.id_procesamiento = r.id_procesamiento
JOIN solicitud_estudio se ON se.id_solicitud_estudio = pr.id_solicitud_estudio
JOIN solicitud s          ON s.id_solicitud = se.id_solicitud
JOIN paciente p           ON p.id_paciente = s.id_paciente
JOIN estudio e            ON e.id_estudio = se.id_estudio
WHERE r.estado IN ('validado','corregido');
