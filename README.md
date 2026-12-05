# Base de datos para un laboratorio de análisis clínicos

Diseño, dimensionamiento, despliegue y pruebas de la base de datos de un laboratorio que atiende ~150 pacientes
al día: pacientes, médicos, catálogo de estudios con valores de referencia, solicitudes, muestras,
procesamiento en equipos, resultados con historial de versiones, personal y equipos.

**Gestor:** PostgreSQL 16: en Docker para desarrollo y pruebas, y en Amazon RDS for PostgreSQL como entorno
en la nube. La justificación (matriz ponderada contra MySQL 8.4 y SQL Server 2022 Express) está en el
documento.

## Despliegue en AWS

La guía paso a paso (crear la instancia RDS, abrir la red y cargar los scripts) está en
[`docs/DESPLIEGUE_AWS.md`](docs/DESPLIEGUE_AWS.md). El despliegue usa `scripts/deploy_remoto.sh`, que ejecuta
los mismos scripts contra el servidor indicado en `PGHOST`, `PGUSER`, `PGPASSWORD` y `PGDATABASE`.

## Despliegue local desde cero

Requisitos: Docker Desktop (o Docker Engine con el plugin `compose`).

```bash
./scripts/deploy.sh          # Linux, macOS o Git Bash
```

```powershell
.\scripts\deploy.ps1         # Windows PowerShell
```

El script borra el contenedor y el volumen anteriores, levanta PostgreSQL 16 y ejecuta en orden:

| Script | Contenido |
|---|---|
| `sql/01_schema.sql` | Esquema `lab` y 18 tablas |
| `sql/02_constraints.sql` | 23 FK, 10 UNIQUE, 37 CHECK y 1 EXCLUDE |
| `sql/03_indexes.sql` | 15 índices secundarios (incluye parciales) |
| `sql/04_triggers.sql` | Reglas de negocio y auditoría (10 triggers) |
| `sql/05_views.sql` | 7 vistas para las consultas del caso |
| `sql/06_roles.sql` | Roles `lab_admin`, `lab_recepcion`, `lab_tecnico`, `lab_medico_lectura` |
| `sql/07_seed.sql` | Catálogos y un año de operación simulada (~1.2 millones de filas) |

Tarda alrededor de un minuto. Conexión: `psql -h localhost -p 5433 -U postgres -d lab_clinico`
(contraseña local `postgres_local_2026`; usuarios de ejemplo `u_recepcion`, `u_tecnico`, `u_medico`,
`u_admin` con contraseña `<usuario>_2026`). Son credenciales de un entorno local de práctica.

## Pruebas

```bash
./tests/run_tests.sh         # los 23 casos
./tests/run_tests.sh 14 17   # solo algunos
```

Cada caso (`tests/casos/`) lleva en su encabezado el escenario, la entrada, las operaciones y el resultado
esperado. La salida de cada uno se guarda en `tests/evidencias/`.

| Grupo | Casos |
|---|---|
| Datos válidos y flujo completo | CP-01, CP-02 |
| Consultas requeridas Q1–Q8 | CP-03 a CP-10 |
| Actualización y eliminación | CP-11, CP-12, CP-13 |
| Valores límite | CP-14, CP-15, CP-16 |
| Datos rechazados y permisos | CP-17, CP-18 |
| Volumen (índices, 5 M de filas, particiones, tamaño) | CP-19, CP-20, CP-22 |
| Concurrencia (bloqueos, interbloqueo, pgbench con 100 clientes) | CP-21, CP-23 |

## Documentación

- `docs/latex/main.tex` y `docs/latex/main.pdf`: documentación técnica, pruebas, evidencias y conclusiones.
- `docs/diagramas/er.pdf`: modelo relacional (`python docs/diagramas/er.py` lo regenera).
- `docs/guion_video.md`: guion cronometrado del video con los comandos del despliegue en vivo.

Para recompilar el PDF: `cd docs/latex && latexmk -pdf main.tex` (el diccionario de datos se regenera con
`python generar_diccionario.py` con la base levantada).
