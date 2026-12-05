# Despliegue en AWS (Amazon RDS for PostgreSQL)

La base se despliega en dos entornos:

| Entorno | Para qué | Cómo |
|---|---|---|
| Local (Docker) | Desarrollo y las 23 pruebas | `./scripts/deploy.sh` |
| Nube (Amazon RDS) | Entorno administrado, como en producción | Esta guía + `./scripts/deploy_remoto.sh` |

Los scripts SQL son los mismos en los dos. `deploy_remoto.sh` se probó contra un PostgreSQL 16 con un usuario
**sin privilegios de superusuario** (igual que el usuario maestro de RDS): cargó las 18 tablas y los
1.2 millones de filas, y los triggers y roles funcionaron.

## Por qué Amazon RDS

- **Es PostgreSQL 16 administrado.** No hay que instalar nada: AWS se encarga de parches, respaldos
  automáticos y monitoreo. Los scripts del proyecto corren sin cambios.
- **Cabe en el plan gratuito.** RDS ofrece el plan gratuito en instancias `db.t3.micro` y `db.t4g.micro`
  para PostgreSQL. Las cuentas creadas después del 15 de julio de 2025 reciben créditos (100 USD, más hasta
  100 USD por activar servicios) válidos hasta 12 meses. La base mide ~0.2 GB por año, muy por debajo
  del almacenamiento mínimo.
- **Crece sin migrar.** El dimensionamiento pide 2 vCPU y 4 GB para el escenario base y 4–8 vCPU y 16 GB
  para el ×10: en RDS es cambiar el tipo de instancia. Las réplicas de lectura y la alta disponibilidad
  Multi-AZ que propone el análisis de límites son opciones de la misma consola.

## Requisitos

1. Una cuenta de AWS (la creación pide tarjeta, aunque se use el plan gratuito).
2. En tu computadora: Git Bash y Docker Desktop (ya los usas). No hace falta instalar `psql`: el script usa
   el cliente de la imagen `postgres:16` si no lo encuentra.

## 1. Crear la instancia

1. Entra a la consola de AWS y elige una región cercana, por ejemplo **US East (N. Virginia) us-east-1**
   (arriba a la derecha).
2. Busca **RDS** → **Databases** → **Create database**.
3. Llena el formulario:

| Campo | Valor |
|---|---|
| Creation method | **Standard create** (o *Full configuration*) |
| Engine | **PostgreSQL** |
| Engine version | La más reciente **16.x** |
| Templates | **Free tier** |
| DB instance identifier | `lab-clinico` |
| Master username | `lab_owner` |
| Credentials management | **Self managed**, escribe una contraseña y guárdala |
| Instance class | `db.t4g.micro` (o `db.t3.micro`) |
| Storage | gp3, 20 GiB, sin autoescalado |
| Compute resource | **Don't connect to an EC2 compute resource** |
| Public access | **Yes** (para conectarte desde tu computadora) |
| VPC security group | **Create new**: `lab-clinico-sg` |
| Database authentication | Password authentication |
| Additional configuration → Initial database name | **`lab_clinico`** (si lo dejas vacío no se crea la base) |
| Backup retention | 7 días |

4. **Create database**. Tarda unos minutos; espera a que el estado diga **Available**.
5. Abre la instancia y copia el **Endpoint** (algo como
   `lab-clinico.xxxxxxxxxxxx.us-east-1.rds.amazonaws.com`).

## 2. Permitir tu conexión

1. En la instancia, pestaña **Connectivity & security**, abre el security group `lab-clinico-sg`.
2. **Edit inbound rules** → la regla de tipo **PostgreSQL (5432)** debe tener como origen **My IP**.
   Si cambias de red (otra casa, la escuela), actualiza la regla.
3. Nunca abras el puerto a `0.0.0.0/0`.

## 3. Desplegar los scripts

En Git Bash, dentro de la carpeta del repositorio:

```bash
export PGHOST=lab-clinico.xxxxxxxxxxxx.us-east-1.rds.amazonaws.com   # tu endpoint
export PGPORT=5432 PGUSER=lab_owner PGDATABASE=lab_clinico PGSSLMODE=require
read -s -p "Contraseña: " PGPASSWORD; export PGPASSWORD; echo

./scripts/deploy_remoto.sh
```

El script se conecta con SSL, ejecuta `01_schema.sql` … `07_seed.sql` deteniéndose en el primer error y al
final muestra las 18 tablas y el tamaño de la base. En local la carga tarda ~45 s; una `db.t4g.micro` tiene
2 vCPU y 1 GB de RAM, así que puede tardar varios minutos. Para solo crear la estructura:
`./scripts/deploy_remoto.sh --sin-datos`.

## 4. Conectarte y probar

```bash
# Sesión interactiva como el técnico (contraseña de ejemplo u_tecnico_2026)
docker run --rm -it postgres:16 psql "host=$PGHOST dbname=lab_clinico user=u_tecnico sslmode=require"
```

```sql
-- Estudios pendientes con muestra ya tomada
SELECT id_solicitud, clave, estudio, codigo_barras, horas_desde_toma
FROM v_pendientes_con_muestra ORDER BY horas_desde_toma DESC LIMIT 5;

-- Integridad: procesar en el equipo fuera de servicio (debe fallar)
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal)
SELECT id_solicitud_estudio, 5, 4 FROM solicitud_estudio
WHERE estado <> 'pendiente' AND id_estudio = 6 LIMIT 1;
-- ERROR:  El equipo 5 no está operativo (estado: fuera_servicio)
```

Si Git Bash responde "the input device is not a TTY", antepón `winpty` al comando `docker run`.

También puedes conectarte con DBeaver o pgAdmin con los mismos datos (host = endpoint, puerto 5432, SSL
requerido).

## 5. Seguridad en la nube

- **Contraseñas.** Las de `06_roles.sql` (`u_tecnico_2026`, etc.) son de ejemplo. En la nube cámbialas
  después del despliegue:
  `ALTER ROLE u_tecnico PASSWORD 'otra-contraseña';` (conectado como `lab_owner`).
- **Red.** Solo tu IP puede llegar al puerto 5432 y RDS exige SSL por omisión en PostgreSQL 15 o superior.
- **Usuario maestro.** `lab_owner` solo para desplegar; la operación diaria usa los roles con privilegio
  mínimo (`u_recepcion`, `u_tecnico`, `u_medico`).

## 6. Al terminar (para no consumir créditos)

- **Stop temporarily** detiene la instancia hasta 7 días (AWS la vuelve a encender después).
- Cuando ya no la necesites: **Actions → Delete**. Puedes crear un *final snapshot* para recuperarla.
- Revisa **Billing → Free Tier** para ver el consumo de créditos.

## Referencias

- [Amazon RDS Free Tier](https://aws.amazon.com/rds/free/)
- [AWS Free Tier: bases de datos](https://aws.amazon.com/free/database/)
