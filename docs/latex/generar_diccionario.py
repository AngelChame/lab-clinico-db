"""Genera secciones/04_diccionario_tablas.tex a partir del catálogo de PostgreSQL.

Requiere el contenedor lab_clinico_db en ejecución. Uso: python docs/latex/generar_diccionario.py
Los tipos, nulos y llaves salen de la base; las descripciones, del diccionario DESC.
"""
import subprocess
from pathlib import Path

SQL = r"""
WITH llaves AS (
  SELECT c.conrelid, a.attname, string_agg(
           CASE c.contype WHEN 'p' THEN 'PK'
                          WHEN 'u' THEN 'UQ'
                          WHEN 'f' THEN 'FK ' || cf.relname END, ', ' ORDER BY c.contype DESC) AS k
  FROM pg_constraint c
  JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = ANY (c.conkey)
  LEFT JOIN pg_class cf ON cf.oid = c.confrelid
  WHERE c.contype IN ('p','u','f') AND c.connamespace = 'lab'::regnamespace
  GROUP BY c.conrelid, a.attname)
SELECT cl.relname, a.attname, format_type(a.atttypid, a.atttypmod),
       CASE WHEN a.attnotnull THEN 'No' ELSE 'Sí' END,
       coalesce(l.k, ''),
       coalesce(obj_description(cl.oid), '')
FROM pg_class cl
JOIN pg_attribute a ON a.attrelid = cl.oid AND a.attnum > 0 AND NOT a.attisdropped
LEFT JOIN llaves l ON l.conrelid = cl.oid AND l.attname = a.attname
WHERE cl.relnamespace = 'lab'::regnamespace AND cl.relkind = 'r'
ORDER BY cl.relname, a.attnum;
"""

ORDEN = ["paciente", "antecedente_paciente", "medico", "personal", "estudio", "valor_referencia",
         "tipo_muestra", "estudio_tipo_muestra", "equipo", "estudio_equipo", "equipo_estado_historial",
         "solicitud", "solicitud_estudio", "muestra", "solicitud_estudio_muestra", "procesamiento",
         "resultado", "resultado_historial"]

DESC = {
    "curp": "Clave Única de Registro de Población (formato validado).",
    "fecha_nacimiento": "Entre 1900-01-01 y hoy (CHECK + trigger).",
    "sexo": "F o M (en valor\\_referencia también A = ambos).",
    "activo": "Baja lógica: false en lugar de borrar.",
    "fecha_registro": "Fecha de alta.",
    "telefono": "10 dígitos.",
    "email": "Formato usuario@dominio.",
    "tipo": "alergia, enfermedad\\_crónica, medicamento, cirugía, embarazo, otro.",
    "cedula_profesional": "Cédula profesional (7 u 8 dígitos).",
    "especialidad": "Especialidad del médico.",
    "numero_empleado": "Identificador interno del empleado.",
    "puesto": "químico, técnico de laboratorio, flebotomista, recepcionista.",
    "clave": "Clave corta del estudio (p.\\ ej.\\ QC01).",
    "area": "Área del laboratorio (7 valores).",
    "unidad": "Unidad de medida del resultado.",
    "tipo_resultado": "numérico o texto.",
    "tiempo_entrega_h": "Horas comprometidas de entrega (1 a 720).",
    "precio": "Precio en pesos (\\textgreater= 0).",
    "requiere_ayuno": "Indica si el paciente debe ir en ayunas.",
    "edad_min": "Edad mínima del rango (0 a 120).",
    "edad_max": "Edad máxima del rango (\\textgreater= edad\\_min).",
    "valor_min": "Límite inferior normal (\\textless{} valor\\_max).",
    "valor_max": "Límite superior normal.",
    "texto_referencia": "Referencia de estudios cualitativos.",
    "contenedor": "Tubo o frasco.",
    "volumen_ml": "Volumen requerido.",
    "cantidad": "Número de muestras de ese tipo (1 a 5).",
    "numero_serie": "Número de serie del fabricante.",
    "estado": "Valores fijos validados por CHECK (ver sección de restricciones).",
    "fecha_adquisicion": "Fecha de compra.",
    "fecha_inicio": "Inicio del periodo o del análisis.",
    "fecha_fin": "Fin (NULL = vigente o en curso; \\textgreater= inicio).",
    "motivo": "Razón del cambio (SET lab.motivo).",
    "fecha_solicitud": "Fecha y hora de la solicitud.",
    "observaciones": "Notas de recepción.",
    "codigo_barras": "Código de la etiqueta del tubo.",
    "fecha_toma": "Fecha y hora de la toma.",
    "motivo_rechazo": "Obligatorio si la muestra se rechaza.",
    "intento": "1 = primera corrida; \\textgreater{} 1 = repetición (máx. 5).",
    "es_repeticion": "Columna generada: intento \\textgreater{} 1.",
    "motivo_repeticion": "Obligatorio cuando intento \\textgreater{} 1.",
    "valor_numerico": "Resultado cuantitativo.",
    "valor_texto": "Resultado cualitativo.",
    "fuera_rango": "Calculado por trigger con el rango del sexo y edad.",
    "fecha_resultado": "Captura del resultado.",
    "fecha_validacion": "Validación por el químico.",
    "version": "Sube en cada cambio relevante.",
    "usuario_modifica": "Usuario de BD del último cambio (trigger).",
    "operacion": "INSERT o UPDATE.",
    "usuario_bd": "Usuario que hizo el cambio.",
    "fecha_cambio": "Momento del cambio.",
    "descripcion": "Descripción del antecedente.",
    "nombre": "Nombre.",
    "apellidos": "Apellidos.",
    "apellido_paterno": "Apellido paterno.",
    "apellido_materno": "Apellido materno.",
    "direccion": "Domicilio.",
    "marca": "Fabricante.",
    "modelo": "Modelo.",
}


def esc(t):
    return t.replace("_", "\\_").replace("%", "\\%").replace("&", "\\&")


def main():
    out = subprocess.run(
        ["docker", "exec", "-i", "lab_clinico_db", "psql", "-X", "-U", "postgres", "-d", "lab_clinico",
         "-tA", "-F", "\t", "-c", SQL],
        capture_output=True, text=True, encoding="utf-8", check=True).stdout
    tablas = {}
    comentarios = {}
    for linea in out.strip().splitlines():
        t, col, tipo, nulo, k, com = linea.split("\t")
        tablas.setdefault(t, []).append((col, tipo, nulo, k))
        comentarios[t] = com
    partes = []
    for t in ORDEN:
        partes.append(f"\\subsection*{{\\tb{{{esc(t)}}}}}\n")
        if comentarios.get(t):
            partes.append(esc(comentarios[t]) + "\n\n")
        partes.append("\\begingroup\\footnotesize\n\\begin{longtable}{@{}>{\\ttfamily}p{3.5cm} p{3.0cm} c p{2.6cm} p{5.2cm}@{}}\n"
                      "\\toprule \\textbf{\\rmfamily Campo} & \\textbf{Tipo} & \\textbf{Nulo} & \\textbf{Llave} & \\textbf{Descripción} \\\\ \\midrule\n")
        for col, tipo, nulo, k in tablas[t]:
            d = DESC.get(col, "Identificador." if col.startswith("id_") and "PK" in k else
                          "Referencia." if col.startswith("id_") else "")
            tipo = tipo.replace("character varying", "varchar").replace("timestamp with time zone", "timestamptz") \
                       .replace("character", "char")
            partes.append(f"{esc(col)} & {esc(tipo)} & {nulo} & {esc(k)} & {d} \\\\\n")
        partes.append("\\bottomrule\n\\end{longtable}\n\\endgroup\n\n")
    destino = Path(__file__).resolve().parent / "secciones" / "04_diccionario_tablas.tex"
    destino.write_text("% Generado por generar_diccionario.py; no editar a mano.\n" + "".join(partes), encoding="utf-8")
    print("Generado:", destino)


if __name__ == "__main__":
    main()
