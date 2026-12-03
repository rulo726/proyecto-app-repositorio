# DentalRoute VRP — Optimización de Rutas para Servicio Técnico Dental

Aplicación web para planificar y optimizar las rutas diarias de técnicos de campo que atienden reportes de mantenimiento y reparación en clínicas dentales (Vehicle Routing Problem - VRP).

## Características principales

- **Punto de partida y política de cierre:** Define oficina/almacén central (autocompletado, coordenadas o clic en mapa) y si los técnicos regresan al origen o finalizan en la última clínica.
- **Gestión de técnicos:** Configura el número de técnicos disponibles (1–10), sus nombres y la hora de inicio de jornada.
- **Entrada de clínicas dentales:** Alta individual con autocompletado de direcciones o coordenadas, tiempo estimado de reparación, prioridad (`Normal` / `Urgente`) y carga masiva pegando texto o subiendo un archivo `.csv`.
- **Motor VRP + OSRM:** Calcula la matriz de tiempos/distancias reales por carretera usando **OSRM** (con fallback automático a estimación urbana Haversine si no hay conexión) y optimiza el reparto equilibrado entre técnicos con prioridad para urgencias y búsqueda local 2-Opt / Relocate / Swap.
- **Mapa interactivo y exportación:** Visualiza rutas diferenciadas por color en **Leaflet**, muestra el itinerario paso a paso con hora estimada de llegada (ETA) y permite copiar el parte listo para **WhatsApp** o abrir la ruta en **Google Maps** / **Waze**.

## Arrancar en local

Las variables están en `.env.example`, solo con sus nombres. Cópialo a `.env` y pon tus valores; `.env` está en `.gitignore`.

```bash
cp .env.example .env
```

### 1. La web

No necesita claves en `.env`: la URL de Supabase y la llave publicable (públicas) están en `web/js/services/supabaseClient.js`, y la URL de la API en `web/js/components/PredictionPanel.js`.

```bash
cd web
python3 -m http.server 8080
```

Abre `http://localhost:8080` (planificador de rutas) y `http://localhost:8080/app.html` (login, visitas, favoritos y predicción).

### 2. El modelo como API y el servidor MCP

Los dos viven en el mismo servicio FastAPI (`modelo/main.py`); el MCP se monta en `/mcp` y necesita `MCP_TOKEN`.

```bash
cd modelo
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
set -a; source ../.env; set +a
uvicorn main:app --port 8000
```

Prueba:

- `http://localhost:8000/health` → `{"ok":true}`
- `http://localhost:8000/docs` → `POST /predict`, "Try it out"
- `http://localhost:8000/mcp` sin token → 401
- `python3 probar_mcp.py` (lee `MCP_URL` y `MCP_TOKEN` del entorno) lista y prueba `buscar_visitas` y `predecir_traslado`

Para volver a entrenar el modelo: `python3 entrenar.py` (genera `modelo.joblib` y `metricas.json`).

### 3. Las funciones del agente (Supabase)

`aviso-diario` y `agente-mcp` están en `supabase/functions/`. Con la CLI de Supabase y Docker, con las variables de la parte "Funciones" de `.env.example` en `supabase/.env`:

```bash
supabase functions serve --env-file supabase/.env --no-verify-jwt
curl -X POST http://localhost:54321/functions/v1/aviso-diario \
  -H "Authorization: Bearer $AGENTE_TOKEN" -d '{"sin_enviar": true}'
```

Sin la cabecera `Authorization` responden 401. El SQL de la base de datos (RLS, cola del aviso y reloj) está en `sql/`, en orden.

## Despliegue en Vercel

El archivo `vercel.json` configura `web/` como directorio de salida estático, listo para desplegar directamente desde GitHub.
