# Imagen "dojo-web": Nginx + panel web compilado + app movil (PWA) compilada.
# Construir desde la RAIZ del repo:  docker build -f docker/web/Dockerfile -t USUARIO/dojo2026:web_v1.0.0 .

# Etapa 1: compilar el panel (React + Vite). Node solo existe en las etapas de compilacion, no en la imagen final.
FROM node:22-alpine AS panel
WORKDIR /panel
COPY web-code/panel/package.json web-code/panel/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY web-code/panel/ ./
RUN npm run build

# Etapa 2: compilar la app movil (PWA que se sirve en /app/).
# CAMBIO: antes se copiaba app-code/dist tal como estaba en git, y si alguien olvidaba recompilar y subir el dist
# la imagen salia con una app vieja. Ahora se compila aqui, igual que el panel: la imagen siempre refleja el codigo.
FROM node:22-alpine AS app
WORKDIR /app
COPY app-code/package.json app-code/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY app-code/ ./
RUN npm run build

# Etapa 3: Nginx con el resultado de las dos compilaciones
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=panel /panel/dist /var/www/web-code/panel/dist
COPY --from=app   /app/dist   /var/www/app-code/dist

EXPOSE 80
HEALTHCHECK --interval=15s --timeout=3s --retries=5 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null || exit 1
