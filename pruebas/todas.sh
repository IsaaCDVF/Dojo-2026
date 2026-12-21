#!/usr/bin/env bash
# Corre todas las pruebas (o solo la de la variable PRUEBA) contra la URL que se le pase y resume el resultado.
# Normalmente lo lanza pruebas/docker-compose.pruebas.yml; tambien sirve a mano:
#   ./pruebas/todas.sh http://localhost:8080      (OJO: las pruebas dejan datos en esa base)
URL=${1:-http://localhost:8080}

# Espera a que el API responda (la base puede tardar unos segundos en terminar sus migraciones)
for i in $(seq 1 60); do
  curl -sf "$URL/api/salud" >/dev/null && break
  sleep 2
done
curl -sf "$URL/api/salud" || { echo "El API no responde en $URL"; exit 1; }
echo

if [ -n "$PRUEBA" ]; then lista="$PRUEBA"; else lista=$(cd "$(dirname "$0")" && ls *.sh | grep -v '^todas.sh$'); fi

fallidas=""
for p in $lista; do
  echo "=================== $p"
  if bash "$(dirname "$0")/$p" "$URL"; then :; else fallidas="$fallidas $p"; fi
done

echo
echo "=================== RESUMEN"
if [ -z "$fallidas" ]; then echo "Todas las pruebas pasaron."; exit 0; fi
echo "Fallaron:$fallidas"; exit 1
