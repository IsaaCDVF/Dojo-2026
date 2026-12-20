# Imagen "dojo-api": PHP 8.3-FPM con la API ya incluida.
# Construir desde la RAIZ del repo:  docker build -f docker/api/Dockerfile -t USUARIO/dojo2026:api_v1.0.0 .
# PHP-FPM no habla HTTP (habla FastCGI en el 9000): siempre va detras de la imagen dojo-web (Nginx).
FROM php:8.3-fpm-alpine

RUN docker-php-ext-install pdo_mysql \
 && mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

WORKDIR /var/www/web-code/api

COPY --chown=www-data:www-data web-code/api/ ./

# Fotos de alumnos y demas archivos subidos: en el compose esta carpeta es un volumen
RUN mkdir -p almacen/fotos && chown -R www-data:www-data almacen

EXPOSE 9000
