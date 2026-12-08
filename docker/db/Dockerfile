# Imagen "dojo-db": MySQL 8.4 que crea sola las tablas y los datos de prueba la PRIMERA vez
# que arranca con un volumen vacio (init.sh corre migraciones y luego semillas).
# Construir desde la RAIZ del repo:  docker build -f docker/db/Dockerfile -t USUARIO/dojo-db .
FROM mysql:8.4

COPY database-code/migraciones /dojo-db/migraciones
COPY database-code/semillas    /dojo-db/semillas
COPY --chmod=755 database-code/init.sh /docker-entrypoint-initdb.d/init.sh

# Por si el repo se clono en Windows con saltos de linea CRLF: MySQL no ejecutaria el script
RUN sed -i 's/\r$//' /docker-entrypoint-initdb.d/init.sh /dojo-db/migraciones/*.sql /dojo-db/semillas/*.sql

CMD ["mysqld", "--character-set-server=utf8mb4", "--collation-server=utf8mb4_unicode_ci"]
