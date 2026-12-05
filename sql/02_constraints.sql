-- =====================================================================
-- 02_constraints.sql
-- Llaves foráneas, UNIQUE, CHECK y EXCLUDE.
-- Todas las FK usan ON DELETE RESTRICT: el historial nunca se pierde por un
-- borrado en cascada. Para "dar de baja" se usa la columna activo.
-- =====================================================================

\set ON_ERROR_STOP on
SET search_path TO lab, public;

-- ---------------- paciente ----------------
ALTER TABLE paciente
    ADD CONSTRAINT uq_paciente_curp UNIQUE (curp),
    ADD CONSTRAINT ck_paciente_curp_formato
        CHECK (curp ~ '^[A-Z]{4}[0-9]{6}[HM][A-Z]{5}[A-Z0-9][0-9]$'),
    ADD CONSTRAINT ck_paciente_sexo CHECK (sexo IN ('F','M')),
    ADD CONSTRAINT ck_paciente_fecha_nac CHECK (fecha_nacimiento >= DATE '1900-01-01'),
    ADD CONSTRAINT ck_paciente_email CHECK (email IS NULL OR email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
    ADD CONSTRAINT ck_paciente_telefono CHECK (telefono IS NULL OR telefono ~ '^[0-9]{10}$');
-- La fecha de nacimiento futura se valida con un trigger (current_date no es inmutable).

ALTER TABLE antecedente_paciente
    ADD CONSTRAINT fk_antecedente_paciente FOREIGN KEY (id_paciente)
        REFERENCES paciente (id_paciente) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_antecedente_tipo
        CHECK (tipo IN ('alergia','enfermedad_cronica','medicamento','cirugia','embarazo','otro'));

-- ---------------- medico ----------------
ALTER TABLE medico
    ADD CONSTRAINT uq_medico_cedula UNIQUE (cedula_profesional),
    ADD CONSTRAINT ck_medico_cedula CHECK (cedula_profesional ~ '^[0-9]{7,8}$');

-- ---------------- tipo_muestra ----------------
ALTER TABLE tipo_muestra
    ADD CONSTRAINT uq_tipo_muestra_nombre UNIQUE (nombre),
    ADD CONSTRAINT ck_tipo_muestra_volumen CHECK (volumen_ml IS NULL OR volumen_ml > 0);

-- ---------------- estudio ----------------
ALTER TABLE estudio
    ADD CONSTRAINT uq_estudio_clave UNIQUE (clave),
    ADD CONSTRAINT ck_estudio_area CHECK (area IN
        ('hematologia','quimica_clinica','inmunologia','hormonas','uroanalisis','microbiologia','coagulacion')),
    ADD CONSTRAINT ck_estudio_tipo_resultado CHECK (tipo_resultado IN ('numerico','texto')),
    ADD CONSTRAINT ck_estudio_tiempo CHECK (tiempo_entrega_h BETWEEN 1 AND 720),
    ADD CONSTRAINT ck_estudio_precio CHECK (precio >= 0);

-- ---------------- valor_referencia ----------------
ALTER TABLE valor_referencia
    ADD CONSTRAINT fk_valor_ref_estudio FOREIGN KEY (id_estudio)
        REFERENCES estudio (id_estudio) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_valor_ref_sexo CHECK (sexo IN ('F','M','A')),
    ADD CONSTRAINT ck_valor_ref_edades CHECK (edad_min >= 0 AND edad_max <= 120 AND edad_min <= edad_max),
    ADD CONSTRAINT ck_valor_ref_rango CHECK (valor_min IS NULL OR valor_max IS NULL OR valor_min < valor_max),
    ADD CONSTRAINT ck_valor_ref_contenido CHECK (valor_min IS NOT NULL OR valor_max IS NOT NULL OR texto_referencia IS NOT NULL),
    -- Para un mismo estudio y sexo no pueden traslaparse los rangos de edad.
    ADD CONSTRAINT ex_valor_ref_sin_traslape EXCLUDE USING gist (
        id_estudio WITH =,
        sexo WITH =,
        int4range(edad_min, edad_max, '[]') WITH &&);

-- ---------------- estudio_tipo_muestra ----------------
ALTER TABLE estudio_tipo_muestra
    ADD CONSTRAINT fk_etm_estudio FOREIGN KEY (id_estudio) REFERENCES estudio (id_estudio) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_etm_tipo FOREIGN KEY (id_tipo_muestra) REFERENCES tipo_muestra (id_tipo_muestra) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_etm_cantidad CHECK (cantidad BETWEEN 1 AND 5);

-- ---------------- personal ----------------
ALTER TABLE personal
    ADD CONSTRAINT uq_personal_numero UNIQUE (numero_empleado),
    ADD CONSTRAINT ck_personal_puesto CHECK (puesto IN
        ('quimico','tecnico_laboratorio','flebotomista','recepcionista')),
    -- Un químico (quien valida resultados) debe tener cédula.
    ADD CONSTRAINT ck_personal_quimico_cedula CHECK (puesto <> 'quimico' OR cedula_profesional IS NOT NULL);

-- ---------------- equipo ----------------
ALTER TABLE equipo
    ADD CONSTRAINT uq_equipo_serie UNIQUE (numero_serie),
    ADD CONSTRAINT ck_equipo_estado CHECK (estado IN ('operativo','mantenimiento','fuera_servicio','baja')),
    ADD CONSTRAINT ck_equipo_area CHECK (area IN
        ('hematologia','quimica_clinica','inmunologia','hormonas','uroanalisis','microbiologia','coagulacion'));

ALTER TABLE equipo_estado_historial
    ADD CONSTRAINT fk_eeh_equipo FOREIGN KEY (id_equipo) REFERENCES equipo (id_equipo) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_eeh_estado CHECK (estado IN ('operativo','mantenimiento','fuera_servicio','baja')),
    ADD CONSTRAINT ck_eeh_fechas CHECK (fecha_fin IS NULL OR fecha_fin > fecha_inicio);

ALTER TABLE estudio_equipo
    ADD CONSTRAINT fk_ee_estudio FOREIGN KEY (id_estudio) REFERENCES estudio (id_estudio) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_ee_equipo FOREIGN KEY (id_equipo) REFERENCES equipo (id_equipo) ON DELETE RESTRICT;

-- ---------------- solicitud ----------------
ALTER TABLE solicitud
    ADD CONSTRAINT fk_solicitud_paciente FOREIGN KEY (id_paciente) REFERENCES paciente (id_paciente) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_solicitud_medico FOREIGN KEY (id_medico) REFERENCES medico (id_medico) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_solicitud_personal FOREIGN KEY (id_personal_registro) REFERENCES personal (id_personal) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_solicitud_estado CHECK (estado IN ('registrada','en_proceso','completada','cancelada'));

ALTER TABLE solicitud_estudio
    ADD CONSTRAINT fk_se_solicitud FOREIGN KEY (id_solicitud) REFERENCES solicitud (id_solicitud) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_se_estudio FOREIGN KEY (id_estudio) REFERENCES estudio (id_estudio) ON DELETE RESTRICT,
    ADD CONSTRAINT uq_se_solicitud_estudio UNIQUE (id_solicitud, id_estudio),
    ADD CONSTRAINT ck_se_estado CHECK (estado IN ('pendiente','muestra_tomada','en_proceso','validado','cancelado')),
    ADD CONSTRAINT ck_se_precio CHECK (precio >= 0);

-- ---------------- muestra ----------------
ALTER TABLE muestra
    ADD CONSTRAINT uq_muestra_codigo UNIQUE (codigo_barras),
    ADD CONSTRAINT fk_muestra_solicitud FOREIGN KEY (id_solicitud) REFERENCES solicitud (id_solicitud) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_muestra_tipo FOREIGN KEY (id_tipo_muestra) REFERENCES tipo_muestra (id_tipo_muestra) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_muestra_personal FOREIGN KEY (id_personal_toma) REFERENCES personal (id_personal) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_muestra_estado CHECK (estado IN ('tomada','en_analisis','analizada','rechazada')),
    ADD CONSTRAINT ck_muestra_rechazo CHECK (estado <> 'rechazada' OR motivo_rechazo IS NOT NULL);

ALTER TABLE solicitud_estudio_muestra
    ADD CONSTRAINT fk_sem_se FOREIGN KEY (id_solicitud_estudio) REFERENCES solicitud_estudio (id_solicitud_estudio) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_sem_muestra FOREIGN KEY (id_muestra) REFERENCES muestra (id_muestra) ON DELETE RESTRICT;

-- ---------------- procesamiento ----------------
ALTER TABLE procesamiento
    ADD CONSTRAINT fk_proc_se FOREIGN KEY (id_solicitud_estudio) REFERENCES solicitud_estudio (id_solicitud_estudio) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_proc_equipo FOREIGN KEY (id_equipo) REFERENCES equipo (id_equipo) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_proc_personal FOREIGN KEY (id_personal) REFERENCES personal (id_personal) ON DELETE RESTRICT,
    ADD CONSTRAINT uq_proc_intento UNIQUE (id_solicitud_estudio, intento),
    ADD CONSTRAINT ck_proc_intento CHECK (intento BETWEEN 1 AND 5),
    ADD CONSTRAINT ck_proc_motivo_repeticion CHECK (intento = 1 OR motivo_repeticion IS NOT NULL),
    ADD CONSTRAINT ck_proc_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_inicio),
    ADD CONSTRAINT ck_proc_estado CHECK (estado IN ('en_curso','terminado','fallido'));

-- ---------------- resultado ----------------
ALTER TABLE resultado
    ADD CONSTRAINT fk_resultado_proc FOREIGN KEY (id_procesamiento) REFERENCES procesamiento (id_procesamiento) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_resultado_valida FOREIGN KEY (id_personal_valida) REFERENCES personal (id_personal) ON DELETE RESTRICT,
    ADD CONSTRAINT uq_resultado_proc UNIQUE (id_procesamiento),
    ADD CONSTRAINT ck_resultado_valor CHECK (valor_numerico IS NOT NULL OR valor_texto IS NOT NULL),
    ADD CONSTRAINT ck_resultado_estado CHECK (estado IN ('preliminar','validado','corregido','anulado')),
    ADD CONSTRAINT ck_resultado_validacion CHECK (
        estado NOT IN ('validado','corregido') OR (id_personal_valida IS NOT NULL AND fecha_validacion IS NOT NULL)),
    ADD CONSTRAINT ck_resultado_version CHECK (version >= 1);

ALTER TABLE resultado_historial
    ADD CONSTRAINT fk_rh_resultado FOREIGN KEY (id_resultado) REFERENCES resultado (id_resultado) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_rh_operacion CHECK (operacion IN ('INSERT','UPDATE'));
