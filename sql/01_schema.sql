-- =====================================================================
-- 01_schema.sql
-- Laboratorio de análisis clínicos: tablas, llaves primarias y NOT NULL.
-- Las llaves foráneas, UNIQUE y CHECK se agregan en 02_constraints.sql
-- para documentarlas por separado.
-- =====================================================================

\set ON_ERROR_STOP on

-- Zona horaria del laboratorio (las fechas de la operación son locales).
SELECT format('ALTER DATABASE %I SET timezone TO %L', current_database(), 'America/Mexico_City') \gexec
SET timezone TO 'America/Mexico_City';

DROP SCHEMA IF EXISTS lab CASCADE;
CREATE SCHEMA lab;
SET search_path TO lab, public;

-- Extensión para restricciones de exclusión con rangos (valores de referencia
-- que no se traslapan por edad).
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;

-- ---------------------------------------------------------------------
-- Catálogos
-- ---------------------------------------------------------------------

CREATE TABLE paciente (
    id_paciente        integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    curp               char(18)     NOT NULL,
    nombre             varchar(60)  NOT NULL,
    apellido_paterno   varchar(60)  NOT NULL,
    apellido_materno   varchar(60),
    fecha_nacimiento   date         NOT NULL,
    sexo               char(1)      NOT NULL,
    telefono           varchar(15),
    email              varchar(120),
    direccion          varchar(200),
    fecha_registro     timestamptz  NOT NULL DEFAULT now(),
    activo             boolean      NOT NULL DEFAULT true
);
COMMENT ON TABLE paciente IS 'Datos generales del paciente. Nunca se borra físicamente: se marca activo = false.';

CREATE TABLE antecedente_paciente (
    id_antecedente     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_paciente        integer      NOT NULL,
    tipo               varchar(20)  NOT NULL,
    descripcion        varchar(250) NOT NULL,
    fecha_registro     timestamptz  NOT NULL DEFAULT now()
);
COMMENT ON TABLE antecedente_paciente IS 'Antecedentes relevantes para el laboratorio (alergias, enfermedades crónicas, medicamentos).';

CREATE TABLE medico (
    id_medico          integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cedula_profesional varchar(8)   NOT NULL,
    nombre             varchar(60)  NOT NULL,
    apellidos          varchar(120) NOT NULL,
    especialidad       varchar(60)  NOT NULL,
    telefono           varchar(15),
    email              varchar(120),
    activo             boolean      NOT NULL DEFAULT true
);

CREATE TABLE tipo_muestra (
    id_tipo_muestra    smallint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre             varchar(40)  NOT NULL,
    contenedor         varchar(60)  NOT NULL,
    volumen_ml         numeric(5,1)
);

CREATE TABLE estudio (
    id_estudio         smallint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    clave              varchar(10)  NOT NULL,
    nombre             varchar(100) NOT NULL,
    area               varchar(20)  NOT NULL,
    unidad             varchar(20),
    tipo_resultado     varchar(10)  NOT NULL DEFAULT 'numerico',
    tiempo_entrega_h   smallint     NOT NULL,
    precio             numeric(10,2) NOT NULL,
    requiere_ayuno     boolean      NOT NULL DEFAULT false,
    activo             boolean      NOT NULL DEFAULT true
);

CREATE TABLE valor_referencia (
    id_valor_ref       integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_estudio         smallint     NOT NULL,
    sexo               char(1)      NOT NULL DEFAULT 'A',   -- F, M o A (ambos)
    edad_min           smallint     NOT NULL DEFAULT 0,
    edad_max           smallint     NOT NULL DEFAULT 120,
    valor_min          numeric(12,4),
    valor_max          numeric(12,4),
    texto_referencia   varchar(100)
);
COMMENT ON TABLE valor_referencia IS 'Rangos normales por estudio, sexo y rango de edad.';

CREATE TABLE estudio_tipo_muestra (
    id_estudio         smallint     NOT NULL,
    id_tipo_muestra    smallint     NOT NULL,
    cantidad           smallint     NOT NULL DEFAULT 1,
    PRIMARY KEY (id_estudio, id_tipo_muestra)
);
COMMENT ON TABLE estudio_tipo_muestra IS 'Un estudio requiere una o más muestras (1..N).';

CREATE TABLE personal (
    id_personal        smallint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    numero_empleado    varchar(10)  NOT NULL,
    nombre             varchar(60)  NOT NULL,
    apellidos          varchar(120) NOT NULL,
    puesto             varchar(20)  NOT NULL,
    cedula_profesional varchar(8),
    activo             boolean      NOT NULL DEFAULT true
);

CREATE TABLE equipo (
    id_equipo          smallint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    numero_serie       varchar(30)  NOT NULL,
    nombre             varchar(80)  NOT NULL,
    marca              varchar(40)  NOT NULL,
    modelo             varchar(40)  NOT NULL,
    area               varchar(20)  NOT NULL,
    estado             varchar(15)  NOT NULL DEFAULT 'operativo',
    fecha_adquisicion  date         NOT NULL
);

CREATE TABLE equipo_estado_historial (
    id_historial       integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_equipo          smallint     NOT NULL,
    estado             varchar(15)  NOT NULL,
    fecha_inicio       timestamptz  NOT NULL DEFAULT now(),
    fecha_fin          timestamptz,
    motivo             varchar(200)
);
COMMENT ON TABLE equipo_estado_historial IS 'Periodos de cada estado del equipo (operativo, mantenimiento, fuera de servicio). Lo llena un trigger.';

CREATE TABLE estudio_equipo (
    id_estudio         smallint     NOT NULL,
    id_equipo          smallint     NOT NULL,
    PRIMARY KEY (id_estudio, id_equipo)
);
COMMENT ON TABLE estudio_equipo IS 'Qué equipos pueden procesar cada estudio (N:M).';

-- ---------------------------------------------------------------------
-- Transaccionales
-- ---------------------------------------------------------------------

CREATE TABLE solicitud (
    id_solicitud       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_paciente        integer      NOT NULL,
    id_medico          integer      NOT NULL,
    id_personal_registro smallint,
    fecha_solicitud    timestamptz  NOT NULL DEFAULT now(),
    estado             varchar(12)  NOT NULL DEFAULT 'registrada',
    observaciones      varchar(250)
);

CREATE TABLE solicitud_estudio (
    id_solicitud_estudio bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_solicitud       bigint       NOT NULL,
    id_estudio         smallint     NOT NULL,
    estado             varchar(15)  NOT NULL DEFAULT 'pendiente',
    precio             numeric(10,2) NOT NULL
);
COMMENT ON TABLE solicitud_estudio IS 'Resuelve la relación N:M entre solicitud y estudio. Cada renglón es un estudio a realizar.';

CREATE TABLE muestra (
    id_muestra         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo_barras      varchar(20)  NOT NULL,
    id_solicitud       bigint       NOT NULL,
    id_tipo_muestra    smallint     NOT NULL,
    id_personal_toma   smallint     NOT NULL,
    fecha_toma         timestamptz  NOT NULL DEFAULT now(),
    estado             varchar(12)  NOT NULL DEFAULT 'tomada',
    motivo_rechazo     varchar(200)
);

CREATE TABLE solicitud_estudio_muestra (
    id_solicitud_estudio bigint     NOT NULL,
    id_muestra         bigint       NOT NULL,
    PRIMARY KEY (id_solicitud_estudio, id_muestra)
);
COMMENT ON TABLE solicitud_estudio_muestra IS 'Qué muestra(s) se usan para cada estudio solicitado. Una muestra de sangre puede servir a varios estudios.';

CREATE TABLE procesamiento (
    id_procesamiento   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_solicitud_estudio bigint     NOT NULL,
    id_equipo          smallint,                 -- NULL en estudios manuales (microscopía)
    id_personal        smallint     NOT NULL,
    intento            smallint     NOT NULL DEFAULT 1,
    es_repeticion      boolean      GENERATED ALWAYS AS (intento > 1) STORED,
    motivo_repeticion  varchar(200),
    fecha_inicio       timestamptz  NOT NULL DEFAULT now(),
    fecha_fin          timestamptz,
    estado             varchar(10)  NOT NULL DEFAULT 'en_curso'
);
COMMENT ON TABLE procesamiento IS 'Cada ejecución de un análisis. Una repetición es un nuevo renglón con intento + 1.';

CREATE TABLE resultado (
    id_resultado       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_procesamiento   bigint       NOT NULL,
    valor_numerico     numeric(12,4),
    valor_texto        varchar(250),
    unidad             varchar(20),
    fuera_rango        boolean,
    estado             varchar(10)  NOT NULL DEFAULT 'preliminar',
    id_personal_valida smallint,
    fecha_resultado    timestamptz  NOT NULL DEFAULT now(),
    fecha_validacion   timestamptz,
    version            integer      NOT NULL DEFAULT 1,
    usuario_modifica   name                      -- lo llena el trigger con el usuario real
);

CREATE TABLE resultado_historial (
    id_historial       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_resultado       bigint       NOT NULL,
    version            integer      NOT NULL,
    operacion          varchar(6)   NOT NULL,
    valor_numerico     numeric(12,4),
    valor_texto        varchar(250),
    estado             varchar(10)  NOT NULL,
    motivo             varchar(200),
    usuario_bd         name         NOT NULL DEFAULT current_user,
    fecha_cambio       timestamptz  NOT NULL DEFAULT now()
);
COMMENT ON TABLE resultado_historial IS 'Auditoría de cada versión de un resultado. Solo la escribe un trigger.';
