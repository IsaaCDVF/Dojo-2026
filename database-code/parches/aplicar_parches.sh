#!/bin/sh
# Pone al dia una base que YA existe (volumen creado con una version vieja del proyecto).
#
# Por que hace falta: init.sh (migraciones + semillas) solo corre cuando el volumen de MySQL esta VACIO.
# Si ya levantaste el proyecto antes y despues llegaron migraciones nuevas, la base se queda atras
# (el sintoma es que el panel o la app dan error 500 por tablas que no existen).
#
# Corre todos los parches de esta carpeta en orden de fecha. Cada parche se puede repetir sin duplicar nada,
# asi que es seguro correrlo aunque ya estes al dia. NO borra datos.
#
# Uso, desde la raiz del proyecto (con el stack arriba):
#   docker compose exec -T db sh /dojo-db/parches/aplicar_parches.sh
#
# Si quieres empezar de cero en vez de parchear (se pierden los datos):
#   docker compose down && rm -rf database-data/mysql && docker compose up -d
set -e

DIR="$(dirname "$0")"
for f in "$DIR"/*.sql; do
  echo "Aplicando $(basename "$f")"
  mysql -uroot -p"$MYSQL_ROOT_PASSWORD" dojo < "$f"
done

# Semillas que los parches no cubren y que la API necesita (todas usan INSERT IGNORE / ON DUPLICATE: se pueden repetir)
for f in "$DIR"/../semillas/003_app_demo.sql "$DIR"/../semillas/004_avisos.sql "$DIR"/../semillas/005_reportes.sql "$DIR"/../semillas/006_facturacion.sql; do
  [ -f "$f" ] || continue
  echo "Semilla $(basename "$f")"
  mysql -uroot -p"$MYSQL_ROOT_PASSWORD" dojo < "$f"
done
echo "Base al dia."
