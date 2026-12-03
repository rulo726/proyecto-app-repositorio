#!/bin/bash
# Prueba la función aviso-diario (sesión 5) en tres llamadas.
# El AGENTE_TOKEN se pide al empezar, sin que se vea, y no se guarda en ningún sitio.
# Uso: bash supabase/probar_aviso.sh

F="https://acnmhdslkbobhzjsbisz.supabase.co/functions/v1/aviso-diario"
RENDER="https://proyecto-app-repositorio.onrender.com"

printf "AGENTE_TOKEN (no se verá al pegarlo): "
read -s AGENTE_TOKEN
echo
if [ ${#AGENTE_TOKEN} -ne 43 ]; then
  echo "Ojo: el token tiene ${#AGENTE_TOKEN} caracteres y deberían ser 43. Sigo igualmente."
fi

echo
echo "== 0. Despertando Render (puede tardar hasta un minuto)..."
curl -s -m 120 "$RENDER/health"
echo

echo
echo "== 1. Sin token (tiene que dar 401 y 'Falta el token o no es el bueno'):"
curl -s -m 30 -X POST "$F" -w "\nHTTP %{http_code}\n"

echo
echo "== 2. Con token, sin enviar a Telegram (tiene que dar ok: true y el texto del aviso):"
curl -s -m 160 -X POST "$F" \
  -H "Authorization: Bearer $AGENTE_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"sin_enviar": true}' -w "\nHTTP %{http_code}\n"

echo
printf "¿Mando el aviso de verdad a tu Telegram? (s/n): "
read RESPUESTA
if [ "$RESPUESTA" = "s" ]; then
  echo "== 3. De verdad (tiene que dar enviado: true y llegarte al móvil):"
  curl -s -m 160 -X POST "$F" -H "Authorization: Bearer $AGENTE_TOKEN" -w "\nHTTP %{http_code}\n"
else
  echo "== 3. Saltado."
fi

unset AGENTE_TOKEN
echo
echo "Listo. Copia todo lo de arriba (no lleva ningún token) y pégaselo a tu agente."
