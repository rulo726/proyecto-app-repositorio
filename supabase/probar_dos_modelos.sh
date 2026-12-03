#!/bin/bash
# Sesión 6, parte 5: la misma llamada a agente-mcp con dos modelos, cambiando solo el secreto GEMINI_MODEL.
# El AGENTE_TOKEN se lee del Llavero de macOS (dentalroute-agente-token); no se escribe en ningún archivo.
# El resultado (sin tokens) queda en supabase/.temp/dos_modelos.txt, que Git ignora.
# Uso, desde la carpeta del repo:  bash supabase/probar_dos_modelos.sh   (o con "2" para probar solo el Modelo 2)

cd "$(dirname "$0")/.." || exit 1
SB="$HOME/.local/bin/supabase"
F="https://acnmhdslkbobhzjsbisz.supabase.co/functions/v1/agente-mcp"
RENDER="https://proyecto-app-repositorio.onrender.com"
MODELO_1="gemini-3.5-flash-lite"
MODELO_2="gemini-2.5-flash"
LOG="supabase/.temp/dos_modelos.txt"
mkdir -p supabase/.temp
: > "$LOG"
di() { echo "$@" | tee -a "$LOG"; }

T=$(security find-generic-password -a "$USER" -s dentalroute-agente-token -w 2>/dev/null)
if [ -z "$T" ]; then echo "No encuentro el AGENTE_TOKEN en el Llavero."; exit 1; fi

pon_modelo() {  # reintenta hasta 3 veces; si no puede, para el script
  di; di "== Pongo GEMINI_MODEL=$1"
  for i in 1 2 3; do
    if "$SB" secrets set "GEMINI_MODEL=$1" --yes > supabase/.temp/salida_set.txt 2>&1; then
      di "Guardado (intento $i)."
      di "Espero 30 s a que la función coja el secreto nuevo..."
      sleep 30
      return 0
    fi
    di "Intento $i falló: $(grep -i -m1 'failed' supabase/.temp/salida_set.txt)"
    sleep 10
  done
  di "No he podido cambiar GEMINI_MODEL. Paro aquí: revisa la conexión o cámbialo a mano en Edge Functions > Secrets."
  exit 1
}

llama() {  # llama <etiqueta>
  di; di "== Despierto Render (hasta 1 min si dormía)..."
  curl -s -m 120 "$RENDER/health" >/dev/null
  di "== $1: agente-mcp, modo fijo, sin enviar"
  R=$(curl -s -m 170 -X POST "$F" -H "Authorization: Bearer $T" -H "Content-Type: application/json" \
    -d '{"modo": "fijo", "sin_enviar": true}' -w "\n%{http_code}")
  CODIGO=$(printf %s "$R" | tail -n1); CUERPO=$(printf %s "$R" | sed '$d')
  if [ -z "$CUERPO" ]; then di "Respuesta vacía (HTTP $CODIGO). Vuelve a ejecutar el script."; return 1; fi
  di "HTTP $CODIGO"
  printf %s "$CUERPO" | python3 -c '
import json, sys
r = json.load(sys.stdin)
for k in ("ok", "modo", "modelo_pedido", "modelo", "herramientas", "llamadas_mcp", "avisos", "filas", "despertar_mcp_s", "segundos", "paso", "error"):
    if k in r: print(f"{k}: {r[k]}")
t = (r.get("texto") or "").strip()
print("primera frase:", t.split("\n")[0][:300])
print("--- texto completo ---"); print(t)
' 2>&1 | tee -a "$LOG"
}

# Sin argumentos prueba los dos; con "2" solo el Modelo 2:  bash supabase/probar_dos_modelos.sh 2
di "== Fecha: $(date '+%d/%m/%Y %H:%M')"
if [ "$1" != "2" ]; then
  pon_modelo "$MODELO_1"
  llama "Modelo 1 ($MODELO_1)"
fi
pon_modelo "$MODELO_2"
llama "Modelo 2 ($MODELO_2)"

echo
printf "¿Con cuál dejo GEMINI_MODEL? Lo usa también aviso-diario mañana a las 8:00. (1 = $MODELO_1, 2 = $MODELO_2): "
read R
if [ "$R" = "2" ]; then FINAL="$MODELO_2"; else FINAL="$MODELO_1"; fi
pon_modelo "$FINAL"
di "== GEMINI_MODEL queda en $FINAL"

unset T
echo
echo "Listo. Copia todo lo de arriba (no lleva ningún token) y pégaselo a tu agente."
