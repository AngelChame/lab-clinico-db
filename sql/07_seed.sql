-- =====================================================================
-- 07_seed.sql
-- Datos iniciales y un año de operación simulada.
--   Catálogos: 100 estudios, 10 tipos de muestra, 15 equipos, 50 médicos,
--              12 empleados (10 técnicos/químicos/flebotomistas + 2 recepción).
--   Pacientes: 5,000 iniciales + 40 nuevos por día durante 365 días.
--   Operación: ~150 solicitudes diarias durante 365 días (hasta hoy).
--
-- Carga masiva: se desactivan SOLO los triggers de usuario (las FK siguen
-- activas) y los estados, la bandera fuera_rango y el historial se calculan
-- en bloque. Al final los triggers se vuelven a activar.
-- Las fechas son relativas a current_date: siempre hay datos "de hoy".
-- =====================================================================

\set ON_ERROR_STOP on
SET search_path TO lab, public;
\timing on

BEGIN;

SELECT setseed(0.2773);

ALTER TABLE paciente                  DISABLE TRIGGER USER;
ALTER TABLE equipo                    DISABLE TRIGGER USER;
ALTER TABLE solicitud_estudio_muestra DISABLE TRIGGER USER;
ALTER TABLE procesamiento             DISABLE TRIGGER USER;
ALTER TABLE resultado                 DISABLE TRIGGER USER;
ALTER TABLE resultado_historial       DISABLE TRIGGER USER;

-- ---------------------------------------------------------------------
-- Catálogo: tipos de muestra
-- ---------------------------------------------------------------------
INSERT INTO tipo_muestra (nombre, contenedor, volumen_ml) VALUES
 ('Sangre total EDTA',         'Tubo tapón lila',               4.0),   -- 1
 ('Suero',                     'Tubo tapón rojo/amarillo',      5.0),   -- 2
 ('Plasma citratado',          'Tubo tapón azul',               2.7),   -- 3
 ('Plasma con fluoruro',       'Tubo tapón gris',               2.0),   -- 4
 ('Orina',                     'Frasco estéril',               50.0),   -- 5
 ('Orina de 24 horas',         'Contenedor de 3 L',          3000.0),   -- 6
 ('Heces',                     'Frasco con cucharilla',         NULL),  -- 7
 ('Hisopo de exudado',         'Hisopo con medio de transporte',NULL),  -- 8
 ('Esputo',                    'Frasco estéril boca ancha',     NULL),  -- 9
 ('Sangre para hemocultivo',   'Frasco de hemocultivo',        10.0);   -- 10

-- ---------------------------------------------------------------------
-- Catálogo: 100 estudios con su valor de referencia general y su muestra
-- ---------------------------------------------------------------------
CREATE TEMP TABLE tmp_cat (
    id smallint, clave text, nombre text, area text, unidad text, tipo text,
    vmin numeric, vmax numeric, texto text, horas smallint, precio numeric,
    ayuno boolean, muestra smallint, cantidad smallint);

INSERT INTO tmp_cat VALUES
 (  1,'HEM01','Hemoglobina','hematologia','g/dL','numerico',NULL,NULL,NULL,4,60,false,1,1),
 (  2,'HEM02','Hematocrito','hematologia','%','numerico',NULL,NULL,NULL,4,60,false,1,1),
 (  3,'HEM03','Recuento de eritrocitos','hematologia','10^6/uL','numerico',4.0,5.9,NULL,4,60,false,1,1),
 (  4,'HEM04','Recuento de leucocitos','hematologia','10^3/uL','numerico',4.5,11.0,NULL,4,60,false,1,1),
 (  5,'HEM05','Recuento de plaquetas','hematologia','10^3/uL','numerico',150,450,NULL,4,60,false,1,1),
 (  6,'QC01','Glucosa en ayuno','quimica_clinica','mg/dL','numerico',70,99,NULL,4,70,true,4,1),
 (  7,'QC02','Colesterol total','quimica_clinica','mg/dL','numerico',120,200,NULL,6,90,true,2,1),
 (  8,'QC03','Triglicéridos','quimica_clinica','mg/dL','numerico',40,150,NULL,6,90,true,2,1),
 (  9,'QC04','Creatinina','quimica_clinica','mg/dL','numerico',NULL,NULL,NULL,6,80,false,2,1),
 ( 10,'QC05','Urea','quimica_clinica','mg/dL','numerico',15,45,NULL,6,80,false,2,1),
 ( 11,'QC06','Ácido úrico','quimica_clinica','mg/dL','numerico',NULL,NULL,NULL,6,80,false,2,1),
 ( 12,'QC07','Hemoglobina glucosilada A1c','quimica_clinica','%','numerico',4.0,5.6,NULL,24,250,false,1,1),
 ( 13,'QC08','Colesterol HDL','quimica_clinica','mg/dL','numerico',40,60,NULL,6,110,true,2,1),
 ( 14,'QC09','Colesterol LDL','quimica_clinica','mg/dL','numerico',50,130,NULL,6,110,true,2,1),
 ( 15,'HEM06','Volumen corpuscular medio','hematologia','fL','numerico',80,100,NULL,4,40,false,1,1),
 ( 16,'HEM07','Hemoglobina corpuscular media','hematologia','pg','numerico',27,33,NULL,4,40,false,1,1),
 ( 17,'HEM08','Neutrófilos','hematologia','%','numerico',40,70,NULL,4,40,false,1,1),
 ( 18,'HEM09','Linfocitos','hematologia','%','numerico',20,40,NULL,4,40,false,1,1),
 ( 19,'QC10','Aspartato aminotransferasa (TGO)','quimica_clinica','U/L','numerico',10,40,NULL,6,95,false,2,1),
 ( 20,'QC11','Alanina aminotransferasa (TGP)','quimica_clinica','U/L','numerico',7,56,NULL,6,95,false,2,1),
 ( 21,'HOR01','Hormona estimulante de tiroides (TSH)','hormonas','uUI/mL','numerico',0.4,4.0,NULL,24,220,false,2,1),
 ( 22,'HOR02','Tiroxina libre (T4L)','hormonas','ng/dL','numerico',0.8,1.8,NULL,24,220,false,2,1),
 ( 23,'URO01','Examen general de orina','uroanalisis',NULL,'texto',NULL,NULL,'Sin alteraciones',4,90,false,5,1),
 ( 24,'INM01','Proteína C reactiva','inmunologia','mg/L','numerico',0,5,NULL,6,150,false,2,1),
 ( 25,'QC12','Fosfatasa alcalina','quimica_clinica','U/L','numerico',44,147,NULL,6,95,false,2,1),
 ( 26,'QC13','Gamma glutamil transferasa','quimica_clinica','U/L','numerico',9,48,NULL,6,110,false,2,1),
 ( 27,'QC14','Bilirrubina total','quimica_clinica','mg/dL','numerico',0.1,1.2,NULL,6,80,false,2,1),
 ( 28,'QC15','Bilirrubina directa','quimica_clinica','mg/dL','numerico',0,0.3,NULL,6,80,false,2,1),
 ( 29,'QC16','Proteínas totales','quimica_clinica','g/dL','numerico',6.0,8.3,NULL,6,80,false,2,1),
 ( 30,'QC17','Albúmina','quimica_clinica','g/dL','numerico',3.5,5.0,NULL,6,80,false,2,1),
 ( 31,'QC18','Sodio','quimica_clinica','mmol/L','numerico',135,145,NULL,4,90,false,2,1),
 ( 32,'QC19','Potasio','quimica_clinica','mmol/L','numerico',3.5,5.1,NULL,4,90,false,2,1),
 ( 33,'QC20','Cloro','quimica_clinica','mmol/L','numerico',98,107,NULL,4,90,false,2,1),
 ( 34,'QC21','Calcio','quimica_clinica','mg/dL','numerico',8.5,10.5,NULL,6,90,false,2,1),
 ( 35,'QC22','Fósforo','quimica_clinica','mg/dL','numerico',2.5,4.5,NULL,6,90,false,2,1),
 ( 36,'QC23','Magnesio','quimica_clinica','mg/dL','numerico',1.7,2.2,NULL,6,110,false,2,1),
 ( 37,'COA01','Tiempo de protrombina','coagulacion','s','numerico',11,13.5,NULL,4,120,false,3,1),
 ( 38,'COA02','INR','coagulacion',NULL,'numerico',0.8,1.2,NULL,4,60,false,3,1),
 ( 39,'COA03','Tiempo de tromboplastina parcial activada','coagulacion','s','numerico',25,35,NULL,4,120,false,3,1),
 ( 40,'COA04','Fibrinógeno','coagulacion','mg/dL','numerico',200,400,NULL,6,180,false,3,1),
 ( 41,'HEM10','Velocidad de sedimentación globular','hematologia','mm/h','numerico',0,20,NULL,4,70,false,1,1),
 ( 42,'HEM11','Reticulocitos','hematologia','%','numerico',0.5,2.5,NULL,6,110,false,1,1),
 ( 43,'HEM12','Grupo sanguíneo y factor Rh','hematologia',NULL,'texto',NULL,NULL,'Informativo',4,90,false,1,1),
 ( 44,'HEM13','Frotis de sangre periférica','hematologia',NULL,'texto',NULL,NULL,'Morfología normal',24,150,false,1,1),
 ( 45,'QC24','Hierro sérico','quimica_clinica','ug/dL','numerico',60,170,NULL,24,150,true,2,1),
 ( 46,'QC25','Capacidad total de fijación de hierro','quimica_clinica','ug/dL','numerico',240,450,NULL,24,150,true,2,1),
 ( 47,'QC26','Ferritina','quimica_clinica','ng/mL','numerico',NULL,NULL,NULL,24,280,false,2,1),
 ( 48,'QC27','Amilasa','quimica_clinica','U/L','numerico',30,110,NULL,6,120,false,2,1),
 ( 49,'QC28','Lipasa','quimica_clinica','U/L','numerico',10,160,NULL,6,160,false,2,1),
 ( 50,'QC29','Creatina fosfocinasa (CPK)','quimica_clinica','U/L','numerico',22,198,NULL,6,140,false,2,1),
 ( 51,'QC30','CK-MB','quimica_clinica','U/L','numerico',0,25,NULL,4,180,false,2,1),
 ( 52,'QC31','Deshidrogenasa láctica','quimica_clinica','U/L','numerico',140,280,NULL,6,120,false,2,1),
 ( 53,'HOR03','Triyodotironina total (T3)','hormonas','ng/dL','numerico',80,200,NULL,24,200,false,2,1),
 ( 54,'HOR04','Prolactina','hormonas','ng/mL','numerico',2,29,NULL,24,260,false,2,1),
 ( 55,'HOR05','Cortisol matutino','hormonas','ug/dL','numerico',6,23,NULL,24,280,false,2,1),
 ( 56,'HOR06','Insulina basal','hormonas','uUI/mL','numerico',2,25,NULL,24,300,true,2,1),
 ( 57,'HOR07','Testosterona total','hormonas','ng/dL','numerico',NULL,NULL,NULL,48,350,false,2,1),
 ( 58,'HOR08','Estradiol','hormonas','pg/mL','numerico',NULL,NULL,NULL,48,320,false,2,1),
 ( 59,'HOR09','Progesterona','hormonas','ng/mL','numerico',0.1,25,NULL,48,300,false,2,1),
 ( 60,'HOR10','Hormona folículo estimulante (FSH)','hormonas','mUI/mL','numerico',1.5,12.4,NULL,48,260,false,2,1),
 ( 61,'HOR11','Hormona luteinizante (LH)','hormonas','mUI/mL','numerico',1.7,8.6,NULL,48,260,false,2,1),
 ( 62,'HOR12','Gonadotropina coriónica fracción beta','hormonas','mUI/mL','numerico',0,5,NULL,6,250,false,2,1),
 ( 63,'HOR13','Hormona paratiroidea (PTH)','hormonas','pg/mL','numerico',15,65,NULL,72,450,false,2,1),
 ( 64,'HOR14','Antígeno prostático específico total','hormonas','ng/mL','numerico',0,4,NULL,24,300,false,2,1),
 ( 65,'INM02','Factor reumatoide','inmunologia','UI/mL','numerico',0,14,NULL,24,150,false,2,1),
 ( 66,'INM03','Antiestreptolisinas O','inmunologia','UI/mL','numerico',0,200,NULL,24,150,false,2,1),
 ( 67,'INM04','Reacciones febriles','inmunologia',NULL,'texto',NULL,NULL,'Negativo',6,140,false,2,1),
 ( 68,'INM05','VDRL','inmunologia',NULL,'texto',NULL,NULL,'No reactivo',6,120,false,2,1),
 ( 69,'INM06','Anticuerpos anti VIH 1/2','inmunologia',NULL,'texto',NULL,NULL,'No reactivo',24,250,false,2,1),
 ( 70,'INM07','Antígeno de superficie de hepatitis B','inmunologia',NULL,'texto',NULL,NULL,'No reactivo',24,280,false,2,1),
 ( 71,'INM08','Anticuerpos contra hepatitis C','inmunologia',NULL,'texto',NULL,NULL,'No reactivo',24,320,false,2,1),
 ( 72,'INM09','Troponina I','inmunologia','ng/mL','numerico',0,0.04,NULL,2,400,false,2,1),
 ( 73,'INM10','Inmunoglobulina E total','inmunologia','UI/mL','numerico',0,100,NULL,48,280,false,2,1),
 ( 74,'INM11','Anticuerpos antinucleares','inmunologia',NULL,'texto',NULL,NULL,'Negativo',72,450,false,2,1),
 ( 75,'INM12','Vitamina B12','inmunologia','pg/mL','numerico',200,900,NULL,48,380,false,2,1),
 ( 76,'INM13','Ácido fólico','inmunologia','ng/mL','numerico',2.7,17,NULL,48,350,false,2,1),
 ( 77,'INM14','Vitamina D 25-hidroxi','inmunologia','ng/mL','numerico',30,100,NULL,72,650,false,2,1),
 ( 78,'INM15','Prueba de embarazo en sangre','inmunologia',NULL,'texto',NULL,NULL,'Negativo',2,150,false,2,1),
 ( 79,'INM16','Antígeno carcinoembrionario','inmunologia','ng/mL','numerico',0,5,NULL,48,380,false,2,1),
 ( 80,'INM17','CA-125','inmunologia','U/mL','numerico',0,35,NULL,48,450,false,2,1),
 ( 81,'INM18','Antígeno SARS-CoV-2','inmunologia',NULL,'texto',NULL,NULL,'Negativo',1,350,false,8,1),
 ( 82,'URO02','Densidad urinaria','uroanalisis',NULL,'numerico',1.005,1.030,NULL,4,40,false,5,1),
 ( 83,'URO03','pH urinario','uroanalisis',NULL,'numerico',4.5,8.0,NULL,4,40,false,5,1),
 ( 84,'URO04','Microalbuminuria','uroanalisis','mg/L','numerico',0,30,NULL,24,220,false,5,1),
 ( 85,'URO05','Prueba de embarazo en orina','uroanalisis',NULL,'texto',NULL,NULL,'Negativo',1,90,false,5,1),
 ( 86,'URO06','Proteínas en orina de 24 horas','uroanalisis','mg/24h','numerico',0,150,NULL,24,180,false,6,1),
 ( 87,'URO07','Depuración de creatinina en orina de 24 horas','uroanalisis','mL/min','numerico',90,140,NULL,24,250,false,6,1),
 ( 88,'MIC01','Urocultivo','microbiologia',NULL,'texto',NULL,NULL,'Sin desarrollo bacteriano',72,280,false,5,1),
 ( 89,'MIC02','Coprocultivo','microbiologia',NULL,'texto',NULL,NULL,'Sin desarrollo de patógenos entéricos',72,320,false,7,1),
 ( 90,'MIC03','Coproparasitoscópico seriado','microbiologia',NULL,'texto',NULL,NULL,'No se observan parásitos',72,180,false,7,3),
 ( 91,'MIC04','Exudado faríngeo','microbiologia',NULL,'texto',NULL,NULL,'Flora habitual',72,280,false,8,1),
 ( 92,'MIC05','Hemocultivo','microbiologia',NULL,'texto',NULL,NULL,'Sin desarrollo a los 5 días',120,650,false,10,2),
 ( 93,'MIC06','Exudado vaginal','microbiologia',NULL,'texto',NULL,NULL,'Flora habitual',72,280,false,8,1),
 ( 94,'MIC07','Sangre oculta en heces','microbiologia',NULL,'texto',NULL,NULL,'Negativo',4,120,false,7,1),
 ( 95,'MIC08','Baciloscopía','microbiologia',NULL,'texto',NULL,NULL,'No se observan BAAR',24,150,false,9,1),
 ( 96,'MIC09','Cultivo de expectoración','microbiologia',NULL,'texto',NULL,NULL,'Flora habitual',72,320,false,9,1),
 ( 97,'MIC10','Antibiograma','microbiologia',NULL,'texto',NULL,NULL,'Sin aislamiento',72,380,false,8,1),
 ( 98,'QC32','Curva de tolerancia a la glucosa (2 h)','quimica_clinica','mg/dL','numerico',70,140,NULL,6,280,true,4,3),
 ( 99,'COA05','Dímero D','coagulacion','ng/mL','numerico',0,500,NULL,4,450,false,3,1),
 (100,'COA06','Tiempo de trombina','coagulacion','s','numerico',14,19,NULL,4,150,false,3,1);

INSERT INTO estudio (clave, nombre, area, unidad, tipo_resultado, tiempo_entrega_h, precio, requiere_ayuno)
SELECT clave, nombre, area, unidad, tipo, horas, precio, ayuno FROM tmp_cat ORDER BY id;

-- Valores de referencia generales (ambos sexos, 0 a 120 años)
INSERT INTO valor_referencia (id_estudio, sexo, edad_min, edad_max, valor_min, valor_max, texto_referencia)
SELECT id, 'A', 0, 120, vmin, vmax, texto FROM tmp_cat
WHERE vmin IS NOT NULL OR texto IS NOT NULL;

-- Valores que dependen del sexo y de la edad
INSERT INTO valor_referencia (id_estudio, sexo, edad_min, edad_max, valor_min, valor_max) VALUES
 ( 1,'A', 0, 11, 11.0, 14.5), ( 1,'F',12,120, 12.0, 15.5), ( 1,'M',12,120, 13.5, 17.5),
 ( 2,'A', 0, 11, 33.0, 43.0), ( 2,'F',12,120, 36.0, 46.0), ( 2,'M',12,120, 41.0, 53.0),
 ( 9,'A', 0, 11,  0.2,  0.7), ( 9,'F',12,120,  0.5,  1.1), ( 9,'M',12,120,  0.7,  1.3),
 (11,'F', 0,120,  2.6,  6.0), (11,'M', 0,120,  3.5,  7.2),
 (47,'F', 0,120, 12.0,150.0), (47,'M', 0,120, 24.0,336.0),
 (57,'F', 0,120, 15.0, 70.0), (57,'M', 0,120,300.0,1000.0),
 (58,'F', 0,120, 15.0,350.0), (58,'M', 0,120, 10.0, 40.0);

-- Muestras que requiere cada estudio (1..N). La depuración de creatinina
-- requiere orina de 24 h y además suero.
INSERT INTO estudio_tipo_muestra (id_estudio, id_tipo_muestra, cantidad)
SELECT id, muestra, cantidad FROM tmp_cat
UNION ALL SELECT 87, 2, 1;

-- ---------------------------------------------------------------------
-- Personal (ids 1-6 técnicos, 7-8 químicos, 9-10 flebotomistas, 11-12 recepción)
-- ---------------------------------------------------------------------
INSERT INTO personal (numero_empleado, nombre, apellidos, puesto, cedula_profesional) VALUES
 ('EMP-001','Andrea','Morales Ruiz','tecnico_laboratorio',NULL),
 ('EMP-002','Héctor','Gómez Vázquez','tecnico_laboratorio',NULL),
 ('EMP-003','Karla','Díaz Mendoza','tecnico_laboratorio',NULL),
 ('EMP-004','Óscar','Reyes Castillo','tecnico_laboratorio',NULL),
 ('EMP-005','Paola','Jiménez Torres','tecnico_laboratorio',NULL),
 ('EMP-006','Iván','Ortiz Aguilar','tecnico_laboratorio',NULL),
 ('EMP-007','Claudia','Hernández Rivera','quimico','10458821'),
 ('EMP-008','Mauricio','Sánchez Romero','quimico','9873345'),
 ('EMP-009','Lorena','Flores Chávez','flebotomista',NULL),
 ('EMP-010','Rubén','Cruz Méndez','flebotomista',NULL),
 ('EMP-011','Silvia','López Moreno','recepcionista',NULL),
 ('EMP-012','Arturo','Pérez Gutiérrez','recepcionista',NULL);

-- ---------------------------------------------------------------------
-- Equipos (15) y qué estudios procesa cada uno
-- ---------------------------------------------------------------------
INSERT INTO equipo (numero_serie, nombre, marca, modelo, area, estado, fecha_adquisicion) VALUES
 ('SYS-XN1-20190011','Analizador hematológico 1','Sysmex','XN-1000','hematologia','operativo','2019-03-15'),
 ('SYS-XN1-20210452','Analizador hematológico 2','Sysmex','XN-1000','hematologia','operativo','2021-08-02'),
 ('STG-SCM-20200078','Coagulómetro','Stago','STA Compact Max','coagulacion','operativo','2020-01-20'),
 ('RCH-C311-2018033','Química clínica 1','Roche','cobas c311','quimica_clinica','operativo','2018-06-11'),
 ('RCH-C501-2022104','Química clínica 2','Roche','cobas c501','quimica_clinica','operativo','2022-02-14'),
 ('BCK-AU48-2017209','Química clínica 3','Beckman Coulter','AU480','quimica_clinica','operativo','2017-09-30'),
 ('BIO-D10-20200561','Analizador de HbA1c','Bio-Rad','D-10','quimica_clinica','operativo','2020-05-05'),
 ('MED-ELP-20190117','Analizador de electrolitos','Medica','EasyLyte Plus','quimica_clinica','operativo','2019-11-12'),
 ('RCH-E411-2019880','Inmunoensayo 1','Roche','cobas e411','hormonas','operativo','2019-04-22'),
 ('MDR-CL9-20230014','Inmunoensayo 2','Mindray','CL-900i','hormonas','operativo','2023-07-01'),
 ('ABT-I1K-20210333','Inmunoensayo 3','Abbott','Architect i1000SR','inmunologia','operativo','2021-03-09'),
 ('SIE-CLA-20180921','Lector de tiras de orina','Siemens','Clinitek Advantus','uroanalisis','operativo','2018-10-03'),
 ('SYS-UF1-20200247','Analizador de sedimento urinario','Sysmex','UF-1000i','uroanalisis','operativo','2020-09-18'),
 ('BD-BFX-202100058','Sistema de hemocultivo','BD','BACTEC FX','microbiologia','operativo','2021-01-27'),
 ('BMX-VT2-20220190','Identificación y antibiograma','bioMérieux','VITEK 2 Compact','microbiologia','operativo','2022-06-06');

INSERT INTO estudio_equipo (id_estudio, id_equipo)
SELECT unnest(estudios)::smallint, eq::smallint FROM (VALUES
 ( 1, '{1,2,3,4,5,15,16,17,18,42}'::int[]),
 ( 2, '{1,2,3,4,5,15,16,17,18,42}'),
 ( 3, '{37,38,39,40,99,100}'),
 ( 4, '{6,7,8,9,10,11,13,14,19,20,24,25,26,27,28,29,30,31,32,33,34,35,36,45,46,48,49,50,51,52,84,86,87,98}'),
 ( 5, '{6,7,8,9,10,11,13,14,19,20,24,25,26,27,28,29,30,31,32,33,34,35,36,45,46,48,49,50,51,52,84,86,87,98}'),
 ( 6, '{6,7,8,9,10,11,13,14,19,20,24,25,26,27,28,29,30,31,32,33,34,35,36,45,46,48,49,50,51,52,98}'),
 ( 7, '{12}'),
 ( 8, '{31,32,33}'),
 ( 9, '{21,22,47,53,54,55,56,57,58,59,60,61,62,63,64,72,75,76,77,79,80}'),
 (10, '{21,22,53,54,55,56,57,58,59,60,61,62,63,64}'),
 (11, '{47,65,66,69,70,71,72,73,75,76,77,79,80}'),
 (12, '{23,82,83}'),
 (13, '{23}'),
 (14, '{92}'),
 (15, '{88,89,91,93,96,97}')
) v(eq, estudios);
-- Estudios sin equipo (manuales): VSG, grupo y Rh, frotis, reacciones febriles,
-- VDRL, ANA, pruebas de embarazo, antígeno SARS-CoV-2, coproparasitoscópico,
-- sangre oculta y baciloscopía.

-- ---------------------------------------------------------------------
-- Médicos (50)
-- ---------------------------------------------------------------------
INSERT INTO medico (cedula_profesional, nombre, apellidos, especialidad, telefono, email)
SELECT (1234567 + n * 104729)::text,
       (ARRAY['Alberto','Beatriz','César','Diana','Ernesto','Fabiola','Gerardo','Irma','Jaime','Laura',
              'Marco','Natalia','Octavio','Pilar','Rafael','Sandra','Tomás','Ursula','Víctor','Ximena'])[1 + n % 20],
       (ARRAY['Hernández','García','Martínez','López','González','Pérez','Rodríguez','Sánchez','Ramírez','Cruz',
              'Flores','Gómez','Morales','Vázquez','Reyes','Jiménez','Torres','Díaz','Gutiérrez','Ruiz'])[1 + (n * 7) % 20]
       || ' ' ||
       (ARRAY['Mendoza','Aguilar','Ortiz','Moreno','Castillo','Romero','Álvarez','Méndez','Chávez','Rivera'])[1 + (n * 3) % 10],
       (ARRAY['Medicina general','Medicina general','Medicina familiar','Medicina interna','Pediatría',
              'Ginecología y obstetricia','Endocrinología','Cardiología','Nefrología','Urología','Geriatría'])[1 + n % 11],
       '961' || lpad((1000000 + n * 13711)::text, 7, '0'),
       'dr' || n || '@consultorio.mx'
FROM generate_series(1, 50) n;

-- ---------------------------------------------------------------------
-- Pacientes: 5,000 iniciales + 40 nuevos por día durante 365 días = 19,600
-- La CURP se construye con el formato oficial y es única por construcción.
-- ---------------------------------------------------------------------
INSERT INTO paciente (curp, nombre, apellido_paterno, apellido_materno, fecha_nacimiento, sexo,
                      telefono, email, fecha_registro)
SELECT translate(upper(left(ap,1)),'ÁÉÍÓÚ','AEIOU')
       || COALESCE(substring(translate(upper(ap),'ÁÉÍÓÚÜ','AEIOUU') FROM '^.[^AEIOU]*([AEIOU])'), 'X')
       || translate(upper(left(am,1)),'ÁÉÍÓÚ','AEIOU')
       || translate(upper(left(nom,1)),'ÁÉÍÓÚ','AEIOU')
       || to_char(fnac, 'YYMMDD')
       || CASE sexo WHEN 'F' THEN 'M' ELSE 'H' END
       || 'CS'
       || chr(65 + (n / 676) % 26) || chr(65 + (n / 26) % 26) || chr(65 + n % 26)
       || substr('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ', 1 + (n / 17576) % 36, 1)
       || (n % 10)::text,
       nom, ap, am, fnac, sexo,
       '961' || lpad(floor(r5 * 10000000)::int::text, 7, '0'),
       CASE WHEN r6 < 0.6 THEN lower(translate(nom || '.' || ap, 'ÁÉÍÓÚáéíóúÜü ', 'AEIOUaeiouUu')) || n || '@correo.mx' END,
       CASE WHEN n <= 5000 THEN (current_date - 365 - floor(r7 * 1500)::int) + time '09:00'
            ELSE (current_date - (364 - (n - 5001) / 40)) + time '07:00' + r7 * interval '6 hours' END
FROM (
    SELECT n, sexo, fnac, r5, r6, r7,
           CASE sexo WHEN 'F' THEN
               (ARRAY['María','Guadalupe','Juana','Margarita','Verónica','Leticia','Rosa','Patricia','Elizabeth','Alejandra',
                      'Ana','Fernanda','Daniela','Sofía','Valeria','Lucía','Carmen','Gabriela','Adriana','Mariana'])[1 + floor(r2 * 20)::int]
           ELSE
               (ARRAY['José','Juan','Luis','Carlos','Jorge','Miguel','Francisco','Alejandro','Manuel','Pedro',
                      'Ricardo','Fernando','Roberto','Eduardo','Javier','Diego','Daniel','Santiago','Emiliano','Raúl'])[1 + floor(r2 * 20)::int]
           END AS nom,
           (ARRAY['Hernández','García','Martínez','López','González','Pérez','Rodríguez','Sánchez','Ramírez','Cruz',
                  'Flores','Gómez','Morales','Vázquez','Reyes','Jiménez','Torres','Díaz','Gutiérrez','Ruiz',
                  'Mendoza','Aguilar','Ortiz','Moreno','Castillo','Romero','Álvarez','Méndez','Chávez','Rivera'])[1 + floor(r3 * 30)::int] AS ap,
           (ARRAY['Hernández','García','Martínez','López','González','Pérez','Rodríguez','Sánchez','Ramírez','Cruz',
                  'Flores','Gómez','Morales','Vázquez','Reyes','Jiménez','Torres','Díaz','Gutiérrez','Ruiz',
                  'Mendoza','Aguilar','Ortiz','Moreno','Castillo','Romero','Álvarez','Méndez','Chávez','Rivera'])[1 + floor(r4 * 30)::int] AS am
    FROM (
        SELECT n,
               CASE WHEN random() < 0.53 THEN 'F' ELSE 'M' END AS sexo,
               DATE '1940-01-01' + floor(random() * 30000)::int AS fnac,
               random() r2, random() r3, random() r4, random() r5, random() r6, random() r7
        FROM generate_series(1, 5000 + 365 * 40) n
        OFFSET 0) a
    OFFSET 0) b
ORDER BY n;

-- Antecedentes (~33 % de los pacientes)
INSERT INTO antecedente_paciente (id_paciente, tipo, descripcion, fecha_registro)
SELECT p.id_paciente, a.tipo, a.descr, p.fecha_registro
FROM (SELECT id_paciente, fecha_registro, random() r FROM paciente OFFSET 0) p
JOIN (VALUES (0,'alergia','Alergia a penicilina'),
             (1,'enfermedad_cronica','Diabetes mellitus tipo 2'),
             (2,'enfermedad_cronica','Hipertensión arterial'),
             (3,'medicamento','Metformina 850 mg cada 12 h'),
             (4,'medicamento','Anticoagulante oral (warfarina)'),
             (5,'alergia','Alergia al látex'),
             (6,'enfermedad_cronica','Hipotiroidismo'),
             (7,'cirugia','Colecistectomía'),
             (8,'enfermedad_cronica','Enfermedad renal crónica'),
             (9,'otro','Dificultad para la venopunción')) a(i, tipo, descr)
  ON a.i = floor(p.r * 30)::int;

-- ---------------------------------------------------------------------
-- Solicitudes: 130 a 170 por día durante 365 días (promedio 150).
-- 27 % son de pacientes nuevos de ese día.
-- ---------------------------------------------------------------------
INSERT INTO solicitud (id_paciente, id_medico, id_personal_registro, fecha_solicitud, estado)
SELECT CASE WHEN r1 < 0.27 THEN 5000 + (364 - k) * 40 + 1 + floor(r2 * 40)::int
            ELSE 1 + floor(r2 * (5000 + (364 - k) * 40))::int END,
       1 + floor(power(r3, 1.3) * 50)::int,
       11 + floor(r4 * 2)::int,
       CASE WHEN k = 0 THEN now() - interval '1 hour' - r5 * interval '5 hours'
            ELSE (current_date - k) + time '07:00' + r5 * interval '7 hours' END AS fecha,
       'registrada'
FROM (SELECT k, g, random() r1, random() r2, random() r3, random() r4, random() r5
      FROM generate_series(0, 364) k CROSS JOIN generate_series(1, 170) g
      WHERE g <= 150 + (k * 37) % 41 - 20
      OFFSET 0) x
ORDER BY fecha;

-- Estudios por solicitud: de 1 a 5 (promedio ~2.9). Los primeros del
-- catálogo (biometría, glucosa, lípidos) son los más pedidos.
INSERT INTO solicitud_estudio (id_solicitud, id_estudio, precio)
SELECT x.id_solicitud, x.e, e.precio
FROM (SELECT DISTINCT s.id_solicitud, (1 + floor(100 * power(random(), 1.7)))::smallint AS e
      FROM solicitud s
      CROSS JOIN LATERAL generate_series(1, 1 + floor(random() * 5)::int + (s.id_solicitud * 0)::int) g) x
JOIN estudio e ON e.id_estudio = x.e
ORDER BY x.id_solicitud, x.e;

-- ---------------------------------------------------------------------
-- Muestras: una por tipo de muestra (o las que pida el estudio).
-- Hoy, el 40 % de las solicitudes aún no tiene muestra tomada.
-- ---------------------------------------------------------------------
INSERT INTO muestra (codigo_barras, id_solicitud, id_tipo_muestra, id_personal_toma, fecha_toma, estado)
SELECT 'M' || lpad(row_number() OVER (ORDER BY t.fecha_solicitud, t.id_solicitud, t.id_tipo_muestra, c)::text, 9, '0'),
       t.id_solicitud, t.id_tipo_muestra, 9 + (t.id_solicitud % 2)::int,
       t.fecha_solicitud + make_interval(mins => 10 + (t.id_solicitud % 30)::int + c * 2),
       'tomada'
FROM (SELECT s.id_solicitud, s.fecha_solicitud, etm.id_tipo_muestra, max(etm.cantidad) AS cant
      FROM solicitud s
      JOIN solicitud_estudio se   ON se.id_solicitud = s.id_solicitud
      JOIN estudio_tipo_muestra etm ON etm.id_estudio = se.id_estudio
      WHERE NOT (s.fecha_solicitud::date = current_date AND s.id_solicitud % 10 < 4)
      GROUP BY 1, 2, 3) t
CROSS JOIN LATERAL generate_series(1, t.cant) c
ORDER BY 1;

INSERT INTO solicitud_estudio_muestra (id_solicitud_estudio, id_muestra)
SELECT se.id_solicitud_estudio, m.id_muestra
FROM solicitud_estudio se
JOIN estudio_tipo_muestra etm ON etm.id_estudio = se.id_estudio
JOIN (SELECT id_muestra, id_solicitud, id_tipo_muestra,
             row_number() OVER (PARTITION BY id_solicitud, id_tipo_muestra ORDER BY id_muestra) AS rn
      FROM muestra) m
  ON m.id_solicitud = se.id_solicitud AND m.id_tipo_muestra = etm.id_tipo_muestra AND m.rn <= etm.cantidad;

-- ---------------------------------------------------------------------
-- Plan de procesamiento por estudio solicitado
--   k >= 2 días: completo y validado
--   ayer:        80 % validado, 20 % resultado preliminar
--   hoy:         33 % de los que tienen muestra están en proceso
--   2 % de los completos se repitieron (intento 2)
-- El equipo 5 estuvo en mantenimiento hace 197-200 días y está fuera de
-- servicio desde hace 2 días; el equipo 13 está en mantenimiento: no se
-- asignan en esos periodos.
-- ---------------------------------------------------------------------
CREATE TEMP TABLE tmp_eq AS
SELECT id_estudio, array_agg(id_equipo ORDER BY id_equipo) AS eqs
FROM estudio_equipo GROUP BY id_estudio;

CREATE TEMP TABLE tmp_plan AS
SELECT se.id_solicitud_estudio AS id_se, se.id_estudio,
       current_date - s.fecha_solicitud::date AS k,
       CASE WHEN current_date - s.fecha_solicitud::date >= 2 THEN 'completo'
            WHEN current_date - s.fecha_solicitud::date = 1 THEN
                 CASE WHEN se.id_solicitud_estudio % 5 = 0 THEN 'preliminar' ELSE 'completo' END
            WHEN se.id_solicitud_estudio % 3 = 0 THEN 'en_curso'
       END AS clase,
       t.toma, eq.eqs, false AS repite
FROM solicitud_estudio se
JOIN solicitud s ON s.id_solicitud = se.id_solicitud
JOIN (SELECT sem.id_solicitud_estudio, max(m.fecha_toma) AS toma
      FROM solicitud_estudio_muestra sem JOIN muestra m ON m.id_muestra = sem.id_muestra
      GROUP BY 1) t ON t.id_solicitud_estudio = se.id_solicitud_estudio
LEFT JOIN tmp_eq eq ON eq.id_estudio = se.id_estudio;

DELETE FROM tmp_plan WHERE clase IS NULL;
UPDATE tmp_plan SET repite = true WHERE clase = 'completo' AND k >= 2 AND id_se % 50 = 7;
UPDATE tmp_plan SET eqs = array_remove(array_remove(eqs, 5::smallint), 13::smallint)
 WHERE k <= 2 AND cardinality(array_remove(array_remove(eqs, 5::smallint), 13::smallint)) > 0;
UPDATE tmp_plan SET eqs = array_remove(eqs, 5::smallint)
 WHERE k BETWEEN 197 AND 200 AND cardinality(array_remove(eqs, 5::smallint)) > 0;

-- Intento 1
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal, intento,
                           fecha_inicio, fecha_fin, estado)
SELECT id_se,
       eqs[1 + (id_se % cardinality(eqs))::int],
       1 + (id_se % 6)::int,
       1,
       CASE WHEN clase = 'en_curso' THEN least(toma + interval '5 minutes', now() - interval '1 minute')
            ELSE toma + make_interval(mins => 30 + (id_se % 120)::int) END AS inicio,
       CASE WHEN clase = 'en_curso' THEN NULL
            ELSE toma + make_interval(mins => 50 + (id_se % 120)::int + (id_se % 40)::int) END,
       CASE WHEN clase = 'en_curso' THEN 'en_curso' WHEN repite THEN 'fallido' ELSE 'terminado' END
FROM tmp_plan
ORDER BY inicio;

-- Intento 2 (repeticiones)
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal, intento, motivo_repeticion,
                           fecha_inicio, fecha_fin, estado)
SELECT pl.id_se,
       pl.eqs[1 + ((pl.id_se + 1) % cardinality(pl.eqs))::int],
       1 + ((pl.id_se + 1) % 6)::int,
       2,
       (ARRAY['Resultado inconsistente con el historial del paciente',
              'Control de calidad fuera de rango en la corrida',
              'Valor crítico: se confirma con una segunda corrida'])[1 + (pl.id_se % 3)::int],
       p1.fecha_fin + interval '30 minutes',
       p1.fecha_fin + interval '60 minutes',
       'terminado'
FROM tmp_plan pl
JOIN procesamiento p1 ON p1.id_solicitud_estudio = pl.id_se AND p1.intento = 1
WHERE pl.repite
ORDER BY p1.fecha_fin;

-- ---------------------------------------------------------------------
-- Resultados. ~7 % por debajo y ~9 % por encima del rango de referencia.
-- ---------------------------------------------------------------------
CREATE TEMP TABLE tmp_rango AS
SELECT e.id_estudio, e.clave, e.tipo_resultado AS tipo, e.unidad,
       min(vr.valor_min) AS lo, max(vr.valor_max) AS hi, max(vr.texto_referencia) AS texto_ref
FROM estudio e LEFT JOIN valor_referencia vr ON vr.id_estudio = e.id_estudio
GROUP BY e.id_estudio, e.clave, e.tipo_resultado, e.unidad;

INSERT INTO resultado (id_procesamiento, valor_numerico, valor_texto, unidad, estado,
                       id_personal_valida, fecha_resultado, fecha_validacion, version, usuario_modifica)
SELECT p.id_procesamiento,
       CASE WHEN rg.tipo = 'numerico' THEN
           round(greatest(0,
               CASE WHEN p.r < 0.07 THEN rg.lo - (rg.hi - rg.lo) * (0.05 + 0.4 * p.r2)
                    WHEN p.r > 0.91 THEN rg.hi + (rg.hi - rg.lo) * (0.05 + 0.8 * p.r2)
                    ELSE rg.lo + (rg.hi - rg.lo) * p.r2 END)::numeric,
               CASE WHEN rg.hi <= 2 THEN 3 ELSE 1 END)
       END,
       CASE WHEN rg.tipo = 'texto' THEN
           CASE rg.clave
               WHEN 'HEM12' THEN (ARRAY['O Rh+','O Rh+','O Rh+','A Rh+','A Rh+','B Rh+','AB Rh+','O Rh-'])[1 + floor(p.r3 * 8)::int]
               WHEN 'URO01' THEN CASE WHEN p.r3 < 0.80 THEN 'Sin alteraciones'
                                      WHEN p.r3 < 0.92 THEN 'Leucocituria y bacteriuria'
                                      ELSE 'Hematuria microscópica' END
               WHEN 'HEM13' THEN CASE WHEN p.r3 < 0.90 THEN 'Morfología normal' ELSE 'Anisocitosis y microcitosis' END
               ELSE CASE WHEN p.r3 < 0.92 THEN rg.texto_ref
                         ELSE CASE rg.texto_ref
                                  WHEN 'No reactivo' THEN 'Reactivo'
                                  WHEN 'Negativo' THEN 'Positivo'
                                  WHEN 'Flora habitual' THEN 'Desarrollo de Streptococcus pyogenes'
                                  WHEN 'No se observan parásitos' THEN 'Quistes de Entamoeba histolytica'
                                  WHEN 'No se observan BAAR' THEN 'Se observan BAAR (+)'
                                  ELSE 'Desarrollo de Escherichia coli > 100,000 UFC/mL' END
                    END
           END
       END,
       rg.unidad,
       CASE WHEN p.estado = 'fallido' THEN 'anulado'
            WHEN pl.clase = 'preliminar' THEN 'preliminar'
            ELSE 'validado' END,
       CASE WHEN p.estado <> 'fallido' AND pl.clase <> 'preliminar' THEN 7 + (p.id_procesamiento % 2)::int END,
       p.fecha_fin,
       CASE WHEN p.estado <> 'fallido' AND pl.clase <> 'preliminar'
            THEN p.fecha_fin + make_interval(mins => 15 + (p.id_procesamiento % 45)::int) END,
       CASE WHEN pl.clase = 'preliminar' AND p.estado <> 'fallido' THEN 1 ELSE 2 END,
       'carga_inicial'
FROM (SELECT p.*, random() r, random() r2, random() r3
      FROM procesamiento p WHERE p.fecha_fin IS NOT NULL OFFSET 0) p
JOIN tmp_plan pl  ON pl.id_se = p.id_solicitud_estudio
JOIN tmp_rango rg ON rg.id_estudio = pl.id_estudio
ORDER BY p.fecha_fin;

-- fuera_rango con el valor de referencia del sexo y la edad del paciente
UPDATE resultado r
   SET fuera_rango = (r.valor_numerico < x.valor_min OR r.valor_numerico > x.valor_max)
  FROM (SELECT DISTINCT ON (r2.id_resultado) r2.id_resultado, vr.valor_min, vr.valor_max
          FROM resultado r2
          JOIN procesamiento pr      ON pr.id_procesamiento = r2.id_procesamiento
          JOIN solicitud_estudio se  ON se.id_solicitud_estudio = pr.id_solicitud_estudio
          JOIN solicitud s           ON s.id_solicitud = se.id_solicitud
          JOIN paciente pa           ON pa.id_paciente = s.id_paciente
          JOIN valor_referencia vr   ON vr.id_estudio = se.id_estudio
                                    AND vr.sexo IN (pa.sexo, 'A')
                                    AND date_part('year', age(s.fecha_solicitud, pa.fecha_nacimiento))
                                        BETWEEN vr.edad_min AND vr.edad_max
         WHERE r2.valor_numerico IS NOT NULL
         ORDER BY r2.id_resultado, (vr.sexo = 'A')) x
 WHERE x.id_resultado = r.id_resultado;

-- Historial: versión 1 (captura preliminar) y versión 2 (validación o anulación)
INSERT INTO resultado_historial (id_resultado, version, operacion, valor_numerico, valor_texto,
                                 estado, motivo, usuario_bd, fecha_cambio)
SELECT id_resultado, version, operacion, valor_numerico, valor_texto, estado, motivo, 'carga_inicial', fecha
FROM (
    SELECT id_resultado, 1 AS version, 'INSERT' AS operacion, valor_numerico, valor_texto,
           'preliminar' AS estado, NULL AS motivo, fecha_resultado AS fecha
      FROM resultado
    UNION ALL
    SELECT id_resultado, 2, 'UPDATE', valor_numerico, valor_texto, estado,
           CASE WHEN estado = 'anulado' THEN 'Resultado anulado: se repite el análisis' END,
           COALESCE(fecha_validacion, fecha_resultado + interval '20 minutes')
      FROM resultado WHERE version = 2
) h
ORDER BY fecha;

-- ---------------------------------------------------------------------
-- Estados derivados
-- ---------------------------------------------------------------------
UPDATE solicitud_estudio se SET estado = 'muestra_tomada'
 WHERE EXISTS (SELECT 1 FROM solicitud_estudio_muestra sem WHERE sem.id_solicitud_estudio = se.id_solicitud_estudio);

UPDATE solicitud_estudio se SET estado = 'en_proceso'
 WHERE EXISTS (SELECT 1 FROM procesamiento p WHERE p.id_solicitud_estudio = se.id_solicitud_estudio);

UPDATE solicitud_estudio se SET estado = 'validado'
 WHERE EXISTS (SELECT 1 FROM procesamiento p JOIN resultado r ON r.id_procesamiento = p.id_procesamiento
                WHERE p.id_solicitud_estudio = se.id_solicitud_estudio AND r.estado = 'validado');

UPDATE muestra m SET estado = 'en_analisis'
 WHERE EXISTS (SELECT 1 FROM solicitud_estudio_muestra sem JOIN solicitud_estudio se USING (id_solicitud_estudio)
                WHERE sem.id_muestra = m.id_muestra AND se.estado IN ('en_proceso','validado'));

UPDATE muestra m SET estado = 'analizada'
 WHERE m.estado = 'en_analisis'
   AND NOT EXISTS (SELECT 1 FROM solicitud_estudio_muestra sem JOIN solicitud_estudio se USING (id_solicitud_estudio)
                    WHERE sem.id_muestra = m.id_muestra AND se.estado NOT IN ('validado','cancelado'));

UPDATE solicitud s SET estado = 'en_proceso'
 WHERE EXISTS (SELECT 1 FROM solicitud_estudio se WHERE se.id_solicitud = s.id_solicitud AND se.estado <> 'pendiente');

UPDATE solicitud s SET estado = 'completada'
 WHERE NOT EXISTS (SELECT 1 FROM solicitud_estudio se
                    WHERE se.id_solicitud = s.id_solicitud AND se.estado NOT IN ('validado','cancelado'));

-- ---------------------------------------------------------------------
-- Historial de estados de los equipos
-- ---------------------------------------------------------------------
INSERT INTO equipo_estado_historial (id_equipo, estado, fecha_inicio, fecha_fin, motivo)
SELECT id_equipo, 'operativo', fecha_adquisicion::timestamptz,
       CASE id_equipo WHEN 5  THEN (current_date - 200) + time '08:00'
                      WHEN 13 THEN (current_date - 1) + time '18:00' END,
       'Alta del equipo'
FROM equipo;

INSERT INTO equipo_estado_historial (id_equipo, estado, fecha_inicio, fecha_fin, motivo) VALUES
 (5,  'mantenimiento',  (current_date - 200) + time '08:00', (current_date - 197) + time '08:00', 'Mantenimiento preventivo anual'),
 (5,  'operativo',      (current_date - 197) + time '08:00', (current_date - 2) + time '07:30',   'Regresa de mantenimiento'),
 (5,  'fuera_servicio', (current_date - 2) + time '07:30',   NULL, 'Falla en la lámpara del fotómetro; en espera de refacción'),
 (13, 'mantenimiento',  (current_date - 1) + time '18:00',   NULL, 'Calibración programada');

UPDATE equipo SET estado = 'fuera_servicio' WHERE id_equipo = 5;
UPDATE equipo SET estado = 'mantenimiento'  WHERE id_equipo = 13;

-- ---------------------------------------------------------------------
ALTER TABLE paciente                  ENABLE TRIGGER USER;
ALTER TABLE equipo                    ENABLE TRIGGER USER;
ALTER TABLE solicitud_estudio_muestra ENABLE TRIGGER USER;
ALTER TABLE procesamiento             ENABLE TRIGGER USER;
ALTER TABLE resultado                 ENABLE TRIGGER USER;
ALTER TABLE resultado_historial       ENABLE TRIGGER USER;

COMMIT;

-- Las actualizaciones masivas de estado dejan versiones muertas de las filas y
-- entradas viejas en los índices parciales (ix_se_pendientes, ix_muestra_pendiente).
-- Se reescriben las tablas para medir tamaños reales y dejar los índices compactos.
VACUUM FULL solicitud, solicitud_estudio, muestra, procesamiento, resultado;
VACUUM ANALYZE;

-- Resumen de la carga
SELECT 'paciente' AS tabla, count(*) AS filas FROM paciente
UNION ALL SELECT 'antecedente_paciente', count(*) FROM antecedente_paciente
UNION ALL SELECT 'medico', count(*) FROM medico
UNION ALL SELECT 'estudio', count(*) FROM estudio
UNION ALL SELECT 'valor_referencia', count(*) FROM valor_referencia
UNION ALL SELECT 'personal', count(*) FROM personal
UNION ALL SELECT 'equipo', count(*) FROM equipo
UNION ALL SELECT 'solicitud', count(*) FROM solicitud
UNION ALL SELECT 'solicitud_estudio', count(*) FROM solicitud_estudio
UNION ALL SELECT 'muestra', count(*) FROM muestra
UNION ALL SELECT 'solicitud_estudio_muestra', count(*) FROM solicitud_estudio_muestra
UNION ALL SELECT 'procesamiento', count(*) FROM procesamiento
UNION ALL SELECT 'resultado', count(*) FROM resultado
UNION ALL SELECT 'resultado_historial', count(*) FROM resultado_historial
UNION ALL SELECT 'equipo_estado_historial', count(*) FROM equipo_estado_historial;
