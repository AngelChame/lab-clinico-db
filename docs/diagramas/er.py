"""Genera el diagrama entidad-relación (modelo relacional) del laboratorio.

Uso: python docs/diagramas/er.py   ->  docs/diagramas/er.pdf y docs/diagramas/er.png
Solo requiere matplotlib.
"""
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

SALIDA = Path(__file__).resolve().parent
W = 4.6           # ancho de cada tabla
H = 0.42          # alto de cada renglón

# (columna x, fila y superior, campos) — PK / FK / UQ marcan llaves
TABLAS = {
    "antecedente_paciente": (0.0, 19.0, [("PK", "id_antecedente"), ("FK", "id_paciente"), ("", "tipo"), ("", "descripcion")]),
    "medico":               (5.6, 19.0, [("PK", "id_medico"), ("UQ", "cedula_profesional"), ("", "nombre, apellidos"), ("", "especialidad"), ("", "activo")]),
    "valor_referencia":     (11.2, 19.0, [("PK", "id_valor_ref"), ("FK", "id_estudio"), ("", "sexo, edad_min, edad_max"), ("", "valor_min, valor_max"), ("", "texto_referencia")]),
    "tipo_muestra":         (16.8, 19.0, [("PK", "id_tipo_muestra"), ("UQ", "nombre"), ("", "contenedor, volumen_ml")]),
    "estudio_tipo_muestra": (22.4, 19.0, [("PK FK", "id_estudio"), ("PK FK", "id_tipo_muestra"), ("", "cantidad")]),

    "paciente":             (0.0, 13.0, [("PK", "id_paciente"), ("UQ", "curp"), ("", "nombre, apellidos"), ("", "fecha_nacimiento, sexo"), ("", "telefono, email"), ("", "activo")]),
    "solicitud":            (5.6, 13.0, [("PK", "id_solicitud"), ("FK", "id_paciente"), ("FK", "id_medico"), ("FK", "id_personal_registro"), ("", "fecha_solicitud"), ("", "estado")]),
    "estudio":              (11.2, 13.0, [("PK", "id_estudio"), ("UQ", "clave"), ("", "nombre, area, unidad"), ("", "tipo_resultado"), ("", "tiempo_entrega_h, precio"), ("", "activo")]),
    "estudio_equipo":       (16.8, 13.0, [("PK FK", "id_estudio"), ("PK FK", "id_equipo")]),
    "equipo":               (22.4, 13.0, [("PK", "id_equipo"), ("UQ", "numero_serie"), ("", "nombre, marca, modelo"), ("", "area"), ("", "estado")]),

    "personal":             (0.0, 6.6, [("PK", "id_personal"), ("UQ", "numero_empleado"), ("", "nombre, apellidos"), ("", "puesto, cedula"), ("", "activo")]),
    "muestra":              (5.6, 6.6, [("PK", "id_muestra"), ("UQ", "codigo_barras"), ("FK", "id_solicitud"), ("FK", "id_tipo_muestra"), ("FK", "id_personal_toma"), ("", "fecha_toma, estado")]),
    "solicitud_estudio":    (11.2, 6.6, [("PK", "id_solicitud_estudio"), ("FK", "id_solicitud"), ("FK", "id_estudio"), ("", "estado, precio")]),
    "procesamiento":        (16.8, 6.6, [("PK", "id_procesamiento"), ("FK", "id_solicitud_estudio"), ("FK", "id_equipo"), ("FK", "id_personal"), ("", "intento, es_repeticion"), ("", "motivo_repeticion"), ("", "fecha_inicio, fecha_fin, estado")]),
    "equipo_estado_historial": (22.4, 6.6, [("PK", "id_historial"), ("FK", "id_equipo"), ("", "estado"), ("", "fecha_inicio, fecha_fin"), ("", "motivo")]),

    "solicitud_estudio_muestra": (5.6, 1.6, [("PK FK", "id_solicitud_estudio"), ("PK FK", "id_muestra")]),
    "resultado":            (16.8, 1.6, [("PK", "id_resultado"), ("FK UQ", "id_procesamiento"), ("", "valor_numerico, valor_texto"), ("", "fuera_rango, estado, version"), ("FK", "id_personal_valida")]),
    "resultado_historial":  (22.4, 1.6, [("PK", "id_historial"), ("FK", "id_resultado"), ("", "version, operacion"), ("", "valores, estado, motivo"), ("", "usuario_bd, fecha_cambio")]),
}

GRUPO = {  # color por tipo de tabla
    "catalogo": ("#E8F0FB", "#2F5D9E"),
    "puente": ("#F3ECFA", "#6B4C9A"),
    "transaccion": ("#E9F6EE", "#2E7D4F"),
    "auditoria": ("#FDF1E4", "#B4641C"),
}
TIPO = {
    "paciente": "catalogo", "antecedente_paciente": "catalogo", "medico": "catalogo", "estudio": "catalogo",
    "valor_referencia": "catalogo", "tipo_muestra": "catalogo", "personal": "catalogo", "equipo": "catalogo",
    "estudio_tipo_muestra": "puente", "estudio_equipo": "puente", "solicitud_estudio_muestra": "puente",
    "solicitud": "transaccion", "solicitud_estudio": "transaccion", "muestra": "transaccion",
    "procesamiento": "transaccion", "resultado": "transaccion",
    "resultado_historial": "auditoria", "equipo_estado_historial": "auditoria",
}

# (padre, hijo, estilo)  padre 1 --- N hijo
RELACIONES = [
    ("paciente", "antecedente_paciente", "-"),
    ("paciente", "solicitud", "-"),
    ("medico", "solicitud", "-"),
    ("solicitud", "solicitud_estudio", "-"),
    ("estudio", "solicitud_estudio", "-"),
    ("estudio", "valor_referencia", "-"),
    ("estudio", "estudio_tipo_muestra", "-"),
    ("tipo_muestra", "estudio_tipo_muestra", "-"),
    ("estudio", "estudio_equipo", "-"),
    ("equipo", "estudio_equipo", "-"),
    ("equipo", "equipo_estado_historial", "-"),
    ("equipo", "procesamiento", "-"),
    ("solicitud", "muestra", "-"),
    ("muestra", "solicitud_estudio_muestra", "-"),
    ("solicitud_estudio", "solicitud_estudio_muestra", "-"),
    ("solicitud_estudio", "procesamiento", "-"),
    ("procesamiento", "resultado", "1"),
    ("resultado", "resultado_historial", "-"),
    ("personal", "solicitud", "--"),
    ("personal", "muestra", "--"),
]
# personal -> procesamiento y personal -> resultado se trazan con una línea en escuadra
# por debajo de las tablas para no cruzarlas.


def caja(nombre):
    x, y, campos = TABLAS[nombre]
    alto = H * (len(campos) + 1)
    return x, y - alto, W, alto  # x, y inferior, ancho, alto


def ancla(nombre, hacia):
    """Punto del borde de la caja en dirección al centro de otra caja."""
    x, y, w, h = caja(nombre)
    cx, cy = x + w / 2, y + h / 2
    tx, ty = hacia
    dx, dy = tx - cx, ty - cy
    if dx == 0 and dy == 0:
        return cx, cy
    sx = (w / 2) / abs(dx) if dx else float("inf")
    sy = (h / 2) / abs(dy) if dy else float("inf")
    s = min(sx, sy)
    return cx + dx * s, cy + dy * s


def centro(nombre):
    x, y, w, h = caja(nombre)
    return x + w / 2, y + h / 2


def main():
    fig, ax = plt.subplots(figsize=(19, 13.5))
    ax.set_xlim(-0.4, 27.4)
    ax.set_ylim(-1.9, 19.6)
    ax.axis("off")

    for padre, hijo, estilo in RELACIONES:
        p1 = ancla(padre, centro(hijo))
        p2 = ancla(hijo, centro(padre))
        ls = (0, (4, 3)) if estilo == "--" else "-"
        color = "#9AA3AD" if estilo == "--" else "#46505A"
        ax.plot([p1[0], p2[0]], [p1[1], p2[1]], ls=ls, color=color, lw=1.3, zorder=1)
        ax.plot(*p1, "o", ms=4, color=color, zorder=2)
        t = 0.13
        ax.text(p1[0] + (p2[0] - p1[0]) * t, p1[1] + (p2[1] - p1[1]) * t + 0.12, "1",
                fontsize=9, color=color, ha="center", zorder=3,
                bbox=dict(boxstyle="round,pad=0.08", fc="white", ec="none"))
        ax.text(p2[0] + (p1[0] - p2[0]) * t, p2[1] + (p1[1] - p2[1]) * t + 0.12,
                "1" if estilo == "1" else "N", fontsize=9, color=color, ha="center", zorder=3,
                bbox=dict(boxstyle="round,pad=0.08", fc="white", ec="none"))

    gris = "#9AA3AD"
    px, py, pw, ph = caja("personal")
    _, prb, _, _ = caja("procesamiento")
    xr = 17.6
    ytr = 3.0
    puntos = [(px + pw / 2, py), (px + pw / 2, ytr), (xr, ytr)]
    ax.plot(*zip(*puntos), ls=(0, (4, 3)), color=gris, lw=1.3, zorder=1)
    ax.plot([xr, xr], [ytr, prb], ls=(0, (4, 3)), color=gris, lw=1.3, zorder=1)
    ax.plot([xr, xr], [ytr, 1.6], ls=(0, (4, 3)), color=gris, lw=1.3, zorder=1)
    for (tx, ty, t) in [(px + pw / 2 + 0.2, py - 0.3, "1"), (xr + 0.2, prb - 0.25, "N"), (xr + 0.2, 1.85, "N")]:
        ax.text(tx, ty, t, fontsize=9, color=gris, ha="center",
                bbox=dict(boxstyle="round,pad=0.08", fc="white", ec="none"))

    # tipo_muestra -> muestra, en escuadra para no pasar por detrás de estudio
    oscuro = "#46505A"
    ruta = [(7.0, 6.6), (7.0, 8.3), (16.2, 8.3), (16.2, 18.0), (16.8, 18.0)]
    ax.plot(*zip(*ruta), color=oscuro, lw=1.3, zorder=1)
    for (tx, ty, t) in [(16.55, 18.15, "1"), (7.25, 6.95, "N")]:
        ax.text(tx, ty, t, fontsize=9, color=oscuro, ha="center",
                bbox=dict(boxstyle="round,pad=0.08", fc="white", ec="none"))

    for nombre, (x0, ytop, campos) in TABLAS.items():
        x, y, w, h = caja(nombre)
        fondo, borde = GRUPO[TIPO[nombre]]
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0,rounding_size=0.08",
                                    fc="white", ec=borde, lw=1.4, zorder=4))
        ax.add_patch(FancyBboxPatch((x, ytop - H), w, H, boxstyle="round,pad=0,rounding_size=0.08",
                                    fc=borde, ec=borde, lw=1.4, zorder=5))
        ax.text(x + w / 2, ytop - H / 2, nombre, ha="center", va="center", color="white",
                fontsize=10, fontweight="bold", zorder=6)
        for i, (llave, campo) in enumerate(campos):
            yy = ytop - H * (i + 1.5)
            if i % 2 == 0:
                ax.add_patch(plt.Rectangle((x + 0.02, yy - H / 2), w - 0.04, H, fc=fondo, ec="none", zorder=4.5))
            ax.text(x + 0.12, yy, llave, ha="left", va="center", fontsize=7.5, color=borde,
                    fontweight="bold", zorder=6)
            ax.text(x + 1.0, yy, campo, ha="left", va="center", fontsize=8.5, color="#1F2328",
                    fontweight="bold" if "PK" in llave else "normal", zorder=6)

    leyenda = [("Catálogo", "catalogo"), ("Tabla puente N:M", "puente"),
               ("Transaccional", "transaccion"), ("Auditoría / historial", "auditoria")]
    for i, (texto, g) in enumerate(leyenda):
        ax.add_patch(plt.Rectangle((0.0 + i * 4.2, -1.75), 0.35, 0.35, fc=GRUPO[g][1], ec="none"))
        ax.text(0.5 + i * 4.2, -1.58, texto, va="center", fontsize=9.5)
    ax.plot([17.0, 18.0], [-1.58, -1.58], ls=(0, (4, 3)), color="#9AA3AD", lw=1.3)
    ax.text(18.15, -1.58, "Relación con personal", va="center", fontsize=9.5)

    fig.tight_layout()
    fig.savefig(SALIDA / "er.pdf")
    fig.savefig(SALIDA / "er.png", dpi=170)
    print("Generado:", SALIDA / "er.pdf")


if __name__ == "__main__":
    main()
