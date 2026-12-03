#!/bin/bash
# Termina las sesiones 4, 5 y 6 de una vez:
#   S4: prueba el MCP de Render con token y lo guarda en el Llavero de macOS para Claude Code.
#   S6: publica agente-mcp (sin verificación de JWT) y le pone MCP_URL y MCP_TOKEN.
#   S5: guarda agente_token en Vault y programa el reloj (prueba en 3 min y luego a las 8:00).
#   Prueba las dos funciones: sin token (401), sin enviar, y opcionalmente de verdad.
# Los tokens se piden sin que se vean y NO se escriben en ningún archivo del repo.
# El resultado (sin tokens) se guarda en supabase/.temp/resultado_completar.txt para tu agente.
# Uso, desde la carpeta del repo:  bash supabase/completar_s4_s5_s6.sh

cd "$(dirname "$0")/.." || exit 1
SB="$HOME/.local/bin/supabase"
S="https://acnmhdslkbobhzjsbisz.supabase.co"
RENDER="https://proyecto-app-repositorio.onrender.com"
LOG="supabase/.temp/resultado_completar.txt"
mkdir -p supabase/.temp
: > "$LOG"
di() { echo "$@" | tee -a "$LOG"; }
corre() { "$@" 2>&1 | grep -v -E 'new version|recommend|deprecated' | tee -a "$LOG"; }
sql() {  # ejecuta un archivo SQL en el proyecto enlazado
  corre "$SB" db query --remote --yes -f "$1"
}

di "== Fecha: $(date '+%d/%m/%Y %H:%M')"

printf "MCP_TOKEN de Render (no se verá): "; read -s MCP_TOKEN; echo
printf "AGENTE_TOKEN (no se verá): "; read -s AGENTE_TOKEN; echo
di "MCP_TOKEN: ${#MCP_TOKEN} caracteres. AGENTE_TOKEN: ${#AGENTE_TOKEN} caracteres (deberían ser 43)."
if [ -z "$MCP_TOKEN" ] || [ -z "$AGENTE_TOKEN" ]; then di "Falta algún token. Paro."; exit 1; fi

di; di "== S4. Despertando Render..."
corre curl -s -m 120 "$RENDER/health"; di
di "== S4. MCP de Render con token (probar_mcp.py):"
MCP_URL="$RENDER/mcp" MCP_TOKEN="$MCP_TOKEN" .venv/bin/python modelo/probar_mcp.py 2>&1 | tee -a "$LOG"

di; di "== S4. Guardo el MCP_TOKEN en el Llavero de macOS (servicio dentalroute-mcp) para Claude Code"
security add-generic-password -U -a "$USER" -s dentalroute-mcp -w "$MCP_TOKEN" && di "Guardado en el Llavero."

di; di "== S6. Publico agente-mcp sin verificación de JWT"
corre "$SB" functions deploy agente-mcp --no-verify-jwt --use-api --yes

di; di "== S6. Secretos MCP_URL y MCP_TOKEN"
ENVF=$(mktemp); chmod 600 "$ENVF"
printf 'MCP_URL=%s\nMCP_TOKEN=%s\n' "$RENDER/mcp" "$MCP_TOKEN" > "$ENVF"
corre "$SB" secrets set --env-file "$ENVF" --yes
rm -f "$ENVF"

di; di "== S5. agente_token en Vault"
SQLF=$(mktemp); chmod 600 "$SQLF"
cat > "$SQLF" <<EOF
do \$\$
begin
  if exists (select 1 from vault.secrets where name = 'agente_token') then
    perform vault.update_secret((select id from vault.secrets where name = 'agente_token'), '$AGENTE_TOKEN');
  else
    perform vault.create_secret('$AGENTE_TOKEN', 'agente_token');
  end if;
end \$\$;
EOF
sql "$SQLF"
rm -f "$SQLF"
SQLF=$(mktemp)
echo "select length(decrypted_secret) as largo from vault.decrypted_secrets where name = 'agente_token';" > "$SQLF"
sql "$SQLF"; rm -f "$SQLF"

probar() {  # probar <funcion> <cuerpo>
  di; di "== $1 sin token (tiene que dar 401):"
  corre curl -s -m 30 -X POST "$S/functions/v1/$1" -w "\nHTTP %{http_code}\n"
  di "== $1 con token, cuerpo $2:"
  curl -s -m 170 -X POST "$S/functions/v1/$1" -H "Authorization: Bearer $AGENTE_TOKEN" \
    -H "Content-Type: application/json" -d "$2" -w "\nHTTP %{http_code}\n" 2>&1 | tee -a "$LOG"
}
probar aviso-diario '{"sin_enviar": true}'
probar agente-mcp '{"modo": "fijo", "sin_enviar": true}'
di "== agente-mcp con token, modo agente sin enviar:"
curl -s -m 170 -X POST "$S/functions/v1/agente-mcp" -H "Authorization: Bearer $AGENTE_TOKEN" \
  -H "Content-Type: application/json" -d '{"modo": "agente", "sin_enviar": true}' -w "\nHTTP %{http_code}\n" 2>&1 | tee -a "$LOG"

echo; printf "¿Mando el aviso de aviso-diario de verdad a tu Telegram? (s/n): "; read R
if [ "$R" = "s" ]; then
  di "== aviso-diario de verdad:"
  curl -s -m 170 -X POST "$S/functions/v1/aviso-diario" -H "Authorization: Bearer $AGENTE_TOKEN" \
    -w "\nHTTP %{http_code}\n" 2>&1 | tee -a "$LOG"
fi
unset AGENTE_TOKEN MCP_TOKEN

di; di "== S5. Reloj: prueba dentro de 3 minutos"
CRON=$(python3 -c 'import datetime as d; t=d.datetime.now(d.timezone.utc)+d.timedelta(minutes=3); print(f"{t.minute} {t.hour} * * *")')
di "cron de prueba (UTC): $CRON"
SQLF=$(mktemp)
cat > "$SQLF" <<EOF
select cron.unschedule('aviso-diario') where exists (select 1 from cron.job where jobname = 'aviso-diario');
select cron.schedule(
  'aviso-diario',
  '$CRON',
  \$job\$
  select net.http_post(
    url := 'https://acnmhdslkbobhzjsbisz.supabase.co/functions/v1/aviso-diario',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'agente_token')
    ),
    body := '{"segundo_plano": true}'::jsonb,
    timeout_milliseconds := 10000
  );
  \$job\$
);
EOF
sql "$SQLF"; rm -f "$SQLF"
di "Espero 4 minutos a que salte el reloj (te llegará un aviso a Telegram)..."
sleep 240
SQLF=$(mktemp)
echo "select status_code, left(content, 200) as respuesta, error_msg, (created at time zone 'Europe/Madrid')::text as hora_madrid from net._http_response order by created desc limit 3;" > "$SQLF"
sql "$SQLF"; rm -f "$SQLF"

di; di "== S5. Reloj definitivo: todos los días a las 8:00 de Madrid (0 7 * * * en UTC)"
SQLF=$(mktemp)
cat > "$SQLF" <<'EOF'
select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'aviso-diario'), schedule := '0 7 * * *');
EOF
sql "$SQLF"
echo "select jobname, schedule, active from cron.job;" > "$SQLF"
sql "$SQLF"; rm -f "$SQLF"

di; di "Listo. Dile a tu agente: \"ya está, lee supabase/.temp/resultado_completar.txt\"."
