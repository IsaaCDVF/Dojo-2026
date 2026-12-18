#!/bin/sh
# Lo ejecuta el contenedor de MySQL solo la primera vez (volumen vacío).
# Orden: migraciones (estructura), semillas (catálogos que también van en producción) y, al final,
# la carpeta demo (datos de demostración y los que usan las pruebas de pruebas/*.sh).
# La carpeta demo NO se carga si:
#   - no existe (la imagen dojo-db de docker/db/Dockerfile solo copia migraciones y semillas), o
#   - existe el archivo database-code/PRODUCCION (en el servidor: touch database-code/PRODUCCION
#     antes del primer arranque; git lo ignora).
set -e
for f in /dojo-db/migraciones/*.sql /dojo-db/semillas/*.sql; do
  echo "Ejecutando $f"
  mysql -uroot -p"$MYSQL_ROOT_PASSWORD" < "$f"
done
if [ -d /dojo-db/demo ] && [ ! -f /dojo-db/PRODUCCION ]; then
  for f in /dojo-db/demo/*.sql; do
    echo "Ejecutando (demo) $f"
    sed 's/\r$//' "$f" | mysql -uroot -p"$MYSQL_ROOT_PASSWORD"
  done
else
  echo "Base de producción: sin datos de demostración. Entra con admin@dojoos.mx y cambia la contraseña."
fi
