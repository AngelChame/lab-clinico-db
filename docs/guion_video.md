# Guion del video (~7 min)

Base de datos para un laboratorio de análisis clínicos: diseño, dimensionamiento y despliegue en la nube
(PostgreSQL 16 en Amazon RDS).

## Antes de grabar

1. **Crea la instancia en AWS un día antes** siguiendo [`DESPLIEGUE_AWS.md`](DESPLIEGUE_AWS.md) (pasos 1 y 2)
   y haz un despliegue de ensayo (paso 3). Anota cuánto tarda la carga de datos en la instancia: lo vas a
   decir en el video.
2. Antes de grabar, comprueba que la instancia está en **Available** y que la regla del security group tiene
   tu IP actual (si cambiaste de red, actualízala).
3. Deja abiertas cuatro ventanas:
   - El PDF del documento en la portada; ten a la mano el diagrama E-R (figura 1), la matriz de gestores
     (tabla 2), la tabla de tiempos con y sin índices y la tabla de dimensionamiento.
   - La consola de AWS en **RDS → Databases → lab-clinico** (pestaña *Connectivity & security*).
   - Git Bash en la carpeta `lab-clinico-db`, con letra grande (18 pt o más) y las variables ya exportadas
     (`PGHOST`, `PGUSER`, `PGDATABASE`, `PGSSLMODE`, `PGPASSWORD`). Así la contraseña no sale en el video.
   - Este guion en otra pantalla o impreso.
4. Graba con OBS Studio o con la grabadora de Xbox (Win + Alt + R), en 1080p, con micrófono.
5. Ensaya una vez con cronómetro.

## Guion

| Tiempo | Pantalla | Qué decir |
|---|---|---|
| **0:00 – 0:30** Problema | Portada del PDF | "Soy Ángel Eduardo Chamé Pérez. Un laboratorio de análisis clínicos atiende unos 150 pacientes al día. Cada paciente trae una solicitud con varios estudios; se toman muestras, se procesan en equipos y un químico valida el resultado. La base de datos tiene que guardar todo ese ciclo como historial clínico, aunque el paciente no regrese, y además soportar repeticiones de estudios, equipos fuera de servicio y un volumen que crece todos los días." |
| **0:30 – 1:20** Elección del gestor | Matriz de gestores (tabla 2) | "El caso no imponía gestor, así que comparé PostgreSQL 16, MySQL 8.4 y SQL Server 2022 Express con siete criterios ponderados. Los que más pesan son la integridad de los datos clínicos y el costo, porque la base nunca deja de crecer. PostgreSQL obtuvo 97 de 100, MySQL 75 y SQL Server Express 68." <br><br> "Las razones concretas: PostgreSQL me deja declarar en la base reglas que en otros gestores quedan en la aplicación, como una restricción de exclusión que impide que dos rangos de referencia de un mismo estudio se traslapen por edad, o índices parciales para las colas de pendientes. SQL Server Express limita cada base a 10 GB, y mi escenario de diez veces más volumen llega a esa cifra en unos cinco años. MySQL no permite llaves foráneas en tablas particionadas, justo en las tablas que más crecen." |
| **1:20 – 2:35** Diseño | Diagrama E-R | "Son 18 tablas. En azul los catálogos: paciente, médico, estudio con sus valores de referencia por sexo y edad, personal y equipo. En verde el flujo: solicitud, solicitud_estudio, muestra, procesamiento y resultado. En morado las tablas puente: qué muestras requiere cada estudio y qué equipos lo pueden hacer. En naranja la auditoría." <br><br> "Cuatro decisiones y por qué. Uno: solicitud_estudio tiene su propio estado, porque en una misma visita un estudio puede estar listo y otro pendiente. Dos: una repetición es un procesamiento nuevo con intento 2 y un motivo obligatorio, nunca se sobrescribe, porque el resultado anterior es parte del expediente. Tres: cada cambio de un resultado lo guarda un trigger en resultado_historial, con el usuario y el motivo, y esa tabla no se puede modificar ni borrar. Cuatro: ninguna llave foránea borra en cascada; los pacientes se dan de baja con un campo activo, porque un historial clínico no se elimina." <br><br> "Puse las reglas en la base con 37 CHECK y 10 triggers, y no en la aplicación, para que cualquier programa que se conecte quede sujeto a ellas." |
| **2:35 – 3:05** Índices | Tabla de tiempos con y sin índices | "Cada uno de los 15 índices responde a una consulta concreta; no indexé por si acaso, porque cada índice encarece las inserciones, que son la operación más frecuente. Por ejemplo, la cola de muestras pendientes usa un índice parcial que solo guarda los tubos sin procesar: con él la consulta es 120 veces más rápida, y el índice de estudios pendientes mide 16 kB contra 5 MB de uno completo." |
| **3:05 – 3:50** Dimensionamiento | Tabla de dimensionamiento | "Con 150 pacientes y unos 3 estudios por visita son cerca de 160 mil estudios al año y 1.2 millones de filas contando muestras, procesamientos, resultados e historial. No lo estimé a ojo: cargué un año completo y medí: 200 MB. A cinco años es alrededor de 1 GB; con diez veces más volumen, unos 10 GB, y el doble y medio contando respaldos y bitácora. Para el escenario base bastan 2 núcleos y 4 GB de RAM. Para el de diez veces, la prueba con 5 millones de filas mostró que conviene particionar los resultados por mes e indexar las fechas con BRIN: el índice mide 32 kB en lugar de 107 MB, con el mismo tiempo de consulta." |
| **3:50 – 4:30** Por qué AWS RDS | Consola de AWS, instancia `lab-clinico` | "Para la nube elegí Amazon RDS for PostgreSQL. Es el mismo PostgreSQL 16, así que mis scripts corren sin cambios, pero administrado: AWS aplica los parches, hace respaldos automáticos y los guarda siete días. Uso una instancia db.t4g.micro del plan gratuito, que sobra para una base de 200 MB al año; cuando crezca, solo cambio el tipo de instancia, agrego una réplica de lectura para los reportes o activo Multi-AZ para alta disponibilidad, sin migrar datos." <br><br> (Señala el security group) "Por seguridad, el puerto 5432 solo acepta conexiones desde mi IP y RDS exige SSL. Mi computadora local tiene la misma base en Docker, que uso para desarrollar y para las pruebas." |
| **4:30 – 6:00** Despliegue en vivo | Git Bash | Escribe y explica mientras corre (comandos abajo). "Este script se conecta a RDS con SSL y ejecuta en orden el esquema, las restricciones, los índices, los triggers, las vistas, los roles y la carga de un año de operación, deteniéndose en el primer error." (mientras carga) "La carga genera 19 mil pacientes, 55 mil solicitudes y 160 mil resultados con generate_series. En esta instancia tarda unos X minutos, así que corto la espera." (corta en la edición) <br><br> Al terminar: "18 tablas y 209 MB, igual que en local." Entra con `u_tecnico`. "Me conecto como técnico, no como administrador. Estos son los estudios pendientes cuya muestra ya se tomó, que era un requerimiento nuevo. Y aquí intento procesar en el equipo 5, que está fuera de servicio: la base lo rechaza, aunque lo intente directamente con SQL." |
| **6:00 – 6:30** Pruebas | PDF, sección de pruebas | "Probé todo con 23 casos que guardan su salida real: los flujos y las ocho consultas, 34 datos inválidos y valores límite que la base rechazó con el nombre de la regla, permisos por rol, 5 millones de filas y concurrencia. Con dos químicos corrigiendo el mismo resultado no se perdió ninguna actualización, y con 100 clientes simultáneos en pgbench no falló ni una transacción." |
| **6:30 – 7:00** Conclusión | PDF, conclusiones | "La solución es adecuada para el laboratorio: la integridad está en la base y el despliegue en RDS es reproducible con un solo script. Las pruebas también encontraron problemas reales que corregí, como triggers que dependían del search_path de la sesión. Sus límites: con diez veces más volumen hay que particionar y archivar el historial, y por arriba de 50 escritores simultáneos el servidor se satura por CPU; en la siguiente versión agregaría una réplica de lectura y alta disponibilidad." |

## Comandos para el despliegue en vivo

```bash
# Variables (exportarlas ANTES de grabar; la contraseña no debe verse)
export PGHOST=lab-clinico.xxxxxxxxxxxx.us-east-1.rds.amazonaws.com
export PGPORT=5432 PGUSER=lab_owner PGDATABASE=lab_clinico PGSSLMODE=require
read -s -p "Contraseña: " PGPASSWORD; export PGPASSWORD; echo
```

```bash
# 1. Despliegue en RDS (borra el esquema lab y lo crea de nuevo)
./scripts/deploy_remoto.sh
```

```bash
# 2. Entrar como técnico (contraseña de ejemplo u_tecnico_2026; si Git Bash marca "not a TTY", antepón winpty)
docker run --rm -it postgres:16 psql "host=$PGHOST dbname=lab_clinico user=u_tecnico sslmode=require"
```

```sql
-- 3. Consulta representativa: estudios pendientes con muestra ya tomada
SELECT id_solicitud, clave, estudio, codigo_barras, horas_desde_toma
FROM v_pendientes_con_muestra ORDER BY horas_desde_toma DESC LIMIT 5;

-- 4. Prueba de integridad: procesar en el equipo fuera de servicio (debe fallar)
SELECT * FROM v_equipo_estado WHERE estado <> 'operativo';
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal)
SELECT id_solicitud_estudio, 5, 4 FROM solicitud_estudio
WHERE estado <> 'pendiente' AND id_estudio = 6 LIMIT 1;

-- 5. (Si sobra tiempo) Historial de versiones de un resultado
SELECT version, operacion, valor_numerico, estado, usuario_bd, fecha_cambio
FROM resultado_historial WHERE id_resultado = 1;
\q
```

Si algo falla con AWS el día de la grabación, el respaldo es el despliegue local: `./scripts/deploy.sh` y
`docker exec -it lab_clinico_db psql -U postgres -d lab_clinico`, con las mismas consultas.

## Después de grabar

Detén o elimina la instancia para no consumir créditos (paso 6 de `DESPLIEGUE_AWS.md`).

## Subir a YouTube como "no listado"

1. Entra a [studio.youtube.com](https://studio.youtube.com). Si no tienes canal, YouTube te pide crearlo la primera vez.
2. Crear → Subir videos → elige el archivo.
3. Título sugerido: "Base de datos para laboratorio de análisis clínicos: diseño, dimensionamiento y despliegue en AWS RDS (PostgreSQL)".
4. En "¿Es contenido para niños?" elige "No".
5. En Visibilidad elige **No listado** y guarda.
6. Copia el enlace y pégalo en la entrega.
