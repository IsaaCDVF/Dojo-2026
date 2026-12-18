# Base de producción · Dojo OS

La base se crea sola la **primera vez** que arranca MySQL con el volumen vacío (`database-code/init.sh`).
Carga, en este orden:

| Carpeta | Qué trae | ¿Producción? |
|---|---|---|
| `migraciones/` | Todas las tablas | Sí |
| `semillas/` | Roles, permisos, conceptos de cobro, parámetros, plantillas de avisos y reportes, configuración de facturación, Taekwondo con sus 13 grados, insignias y accesorios de la app, y el súper administrador `admin@dojoos.mx` | Sí |
| `demo/` | Sucursales Centro/Norte/Poniente, Karate/Jiu-Jitsu/Box, la instructora Laura (`laura@dojoos.mx`), la tableta de Centro (`tableta.centro@dojoos.mx`), horarios y precios de ejemplo | **No**: solo desarrollo y pruebas |
| `simulacion/` | Alumnos y pagos simulados | **No**: nunca se carga solo (se pega a mano en TablePlus) |

## Levantar la base limpia en el servidor

Con `docker compose` (monta todo `database-code`), **antes del primer arranque**:

```bash
touch database-code/PRODUCCION        # init.sh se salta la carpeta demo (git ignora este archivo)
ls database-data/mysql 2>/dev/null    # debe estar vacío o no existir: init.sh solo corre con el volumen vacío
docker compose up -d
docker compose logs db | grep "Base de producción"
```

Con la imagen `dojo-db` (`docker/db/Dockerfile`), la carpeta demo no se copia: la base siempre sale limpia.

> Si el volumen ya tenía datos (la base de pruebas), init.sh **no** vuelve a correr. Para empezar en limpio hay
> que respaldar y vaciar ese volumen primero. Las bases existentes no cambian con esta versión.

## Primer ingreso

1. Entrar al panel con `admin@dojoos.mx` / `Dojo2026!` **antes de abrir el dominio al público**.
   El sistema obliga a cambiar la contraseña; hasta entonces no deja hacer nada más (responde 403).
2. Apariencia y marca: nombre, logo y colores del dojo.
3. Configuración: crear las sucursales reales y las demás disciplinas con sus grados (Taekwondo ya viene).
4. Tarifas: mensualidad, inscripción, examen, pase de día y recargo (la base limpia no trae ningún precio).
5. Personal y accesos: recepcionistas, instructores y administradores de sucursal. Tabletas de asistencia: conectar la de cada sucursal.
6. Pagos en línea: llaves de Mercado Pago (primero de prueba, luego las reales).
7. Facturación: cuenta de Facturama, RFC, sello digital (primero sandbox, luego real).

## Comprobar que está limpia

```sql
SELECT email, debe_cambiar_password FROM usuarios;  -- solo admin@dojoos.mx (1 hasta que cambie la contraseña)
SELECT COUNT(*) FROM sucursales;                    -- 0
SELECT COUNT(*) FROM alumnos;                       -- 0
SELECT COUNT(*) FROM pagos;                         -- 0
SELECT nombre FROM disciplinas;                     -- Taekwondo
```

## Respaldos

Ejemplo de respaldo diario (cron del servidor, fuera de Docker):

```bash
docker compose exec -T db sh -c 'mysqldump -uroot -p"$MYSQL_ROOT_PASSWORD" --single-transaction --routines dojo' \
  | gzip > /respaldos/dojo-$(date +%F).sql.gz
```

Restaurar: `gunzip -c respaldo.sql.gz | docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" dojo'`.
Guardar también `web-code/api/almacen/` (fotos y archivos subidos).
