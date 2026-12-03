# Imagen "dojo-web": Nginx + panel web compilado (+ pagina de la app movil).
# Construir desde la RAIZ del repo:  docker build -f docker/web/Dockerfile -t USUARIO/dojo-web .

# Etapa 1: compilar el panel (React + Vite). Node solo existe en esta etapa, no en la imagen final.
FROM node:22-alpine AS panel
WORKDIR /panel
COPY web-code/panel/package.json web-code/panel/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY web-code/panel/ ./
RUN npm run build

# Etapa 2: Nginx con el resultado
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=panel /panel/dist /var/www/web-code/panel/dist
COPY app-code/dist /var/www/app-code/dist

EXPOSE 80
HEALTHCHECK --interval=15s --timeout=3s --retries=5 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null || exit 1
