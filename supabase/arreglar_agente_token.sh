#!/bin/bash
# Crea un AGENTE_TOKEN nuevo y lo pone IGUAL en los tres sitios que lo usan:
#   secretos de las Edge Functions (aviso-diario y agente-mcp), Vault (agente_token, para el reloj)
#   y el Llavero de macOS (servicio dentalroute-agente-token, para tus pruebas).
# Luego prueba las dos funciones y el reloj. El token no se escribe en ningún archivo del repo.
# Para verlo cuando lo necesites:  security find-generic-password -a "$USER" -s dentalroute-agente-token -w
# Uso, desde la carpeta del repo:  bash supabase/arreglar_agente_token.sh

cd "$(dirname "$0")/.." || exit 1
SB="$HOME/.local/bin/supabase"
S="https://acnmhdslkbobhzjsbisz.supabase.co"
LOG="supabase/.temp/resultado_token.txt"
mkdir -p supabase/.temp
: > "$LOG"
di() { echo "$@" | tee -a "$LOG"; }
corre() { "$@" 2>&1 | grep -v -E 'new version|recommend|deprecated|^Target|Confirmed by' | tee -a "$LOG"; }
sqlq() { F=$(mktemp); echo "$1" > "$F"; corre "$SB" db query --remote --yes -f "$F"; rm -f "$F"; }

di "== Fecha: $(date '+%d/%m/%Y %H:%M')"
T=$(openssl rand -base64 32 | tr '+/' '-_' | tr -d '=\n')
di "Token nuevo: ${#T} caracteres."

di; di "== 1. Llavero"
security add-generic-password -U -a "$USER" -s dentalroute-agente-token -w "$T" && di "Guardado."

di; di "== 2. Secreto AGENTE_TOKEN de las funciones"
ENVF=$(mktemp); chmod 600 "$ENVF"; printf 'AGENTE_TOKEN=%s\n' "$T" > "$ENVF"
corre "$SB" secrets set --env-file "$ENVF" --yes
rm -f "$ENVF"
printf "Huella SHA256 (debe coincidir con el Digest de AGENTE_TOKEN en Supabase): " | tee -a "$LOG"
printf %s "$T" | shasum -a 256 | cut -d" " -f1 | tee -a "$LOG"

di; di "== 3. Vault (agente_token)"
F=$(mktemp); chmod 600 "$F"
cat > "$F" <<EOF
do \$\$
begin
  if exists (select 1 from vault.secrets where name = 'agente_token') then
    perform vault.update_secret((select id from vault.secrets where name = 'agente_token'), '$T');
  else
    perform vault.create_secret('$T', 'agente_token');
  end if;
end \$\$;
EOF
corre "$SB" db query --remote --yes -f "$F"; rm -f "$F"
sqlq "select length(decrypted_secret) as largo from vault.decrypted_secrets where name = 'agente_token';"

di; di "Espero 20 s a que las funciones cojan el secreto nuevo..."
sleep 20

llama() {  # llama <funcion> <cuerpo>
  di; di "== $1 con token, cuerpo $2:"
  curl -s -m 170 -X POST "$S/functions/v1/$1" -H "Authorization: Bearer $T" \
    -H "Content-Type: application/json" -d "$2" -w "\nHTTP %{http_code}\n" 2>&1 | tee -a "$LOG"
}
llama aviso-diario '{"sin_enviar": true}'
llama agente-mcp '{"modo": "fijo", "sin_enviar": true}'
llama agente-mcp '{"modo": "agente", "sin_enviar": true}'

echo; printf "¿Mando el aviso de aviso-diario de verdad a tu Telegram? (s/n): "; read R
if [ "$R" = "s" ]; then llama aviso-diario '{}'; fi

di; di "== 4. Reloj: prueba dentro de 2 minutos"
CRON=$(python3 -c 'import datetime as d; t=d.datetime.now(d.timezone.utc)+d.timedelta(minutes=2); print(f"{t.minute} {t.hour} * * *")')
di "cron de prueba (UTC): $CRON"
sqlq "select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'aviso-diario'), schedule := '$CRON');"
di "Espero 3 minutos (te llegará otro aviso a Telegram)..."
sleep 180
sqlq "select status_code, left(content, 200) as respuesta, error_msg, (created at time zone 'Europe/Madrid')::text as hora_madrid from net._http_response order by created desc limit 2;"

di; di "== 5. Reloj definitivo: 8:00 de Madrid"
sqlq "select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'aviso-diario'), schedule := '0 7 * * *');"
sqlq "select jobname, schedule, active from cron.job;"
unset T

di; di "Listo. Dile a tu agente: \"ya está, lee el resultado del token\"."
