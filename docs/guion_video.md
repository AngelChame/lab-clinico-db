# Guion del video (4 min 30 s)

Base de datos para un laboratorio de análisis clínicos: diseño, dimensionamiento y despliegue.

## Antes de grabar

1. Abre Docker Desktop y espera a que diga "Engine running".
2. Deja abiertas tres ventanas:
   - El PDF del documento en la página del diagrama E-R (figura 1) y otra pestaña en la tabla de dimensionamiento.
   - Una terminal (Git Bash o PowerShell) en la carpeta `lab-clinico-db`, con letra grande (18 pt o más).
   - Este guion en otra pantalla o impreso.
3. Borra cualquier despliegue previo para que el video empiece de cero: `docker compose down -v`.
4. Graba con OBS Studio o con la grabadora de Xbox (Win + Alt + R), en 1080p, con micrófono.
5. Ensaya una vez con cronómetro. El despliegue tarda unos 60 s: habla mientras corre.

## Guion

| Tiempo | Pantalla | Qué decir |
|---|---|---|
| **0:00 – 0:30** Problema | Portada del PDF | "Un laboratorio de análisis clínicos atiende unos 150 pacientes al día. Cada paciente trae una solicitud con varios estudios; se toman muestras, se procesan en equipos y un químico valida el resultado. La base de datos tiene que guardar todo ese ciclo como historial clínico, aunque el paciente ya no regrese, y además soportar repeticiones de estudios, equipos fuera de servicio y un volumen que crece todos los días." |
| **0:30 – 1:30** Diseño | Diagrama E-R | "Son 18 tablas. En azul los catálogos: paciente, médico, estudio con sus valores de referencia por sexo y edad, personal y equipo. En verde el flujo: solicitud, solicitud_estudio, que resuelve la relación muchos a muchos y es la unidad de trabajo con su propio estado, muestra, procesamiento y resultado. En morado las tablas puente: qué muestras requiere cada estudio y qué equipos lo pueden hacer. En naranja la auditoría." <br><br> "Tres decisiones importantes. Uno: una repetición es un procesamiento nuevo con intento 2 y un motivo obligatorio; nunca se sobrescribe. Dos: cada cambio de un resultado lo guarda un trigger en resultado_historial, que no se puede borrar. Tres: ninguna llave foránea borra en cascada; los pacientes se dan de baja con un campo activo. Los triggers también impiden procesar en un equipo fuera de servicio o un estudio sin muestra." |
| **1:30 – 2:15** Dimensionamiento | Tabla de dimensionamiento | "Con 150 pacientes y unos 3 estudios por visita son cerca de 160 mil estudios al año y 1.2 millones de filas contando muestras, procesamientos, resultados e historial. Medí el tamaño real después de cargar un año: unos 200 MB. A cinco años es alrededor de 1 GB; en un escenario de diez veces más volumen, unos 10 GB, y más del doble contando respaldos y bitácora. Ese escenario toca el límite de 10 GB de SQL Server Express; por eso, y por la integridad que puedo declarar en la base, elegí PostgreSQL. Con 2 núcleos, 4 GB de RAM y un disco de 50 GB alcanza para el escenario base; para el de diez veces, conviene particionar resultados por mes y tener una réplica de lectura. Hay cuatro roles con privilegio mínimo: administrador, recepción, técnico y médico de solo lectura." |
| **2:15 – 3:45** Despliegue en vivo | Terminal | Escribe y explica mientras corre (ver comandos abajo). "Uso PostgreSQL 16 en Docker. Este script borra todo y despliega desde cero: levanta el contenedor y ejecuta en orden el esquema, las restricciones, los índices, los triggers, las vistas, los roles y la carga de un año de operación." (mientras carga) "La carga genera 19 mil pacientes, 55 mil solicitudes y 160 mil resultados con generate_series." <br><br> Al terminar, ejecuta las consultas. "Aquí están los estudios pendientes cuya muestra ya se tomó, que era un requerimiento nuevo. Y aquí intento procesar en el equipo 5, que está fuera de servicio: la base lo rechaza." |
| **3:45 – 4:30** Conclusión | Terminal o PDF (conclusiones) | "La solución es adecuada porque la integridad está en la base: 23 llaves foráneas, 37 CHECK y 10 triggers que probé con 23 casos, incluidos datos inválidos, 5 millones de filas y 100 usuarios simultáneos sin una sola transacción fallida. Una limitación: con un volumen diez veces mayor, la tabla de resultados debería particionarse por mes y el historial archivarse; en la siguiente versión también agregaría alta disponibilidad con una réplica." |

## Comandos para el despliegue en vivo

```bash
# 1. Despliegue desde cero (~60 s)
./scripts/deploy.sh
```

En PowerShell: `.\scripts\deploy.ps1`

```bash
# 2. Entrar a la base
docker exec -it lab_clinico_db psql -U postgres -d lab_clinico
```

```sql
-- 3. Consulta representativa: estudios pendientes con muestra ya tomada
SET search_path TO lab;
SELECT id_solicitud, clave, estudio, codigo_barras, horas_desde_toma
FROM v_pendientes_con_muestra ORDER BY horas_desde_toma DESC LIMIT 5;

-- 4. Prueba de integridad: procesar en el equipo fuera de servicio (debe fallar)
SELECT * FROM v_equipo_estado WHERE estado <> 'operativo';
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal)
SELECT id_solicitud_estudio, 5, 4 FROM solicitud_estudio
WHERE estado <> 'pendiente' AND id_estudio = 6 LIMIT 1;

-- 5. (Si sobra tiempo) Historial de versiones de un resultado
SELECT version, operacion, valor_numerico, estado, fecha_cambio
FROM resultado_historial WHERE id_resultado = 1;
\q
```

## Subir a YouTube como "no listado"

1. Entra a [studio.youtube.com](https://studio.youtube.com). Si no tienes canal, YouTube te pide crearlo la primera vez.
2. Crear → Subir videos → elige el archivo.
3. Título sugerido: "Base de datos para laboratorio de análisis clínicos: diseño, dimensionamiento y despliegue (PostgreSQL)".
4. En "¿Es contenido para niños?" elige "No".
5. En Visibilidad elige **No listado** y guarda.
6. Copia el enlace y pégalo en la entrega.
