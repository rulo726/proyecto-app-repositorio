"""Variables y preparación compartidas por el entrenamiento y la API."""

TARGET = "tiempo_traslado_real_min"
FEATURES = [
    "fecha",
    "latitud",
    "longitud",
    "tecnico",
    "tipo_reparacion",
    "duracion_min",
    "prioridad",
    "tiempo_traslado_estimado_min",
]


def preparar(data):
    """Devuelve las variables del modelo con la fecha en formato de texto."""
    result = data[FEATURES].copy()
    if hasattr(result["fecha"].dtype, "name") and result["fecha"].dtype.name.startswith("datetime"):
        result["fecha"] = result["fecha"].dt.strftime("%Y-%m-%d")
    return result
