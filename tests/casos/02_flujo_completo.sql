-- CP-02 Flujo completo de punta a punta
-- Grupo:       Datos válidos (registro, actualización, relaciones entre entidades)
-- Escenario:   Un paciente nuevo pide biometría (hemoglobina), glucosa y colesterol. Se toman
--              las muestras, se procesan, se capturan y se validan los resultados.
-- Entrada:     Paciente PEGA900101HCSRRN09 (M, 36 años), médico 3; Hb 14.2, glucosa 126, colesterol 185.
-- Operaciones: recepción (u_recepcion) registra solicitud, estudios y muestras; técnico
--              (u_tecnico) registra procesamiento, resultados y validación.
-- Esperado:    Los triggers avanzan los estados: pendiente -> muestra_tomada -> en_proceso -> validado;
--              la solicitud termina 'completada'; glucosa 126 queda fuera_rango = true;
--              cada resultado tiene 2 versiones en resultado_historial.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

-- 1. Recepción
SET ROLE u_recepcion;
INSERT INTO paciente (curp, nombre, apellido_paterno, apellido_materno, fecha_nacimiento, sexo)
VALUES ('PEGA900101HCSRRN09', 'Ángel', 'Pérez', 'García', '1990-01-01', 'M')
RETURNING id_paciente \gset

INSERT INTO solicitud (id_paciente, id_medico, id_personal_registro)
VALUES (:id_paciente, 3, 11) RETURNING id_solicitud \gset

INSERT INTO solicitud_estudio (id_solicitud, id_estudio, precio)
SELECT :id_solicitud, id_estudio, precio FROM estudio WHERE clave IN ('HEM01','QC01','QC02');

SELECT 'tras registrar' AS paso, se.id_solicitud_estudio, e.clave, se.estado, s.estado AS estado_solicitud
FROM solicitud_estudio se JOIN estudio e USING (id_estudio) JOIN solicitud s USING (id_solicitud)
WHERE se.id_solicitud = :id_solicitud ORDER BY e.clave;

-- 2. Toma de muestras: una por tipo de muestra requerido (EDTA, fluoruro, suero)
INSERT INTO muestra (codigo_barras, id_solicitud, id_tipo_muestra, id_personal_toma)
SELECT 'CP02-' || t.id_tipo_muestra, :id_solicitud, t.id_tipo_muestra, 9
FROM (SELECT DISTINCT etm.id_tipo_muestra
        FROM solicitud_estudio se JOIN estudio_tipo_muestra etm USING (id_estudio)
       WHERE se.id_solicitud = :id_solicitud) t;

INSERT INTO solicitud_estudio_muestra (id_solicitud_estudio, id_muestra)
SELECT se.id_solicitud_estudio, m.id_muestra
FROM solicitud_estudio se
JOIN estudio_tipo_muestra etm USING (id_estudio)
JOIN muestra m ON m.id_solicitud = se.id_solicitud AND m.id_tipo_muestra = etm.id_tipo_muestra
WHERE se.id_solicitud = :id_solicitud;

SELECT 'tras tomar muestras' AS paso, e.clave, se.estado, s.estado AS estado_solicitud
FROM solicitud_estudio se JOIN estudio e USING (id_estudio) JOIN solicitud s USING (id_solicitud)
WHERE se.id_solicitud = :id_solicitud ORDER BY e.clave;
RESET ROLE;

-- 3. Técnico: procesa en el primer equipo operativo autorizado para cada estudio
SET ROLE u_tecnico;
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal)
SELECT se.id_solicitud_estudio,
       (SELECT min(ee.id_equipo) FROM estudio_equipo ee JOIN equipo q USING (id_equipo)
         WHERE ee.id_estudio = se.id_estudio AND q.estado = 'operativo'),
       2
FROM solicitud_estudio se WHERE se.id_solicitud = :id_solicitud;

INSERT INTO resultado (id_procesamiento, valor_numerico, unidad)
SELECT p.id_procesamiento,
       CASE e.clave WHEN 'HEM01' THEN 14.2 WHEN 'QC01' THEN 126 WHEN 'QC02' THEN 185 END,
       e.unidad
FROM procesamiento p JOIN solicitud_estudio se USING (id_solicitud_estudio) JOIN estudio e USING (id_estudio)
WHERE se.id_solicitud = :id_solicitud;

SELECT 'resultado preliminar' AS paso, clave, equipo, valor_numerico, unidad, fuera_rango, estado_resultado, version
FROM v_resultado_detalle WHERE id_solicitud = :id_solicitud ORDER BY clave;

-- 4. Validación por el químico (id 7)
UPDATE resultado r SET estado = 'validado', id_personal_valida = 7, fecha_validacion = now()
FROM procesamiento p JOIN solicitud_estudio se USING (id_solicitud_estudio)
WHERE r.id_procesamiento = p.id_procesamiento AND se.id_solicitud = :id_solicitud;
RESET ROLE;

SELECT 'tras validar' AS paso, e.clave, se.estado, s.estado AS estado_solicitud
FROM solicitud_estudio se JOIN estudio e USING (id_estudio) JOIN solicitud s USING (id_solicitud)
WHERE se.id_solicitud = :id_solicitud ORDER BY e.clave;

SELECT codigo_barras, estado FROM muestra WHERE id_solicitud = :id_solicitud ORDER BY 1;

SELECT d.clave, h.version, h.operacion, h.valor_numerico, h.estado, h.usuario_bd
FROM resultado_historial h JOIN v_resultado_detalle d USING (id_resultado)
WHERE d.id_solicitud = :id_solicitud ORDER BY d.clave, h.version;

ROLLBACK;
