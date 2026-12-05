# Guion del video (~7 min 30 s)

**Tema:** base de datos de un laboratorio de análisis clínicos. Diseño, dimensionamiento y despliegue en la
nube (PostgreSQL 16 en Amazon RDS).

**Idea general:**
- La instancia de RDS se crea **antes** de grabar y no sale en el video.
- En el video se muestra su configuración en la consola.
- Después, **en una sola toma y sin cortes**, se demuestra que la base está vacía, se despliega todo desde
  cero y se prueba.
- Mientras corre la carga de datos explicas el diseño, así el tiempo de espera no se desperdicia.

Todos los comandos son para **Git Bash** en Windows. Cópialos tal cual.

---

## Parte A. Preparación (un día antes, no se graba)

### A1. Crear la instancia de RDS

Sigue los pasos 1 y 2 de [`DESPLIEGUE_AWS.md`](DESPLIEGUE_AWS.md):
- Crea la instancia `lab-clinico`, con usuario maestro `lab_owner` y base inicial `lab_clinico`.
- Abre el puerto 5432 solo a tu IP.
- Copia el **Endpoint** de la instancia.

### A2. Abrir Git Bash en la carpeta del proyecto

```bash
cd ~/proyectos/lab-clinico-db
```

### A3. Descargar la imagen del cliente

Esto se hace una sola vez, para que no se descargue durante el video:

```bash
docker pull postgres:16
```

### A4. Definir la conexión

Cambia el endpoint por el tuyo. El último comando pide la contraseña de `lab_owner` sin mostrarla.

```bash
export PGHOST=lab-clinico.xxxxxxxxxxxx.us-east-1.rds.amazonaws.com
```

```bash
export PGPORT=5432 PGUSER=lab_owner PGDATABASE=lab_clinico PGSSLMODE=require
```

```bash
read -s -p "Contraseña de lab_owner: " PGPASSWORD; export PGPASSWORD; echo
```

### A5. Probar la conexión

Debe imprimir la versión de PostgreSQL 16:

```bash
docker run --rm -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD -e PGDATABASE -e PGSSLMODE postgres:16 psql -c "select version();"
```

### A6. Ensayo completo del despliegue

**Anota cuánto tarda.** El script imprime los segundos de cada paso.

```bash
./scripts/deploy_remoto.sh
```

### A7. Dejar la base vacía para el video

Este comando borra el esquema `lab`:

```bash
docker run --rm -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD -e PGDATABASE -e PGSSLMODE postgres:16 psql -c "DROP SCHEMA IF EXISTS lab CASCADE;"
```

### A8. Si un comando con `-it` falla con "the input device is not a TTY"

Desde ese momento usa en el video la variante con `winpty` que aparece junto a cada comando interactivo.

## Parte B. Justo antes de grabar

1. **Revisa la instancia.** En la consola de AWS, la instancia debe decir **Available**. Si cambiaste de red,
   actualiza la regla del security group a tu IP actual (paso 2 de la guía).
2. **Prepara la terminal.** Abre Git Bash y ejecuta otra vez A2 y A4: la terminal debe tener las variables
   antes de grabar. Después comprueba la conexión con A5 y limpia la pantalla:

   ```bash
   clear
   ```

3. **Pon la letra grande.** En Git Bash: clic derecho → Options → Text → tamaño 18 o más.
4. **Deja estas ventanas listas para cambiar entre ellas:**
   - **PDF** del documento, abierto en la portada.
   - **Consola de AWS** en RDS → Databases → `lab-clinico`.
   - **Git Bash.**
   - **Este guion**, en otra pantalla o impreso.
5. **Silencia las notificaciones** de Windows (modo No molestar).
6. **Graba** con OBS Studio o con Win + Alt + R, en 1080p y con micrófono.

---

## Parte C. Grabación

### Escena 1. Presentación y problema (0:00 – 0:30)

**Pantalla:** portada del PDF.

**Dices:**
> "Hola, soy Ángel Eduardo Chamé Pérez, de la materia Base de datos en la nube. Voy a presentar la base de
> datos de un laboratorio de análisis clínicos que atiende unos 150 pacientes al día. Cada paciente llega con
> una solicitud de varios estudios; se le toman muestras, se procesan en equipos y un químico valida el
> resultado. La base tiene que guardar todo ese ciclo como historial clínico, aunque el paciente ya no
> regrese, y además soportar estudios repetidos, equipos fuera de servicio y un volumen que crece todos los
> días."

### Escena 2. Elección del gestor (0:30 – 1:20)

**Pantalla:** PDF, tabla "Comparación ponderada de gestores" (sección 2.2).

**Dices:**
> "El caso no imponía un gestor, así que comparé tres: PostgreSQL 16, MySQL 8.4 y SQL Server 2022 Express,
> con siete criterios ponderados. Los que más pesan son la integridad de los datos clínicos y el costo,
> porque esta base nunca deja de crecer. PostgreSQL obtuvo 97 de 100, MySQL 75 y SQL Server Express 68."
>
> "Las razones concretas son tres. Primero, PostgreSQL me deja declarar reglas dentro de la base, por ejemplo
> una restricción de exclusión que impide que dos rangos de referencia de un mismo estudio se traslapen por
> edad. Segundo, SQL Server Express limita cada base a 10 GB, y en un escenario de diez veces más volumen
> llego a esa cifra en unos cinco años. Tercero, MySQL no permite llaves foráneas en tablas particionadas,
> justo en las tablas que más crecen."

### Escena 3. Por qué Amazon RDS (1:20 – 2:05)

**Pantalla:** consola de AWS, instancia `lab-clinico`.
1. Pestaña **Configuration**: muestra el motor PostgreSQL 16, la clase `db.t4g.micro` y el almacenamiento.
2. Pestaña **Connectivity & security**: muestra el endpoint y el security group. Abre la regla de entrada.
3. Pestaña **Maintenance & backups**: muestra la retención de respaldos.

**Dices:**
> "Para la nube elegí Amazon RDS for PostgreSQL. Es el mismo PostgreSQL 16, así que mis scripts corren sin
> cambios, pero administrado: AWS aplica los parches y hace respaldos automáticos, que aquí guardo siete
> días. Uso una instancia db.t4g.micro del plan gratuito, que es suficiente porque la base crece unos 200 MB
> por año. Cuando crezca, solo cambio el tipo de instancia o agrego una réplica de lectura, sin migrar
> datos."
>
> (En la regla de entrada) "Por seguridad, el puerto 5432 solo acepta conexiones desde mi IP, y RDS exige
> conexión cifrada con SSL. La instancia ya está creada, pero vacía: a partir de aquí despliego todo desde
> cero, sin cortes."

### Escena 4. La base está vacía (2:05 – 2:35)

**Pantalla:** Git Bash.

**Comandos** (uno por uno):

```bash
echo $PGHOST
```

```bash
docker run --rm -it -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD -e PGDATABASE -e PGSSLMODE postgres:16 psql
```

Variante si necesitaste `winpty` en A8:

```bash
winpty docker run --rm -it -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD -e PGDATABASE -e PGSSLMODE postgres:16 psql
```

Ya dentro de `psql`:

```sql
select version();
```

```sql
\dn
```

```sql
\dt lab.*
```

```sql
\q
```

**Dices:**
> "Me conecto a RDS desde mi computadora; este es el endpoint de la instancia. La versión es PostgreSQL 16
> corriendo en AWS. La lista de esquemas solo tiene public, y no hay ninguna tabla del laboratorio: la base
> está vacía."

### Escena 5. Lanzar el despliegue y explicar el diseño (2:35 – 3:50)

**Pantalla:** Git Bash, y cuando empiece la carga de datos cambias al diagrama E-R del PDF (figura 1).

**Comando:**

```bash
./scripts/deploy_remoto.sh
```

**Dices** (mientras aparecen los primeros scripts):
> "Este script se conecta a RDS con SSL y ejecuta en orden siete scripts: el esquema con 18 tablas, las
> restricciones, los índices, los triggers, las vistas, los roles y al final la carga de un año de
> operación. Se detiene ante el primer error."

(Cuando veas `-- 07_seed.sql`, cambia al diagrama E-R y deja la terminal corriendo.)

> "Mientras carga los datos, explico el diseño. En azul están los catálogos: paciente, médico, estudio con
> sus valores de referencia por sexo y edad, personal y equipo. En verde está el flujo: solicitud,
> solicitud_estudio, muestra, procesamiento y resultado. En morado, las tablas puente: qué muestras requiere
> cada estudio y qué equipos lo pueden hacer. En naranja, la auditoría."
>
> "Tomé cuatro decisiones de diseño. Uno: solicitud_estudio tiene su propio estado, porque en una misma
> visita un estudio puede estar listo y otro pendiente. Dos: repetir un estudio crea un procesamiento nuevo
> con intento 2 y un motivo obligatorio; nunca se sobrescribe, porque el resultado anterior es parte del
> expediente. Tres: cada cambio de un resultado lo guarda un trigger en resultado_historial, con el usuario y
> el motivo, y esa tabla no se puede modificar ni borrar. Cuatro: ninguna llave foránea borra en cascada;
> los pacientes se dan de baja con un campo activo, porque un historial clínico no se elimina."

### Escena 6. Índices y dimensionamiento (3:50 – 5:05)

**Pantalla:** PDF.
1. Tabla "Tiempos de ejecución con y sin índices" (sección 6.1).
2. Tabla "Espacio por tabla" y la gráfica de crecimiento (sección 8).

**Dices:**
> "Cada uno de los 15 índices responde a una consulta concreta. No indexé por si acaso, porque cada índice
> encarece las inserciones, que son la operación más frecuente. Por ejemplo, la cola de muestras pendientes
> usa un índice parcial que solo guarda los tubos sin procesar: con él la consulta es 120 veces más rápida, y
> el índice de estudios pendientes mide 16 kilobytes contra 5 megas de uno completo."
>
> "Para el dimensionamiento no estimé a ojo: cargué un año completo y medí. Con 150 pacientes y unos tres
> estudios por visita son 1.2 millones de filas y 200 MB por año. A cinco años es alrededor de 1 GB; con
> diez veces más volumen, unos 10 GB, y dos veces y media eso contando respaldos y bitácora. Para el
> escenario base bastan 2 núcleos y 4 GB de RAM. Para el de diez veces, una prueba con 5 millones de filas
> mostró que conviene particionar los resultados por mes e indexar las fechas con BRIN: ese índice mide
> 32 KB en lugar de 107 MB, con el mismo tiempo de consulta."

**Si la carga todavía no termina:** adelanta aquí la Escena 9 (pruebas documentadas) y regresa a la terminal
cuando acabe.

### Escena 7. Resultado del despliegue (5:05 – 5:25)

**Pantalla:** Git Bash, la salida final del script ("== 3. Verificación ==").

No hay comando nuevo: solo señala la salida.

**Dices:**
> "El despliegue terminó sin errores: 18 tablas, 209 MB, y la carga tardó [di aquí los segundos que marca la
> pantalla]. Es exactamente lo mismo que obtengo en mi entorno local con Docker."

### Escena 8. Pruebas en vivo como técnico (5:25 – 6:40)

**Pantalla:** Git Bash.

**Comandos** (uno por uno):

```bash
clear
```

```bash
docker run --rm -it -e PGHOST -e PGPORT -e PGSSLMODE postgres:16 psql "dbname=lab_clinico user=u_tecnico"
```

Variante con `winpty`:

```bash
winpty docker run --rm -it -e PGHOST -e PGPORT -e PGSSLMODE postgres:16 psql "dbname=lab_clinico user=u_tecnico"
```

Cuando pida la contraseña, escribe `u_tecnico_2026` (no se ve al escribir) y presiona Enter.

```sql
\dt
```

```sql
SELECT (SELECT count(*) FROM solicitud) AS solicitudes, (SELECT count(*) FROM resultado) AS resultados, (SELECT count(*) FROM resultado_historial) AS versiones;
```

```sql
SELECT id_solicitud, clave, estudio, codigo_barras, horas_desde_toma FROM v_pendientes_con_muestra ORDER BY horas_desde_toma DESC LIMIT 5;
```

```sql
SELECT * FROM v_equipo_estado WHERE estado <> 'operativo';
```

```sql
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal) SELECT id_solicitud_estudio, 5, 4 FROM solicitud_estudio WHERE estado <> 'pendiente' AND id_estudio = 6 LIMIT 1;
```

```sql
DELETE FROM resultado WHERE id_resultado = 1;
```

```sql
SELECT version, operacion, valor_numerico, estado, usuario_bd, fecha_cambio FROM resultado_historial WHERE id_resultado = 1;
```

```sql
\q
```

**Dices** (una frase por comando):
> (al conectarte) "Ahora entro como técnico de laboratorio, no como administrador."
>
> (`\dt`) "Aquí están las 18 tablas."
>
> (conteos) "Un año de operación: 54 mil solicitudes, 163 mil resultados y 327 mil versiones en el
> historial."
>
> (pendientes) "Esta es la consulta de uno de los requerimientos nuevos: estudios pendientes cuya muestra ya
> se tomó, ordenados por cuántas horas llevan esperando."
>
> (equipos) "El equipo 5 está fuera de servicio y el 13 en mantenimiento."
>
> (INSERT) "Si intento procesar un estudio en el equipo 5, la base lo rechaza con un trigger, aunque lo
> intente directamente con SQL."
>
> (DELETE) "Y el técnico no puede borrar un resultado: permiso denegado. Los roles tienen privilegio mínimo."
>
> (historial) "Cada resultado guarda sus versiones: cuándo se capturó y cuándo se validó."

### Escena 9. Pruebas documentadas (6:40 – 7:05)

**Pantalla:** PDF, sección 10 (Pruebas): la tabla de resumen y la gráfica de pgbench.

**Dices:**
> "Además probé todo con 23 casos que guardan su salida real: los flujos y las ocho consultas, 34 datos
> inválidos y valores límite que la base rechazó con el nombre de la regla, permisos por rol, 5 millones de
> filas y concurrencia. Con dos químicos corrigiendo el mismo resultado no se perdió ninguna actualización,
> y con 100 clientes simultáneos no falló ni una transacción."

### Escena 10. Conclusión (7:05 – 7:35)

**Pantalla:** PDF, sección 12 (Conclusiones).

**Dices:**
> "La solución es adecuada para el laboratorio: la integridad está dentro de la base y el despliegue en AWS
> se reproduce desde cero con un solo script. Las pruebas también encontraron problemas reales que
> corregí, como triggers que dependían de la configuración de la sesión. Tiene límites: con diez veces más
> volumen hay que particionar y archivar el historial, y por arriba de 50 usuarios escribiendo al mismo
> tiempo el servidor se satura por CPU. En la siguiente versión agregaría una réplica de lectura y alta
> disponibilidad. Gracias."

---

## Parte D. Después de grabar

1. **No consumir créditos.** Detén o elimina la instancia, según el paso 6 de `DESPLIEGUE_AWS.md`.
2. **Sube el video a YouTube como "no listado":**
   1. Entra a [studio.youtube.com](https://studio.youtube.com). Si no tienes canal, YouTube te pide crearlo.
   2. Crear → Subir videos → elige el archivo.
   3. Título sugerido: "Base de datos para laboratorio de análisis clínicos: diseño, dimensionamiento y
      despliegue en AWS RDS (PostgreSQL)".
   4. En "¿Es contenido para niños?" elige "No".
   5. En Visibilidad elige **No listado** y guarda.
   6. Copia el enlace y pégalo en la entrega.

## Plan B (si AWS falla el día de la grabación)

Haz las mismas escenas 4 a 8 con la base local. Por ejemplo, la Escena 4 queda
`docker run --rm -it -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD -e PGDATABASE -e PGSSLMODE postgres:16 psql`
igual que arriba.

Antes, cambia las variables con estos dos comandos:

```bash
docker compose up -d
```

```bash
export PGHOST=host.docker.internal PGPORT=5433 PGUSER=postgres PGPASSWORD=postgres_local_2026 PGDATABASE=lab_clinico PGSSLMODE=disable
```

Después, deja la base vacía con el comando de A7 antes de grabar. En el video, explica que AWS no estuvo
disponible.
