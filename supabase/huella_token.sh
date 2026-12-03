#!/bin/bash
# Calcula la huella SHA256 de un token para compararla con el "Digest" que enseña Supabase
# en Edge Functions > Secrets. La huella no permite recuperar el token: se puede enseñar.
# Uso: bash supabase/huella_token.sh

printf "Pega el token (no se verá): "
read -s T
echo
echo "Caracteres: ${#T}"
case "$T" in
  *" "*|*'"'*|*"'"*) echo "Ojo: el token lleva espacios o comillas. No debería." ;;
esac
case "$T" in
  Bearer*) echo "Ojo: has pegado también la palabra Bearer. Solo va el token." ;;
esac
printf "Huella SHA256: "
printf %s "$T" | shasum -a 256 | cut -d" " -f1
unset T
