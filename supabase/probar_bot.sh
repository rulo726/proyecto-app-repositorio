#!/bin/bash
# Comprueba el token del bot de Telegram sin enseñarlo: formato, a qué bot pertenece y
# su huella SHA256 (para compararla con el "Digest" de TELEGRAM_BOT_TOKEN en Supabase).
# Uso: bash supabase/probar_bot.sh

printf "Token del bot (no se verá): "
read -s T
echo
echo "Caracteres: ${#T}"
if printf %s "$T" | grep -Eq '^[0-9]{8,10}:[A-Za-z0-9_-]{35}$'; then
  echo "Formato: bien (números, dos puntos y 35 caracteres)."
else
  echo "Formato: MAL. Tiene que ser solo números:35 caracteres, sin 'bot' delante, sin espacios, comillas ni URL."
fi
echo "Telegram dice (getMe):"
curl -s -m 20 "https://api.telegram.org/bot$T/getMe" | sed -E 's/[0-9]{8,10}:[A-Za-z0-9_-]{35}/<token>/g'
echo
printf "Huella SHA256: "
printf %s "$T" | shasum -a 256 | cut -d" " -f1
unset T
