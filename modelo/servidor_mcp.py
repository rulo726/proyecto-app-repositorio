"""Servidor MCP de DentalRoute VRP (sesión 4), montado en /mcp dentro de modelo/main.py."""

import os
import secrets
from typing import Annotated, Literal

import httpx
from mcp.server.mcpserver import MCPServer
from mcp.server.mcpserver.exceptions import ToolError
from mcp.server.transport_security import TransportSecuritySettings
from pydantic import Field
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.responses import JSONResponse

SUPABASE_URL = "https://acnmhdslkbobhzjsbisz.supabase.co"
SUPABASE_KEY = "sb_publishable_4TOUTkIsjJr8ICW04gGkKA_oacJleok"

TABLA = "visitas_tecnicas"
COLUMNAS = (
    "id,fecha,clinica,direccion,latitud,longitud,tecnico,"
    "tipo_reparacion,duracion_min,prioridad,tiempo_traslado_estimado_min,tiempo_traslado_real_min"
)
COLUMNA_TEXTO = "tecnico"
COLUMNA_NUMERO = "tiempo_traslado_real_min"

URL_MODELO = os.environ.get("URL_MODELO") or f"http://127.0.0.1:{os.environ.get('PORT', '8000')}"

mcp = MCPServer(
    name="dental-route-vrp",
    instructions=(
        "Datos simulados de 152 visitas técnicas a clínicas dentales en Madrid "
        "(del 02/11/2026 al 20/11/2026). "
        "Usa buscar_visitas para consultar visitas reales por técnico o tiempo de traslado en minutos, "
        "y predecir_traslado para estimar el tiempo real de traslado en coche con el modelo. "
        "No inventes cifras: sácalas de las herramientas."
    ),
)


# ---------- Ayudantes (no son herramientas: la IA no los ve) ----------

def _comprobar_configuracion() -> None:
    """Para con un mensaje claro si la plantilla sigue sin rellenar."""
    if "TU-PROYECTO" in SUPABASE_URL or "TU_CLAVE" in SUPABASE_KEY or TABLA == "tu_tabla":
        raise ToolError(
            "La plantilla está sin configurar: cambia SUPABASE_URL, SUPABASE_KEY y TABLA "
            "en servidor_mcp.py."
        )


def _clave_secreta(clave: str) -> bool:
    """True si la clave de Supabase es secreta (sb_secret_ o una service_role antigua)."""
    if clave.startswith("sb_secret_"):
        return True
    if clave.startswith("eyJ"):
        import base64
        import json

        try:
            cuerpo = clave.split(".")[1]
            datos = json.loads(base64.urlsafe_b64decode(cuerpo + "=" * (-len(cuerpo) % 4)))
            return datos.get("role") == "service_role"
        except Exception:
            return False
    return False


if _clave_secreta(SUPABASE_KEY):
    raise RuntimeError(
        "SUPABASE_KEY es una clave SECRETA. El MCP solo puede usar la publicable "
        "(sb_publishable_... o anon). Cámbiala, y si ya la subiste a GitHub, "
        "genera otra en Supabase (Project Settings, API Keys)."
    )


def _numero(valor: float) -> str:
    """400000.0 se escribe 400000: una columna de enteros de Supabase no acepta el '.0'."""
    return str(int(valor)) if float(valor).is_integer() else str(valor)


def _leer_supabase(filtros: list[tuple[str, str]]) -> httpx.Response:
    """Lee TABLA por la API REST de Supabase y pide el total de filas que cumplen."""
    cabeceras = {"apikey": SUPABASE_KEY, "Prefer": "count=exact"}
    try:
        respuesta = httpx.get(f"{SUPABASE_URL}/rest/v1/{TABLA}", params=filtros, headers=cabeceras, timeout=20)
    except httpx.HTTPError as error:
        raise ToolError(f"No he podido conectar con Supabase ({error}). Prueba otra vez en un momento.")
    if respuesta.status_code not in (200, 206):
        raise ToolError(f"Supabase ha dado un error {respuesta.status_code}: {respuesta.text[:300]}")
    return respuesta


# ---------- Las dos herramientas ----------

@mcp.tool()
def buscar_visitas(
    texto: Annotated[
        str | None,
        Field(description="Nombre o parte del nombre del técnico, por ejemplo 'Carlos Ruiz', 'Ana Fernández' o 'Marta López'"),
    ] = None,
    minimo: Annotated[
        float | None,
        Field(description="Tiempo real de traslado mínimo en minutos, por ejemplo 10"),
    ] = None,
    maximo: Annotated[
        float | None,
        Field(description="Tiempo real de traslado máximo en minutos, por ejemplo 25"),
    ] = None,
    orden: Annotated[
        Literal["de_menor_a_mayor", "de_mayor_a_menor"],
        Field(description="Orden por tiempo_traslado_real_min en minutos"),
    ] = "de_menor_a_mayor",
    limite: Annotated[int, Field(description="Cuántas filas devolver como mucho", ge=1, le=20)] = 10,
) -> dict:
    """Busca visitas técnicas en la tabla visitas_tecnicas de Supabase (152 visitas simuladas en Madrid).

    Devuelve el total de visitas que cumplen el filtro y las primeras filas con clínica, dirección,
    coordenadas, técnico, tipo de reparación, duración, prioridad y tiempos de traslado.
    Con esas columnas se puede llamar después a predecir_traslado.
    """
    _comprobar_configuracion()
    filtros = [
        ("select", COLUMNAS),
        ("order", f"{COLUMNA_NUMERO}.{'asc' if orden == 'de_menor_a_mayor' else 'desc'}"),
        ("limit", str(limite)),
    ]
    if texto:
        filtros.append((COLUMNA_TEXTO, f"ilike.*{texto}*"))
    if minimo is not None:
        filtros.append((COLUMNA_NUMERO, f"gte.{_numero(minimo)}"))
    if maximo is not None:
        filtros.append((COLUMNA_NUMERO, f"lte.{_numero(maximo)}"))

    respuesta = _leer_supabase(filtros)
    filas = respuesta.json()
    total = int(respuesta.headers.get("content-range", "*/0").split("/")[-1])
    resultado = {"encontradas": total, "mostradas": len(filas), "filas": filas}
    if total == 0:
        resultado["aviso"] = (
            "Ninguna fila cumple. Prueba sin algún filtro. Si la tabla tiene datos y aun así sale 0, "
            "la RLS no deja leerla sin login."
        )
    return resultado


@mcp.tool()
def predecir_traslado(
    fecha: Annotated[str, Field(description="Fecha de la visita en formato AAAA-MM-DD, por ejemplo '2026-11-02'")],
    latitud: Annotated[float, Field(description="Latitud de la clínica en Madrid, por ejemplo 40.435362", ge=-90, le=90)],
    longitud: Annotated[float, Field(description="Longitud de la clínica en Madrid, por ejemplo -3.703873", ge=-180, le=180)],
    tecnico: Annotated[str, Field(description="Técnico asignado: 'Carlos Ruiz', 'Ana Fernández', 'Javier García' o 'Marta López'")],
    tipo_reparacion: Annotated[
        str,
        Field(description="Tipo de intervención: 'Mantenimiento sillón', 'Cambio turbina', 'Calibración rayos X', 'Revisión autoclave' o 'Reparación compresor'"),
    ],
    duracion_min: Annotated[float, Field(description="Duración prevista del trabajo en la clínica en minutos, por ejemplo 42", ge=0)],
    prioridad: Annotated[str, Field(description="Prioridad de la visita: 'Normal' o 'Urgente'")],
    tiempo_traslado_estimado_min: Annotated[
        float,
        Field(description="Estimación inicial del traslado en coche en minutos, por ejemplo 16", ge=0),
    ],
) -> dict:
    """Predice el tiempo real de traslado en coche en minutos (tiempo_traslado_real_min) llamando a /predict.

    El modelo RandomForestRegressor tiene un error medio absoluto (MAE) de 4,02 minutos sobre datos
    simulados de Madrid (frente a 9,06 minutos de la media). No usar fuera de Madrid sin reentrenar.
    """
    entrada = {
        "fecha": fecha,
        "latitud": latitud,
        "longitud": longitud,
        "tecnico": tecnico,
        "tipo_reparacion": tipo_reparacion,
        "duracion_min": duracion_min,
        "prioridad": prioridad,
        "tiempo_traslado_estimado_min": tiempo_traslado_estimado_min,
    }
    try:
        respuesta = httpx.post(f"{URL_MODELO}/predict", json=entrada, timeout=90)
    except httpx.HTTPError:
        raise ToolError("La API del modelo no responde. Si está en Render gratis, puede estar despertando: prueba otra vez en un minuto.")
    if respuesta.status_code == 422:
        raise ToolError(f"El modelo no acepta estos datos: {respuesta.json().get('detail')}")
    if respuesta.status_code != 200:
        raise ToolError(f"La API del modelo ha dado un error {respuesta.status_code}. Prueba otra vez en un momento.")
    return {
        "entrada": entrada,
        "prediccion": respuesta.json(),
        "aviso": "Estimación en minutos (MAE ±4,02 min) basada en datos simulados de movilidad en Madrid.",
    }


# ---------- El token y la aplicación web del MCP (no hace falta tocar nada) ----------

def error_de_token(cabecera: str | None) -> str | None:
    """Devuelve un mensaje si falta el token o no es el bueno; None si todo está bien."""
    token = os.environ.get("MCP_TOKEN", "")
    if not token:
        return "El servidor no tiene token: falta la variable de entorno MCP_TOKEN."
    if not cabecera:
        return "Falta el token. Manda la cabecera  Authorization: Bearer <tu token>."
    if not secrets.compare_digest(cabecera.encode(), f"Bearer {token}".encode()):
        return "El token no es correcto. Revisa la cabecera Authorization en la configuración de tu asistente."
    return None


class PideToken(BaseHTTPMiddleware):
    """Solo /mcp pide token: /health, /info y /predict siguen abiertos para tu web."""

    async def dispatch(self, request, call_next):
        if request.url.path.startswith("/mcp"):
            error = error_de_token(request.headers.get("authorization"))
            if error:
                return JSONResponse(status_code=401, content={"error": error})
        return await call_next(request)


app_mcp = mcp.streamable_http_app(
    stateless_http=True,
    json_response=True,
    transport_security=TransportSecuritySettings(
        allowed_hosts=["localhost:*", "127.0.0.1:*", os.environ.get("RENDER_EXTERNAL_HOSTNAME", "localhost")],
    ),
)
app_mcp.add_middleware(PideToken)
