#!/bin/bash
# Arregla el envío a Telegram: comprueba el token del bot con Telegram (getMe), saca tu chat_id
# (getUpdates), pone TELEGRAM_BOT_TOKEN y TELEGRAM_CHAT_ID en los secretos de Supabase y manda
# un aviso de verdad. El token se pide sin que se vea y no se escribe en ningún archivo del repo.
# ANTES: abre tu bot en Telegram y mándale cualquier mensaje (por ejemplo /start).
# Uso, desde la carpeta del repo:  bash supabase/arreglar_telegram.sh

cd "$(dirname "$0")/.." || exit 1
SB="$HOME/.local/bin/supabase"
S="https://acnmhdslkbobhzjsbisz.supabase.co"
LOG="supabase/.temp/resultado_telegram.txt"
mkdir -p supabase/.temp
: > "$LOG"
di() { echo "$@" | tee -a "$LOG"; }
tapa() { sed -E 's/[0-9]{8,10}:[A-Za-z0-9_-]{35}/<token>/g'; }

di "== Fecha: $(date '+%d/%m/%Y %H:%M')"
printf "Token del bot de BotFather (no se verá): "; read -s B; echo
di "Caracteres pegados: ${#B}"
# Saca el token aunque se haya pegado con texto alrededor (frase de BotFather, URL, "bot" delante...)
N=$(printf %s "$B" | grep -oE '[0-9]{8,10}:[A-Za-z0-9_-]{35}' | sort -u | wc -l | tr -d ' ')
B=$(printf %s "$B" | grep -oE '[0-9]{8,10}:[A-Za-z0-9_-]{35}' | head -1)
di "Tokens distintos encontrados en lo pegado: $N (uso el primero). Caracteres del token: ${#B}"
if ! printf %s "$B" | grep -Eq '^[0-9]{8,10}:[A-Za-z0-9_-]{35}$'; then
  di "Formato MAL: tiene que ser números:35 caracteres (lo que da BotFather en 'Use this token'). Paro."
  exit 1
fi

di; di "== 1. ¿Telegram reconoce el token? (getMe)"
ME=$(curl -s -m 20 "https://api.telegram.org/bot$B/getMe")
echo "$ME" | tapa | tee -a "$LOG"; echo
if ! echo "$ME" | grep -q '"ok":true'; then
  di "Telegram no reconoce este token. En BotFather: /mybots > tu bot > API Token. Paro."
  exit 1
fi

di; di "== 2. Tu chat_id (getUpdates: hace falta que le hayas escrito al bot)"
CHAT=$(curl -s -m 20 "https://api.telegram.org/bot$B/getUpdates" | python3 -c '
import sys, json
d = json.load(sys.stdin)
ids = [u.get("message", u.get("my_chat_member", {})).get("chat", {}).get("id") for u in d.get("result", [])]
ids = [i for i in ids if i]
print(ids[-1] if ids else "")')
if [ -z "$CHAT" ]; then
  di "No hay mensajes. Abre tu bot en Telegram, pulsa Iniciar o escribe /start, y vuelve a ejecutar esto."
  exit 1
fi
di "chat_id encontrado: $CHAT"

di; di "== 3. Mensaje de prueba directo de Telegram"
curl -s -m 20 "https://api.telegram.org/bot$B/sendMessage" --data-urlencode "chat_id=$CHAT" \
  --data-urlencode "text=Prueba de DentalRoute VRP: el bot funciona." | tapa | head -c 200 | tee -a "$LOG"; echo

di; di "== 4. Secretos TELEGRAM_BOT_TOKEN y TELEGRAM_CHAT_ID en Supabase"
ENVF=$(mktemp); chmod 600 "$ENVF"
printf 'TELEGRAM_BOT_TOKEN=%s\nTELEGRAM_CHAT_ID=%s\n' "$B" "$CHAT" > "$ENVF"
"$SB" secrets set --env-file "$ENVF" --yes 2>&1 | grep -E 'Finished|rror' | tee -a "$LOG"
rm -f "$ENVF"
printf "Huella SHA256 del token del bot: " | tee -a "$LOG"
printf %s "$B" | shasum -a 256 | cut -d" " -f1 | tee -a "$LOG"
unset B

di; di "Espero 20 s a que las funciones cojan los secretos nuevos..."
sleep 20

di; di "== 5. aviso-diario de verdad (te tiene que llegar a Telegram)"
T=$(security find-generic-password -a "$USER" -s dentalroute-agente-token -w)
curl -s -m 170 -X POST "$S/functions/v1/aviso-diario" -H "Authorization: Bearer $T" \
  -H "Content-Type: application/json" -d '{}' -w "\nHTTP %{http_code}\n" | tapa | tee -a "$LOG"
unset T

di; di "Listo. Dile a tu agente: \"ya está, lee el resultado de telegram\"."
