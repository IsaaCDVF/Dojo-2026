# API de Dojo OS · v0.1.0

Base: `http://localhost:8080/api` (desarrollo). Todo es JSON en UTF-8.

**Respuesta correcta:** `{ "ok": true, "datos": ... }`  
**Error:** `{ "ok": false, "error": "mensaje para el usuario", "detalle": { ... } }`

**Sesión:** `POST /auth/login` devuelve un `token`; si `debe_cambiar_password` es `true` (entró con contraseña temporal) todo lo que pide permiso responde 403 hasta que llame `PUT /auth/contrasena`. El token se manda en cada petición como `Authorization: Bearer <token>`.
Si la persona tiene varios roles, debe llamar `POST /auth/rol` antes de usar el resto (si no, responde 409).

| Código | Significa |
|---|---|
| 200 / 201 | Correcto / creado |
| 401 | Sin sesión, token inválido o sesión expirada por inactividad |
| 403 | El rol activo no tiene el permiso, o el dato es de otra sucursal |
| 404 / 405 | Ruta o registro no existe / método no permitido |
| 409 | Duplicado, o falta elegir rol |
| 422 | Datos faltantes o inválidos (`detalle.faltan`) |
| 423 | Cuenta bloqueada por intentos fallidos |

## Endpoints (fase 1)

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /salud | pública | Estado de la API y número de tablas |
| POST | /auth/login | pública | `{email, password}` → `{token, roles, debe_elegir_rol, debe_cambiar_password}` |
| POST | /auth/rol | sesión | `{usuario_rol_id}` elige con qué rol y sucursal trabajar |
| GET | /auth/yo | sesión | Usuario, rol activo, todos sus roles y permisos (para el menú) |
| POST | /auth/logout | sesión | Cierra la sesión |
| PUT | /auth/contrasena | sesión | `{actual, nueva}`: mínimo 8, con letras y números, distinta a la actual. Quita `debe_cambiar_password` y cierra sus otras sesiones |
| GET | /sucursales | horarios.ver | Lista; un rol de sucursal solo ve la suya |
| POST | /sucursales | sucursales.gestionar | `{clave (4 letras), nombre, telefono?, domicilio?:{calle, numero?, colonia?, cp, municipio, estado}, disciplinas?:[ids], encargado?: {usuario_id} \| {nuevo:{nombre, apellido_paterno, apellido_materno?, fecha_nacimiento, email, telefono?}}}`. Todo o nada (si el encargado falla no queda la sucursal). Con encargado nuevo responde `encargado_nuevo` con su contraseña temporal. El panel pide todo; la API acepta solo clave y nombre |
| GET | /sucursales/{id} | horarios.ver | Con `domicilio`, `disciplinas` y `personal` (roles activos de la sucursal) |
| PUT | /sucursales/{id} | sucursales.gestionar | `{nombre?, activa?, telefono?, domicilio?, disciplinas?}` — la clave no cambia. Quitar una disciplina con horarios activos → 409. Registra en bitácora cada campo |
| GET | /disciplinas | horarios.ver | Lista con número de grados |
| POST | /disciplinas | disciplinas.gestionar | `{nombre}` |
| GET | /disciplinas/{id}/grados | horarios.ver | Grados en orden |
| GET | /parametros | parametros.ver | Valor vigente de cada parámetro en la sucursal del rol |
| GET | /bitacora | bitacora.ver | `?tabla=&registro_id=` últimos 200 cambios |
| POST | /parametros/valores | parametros.editar | `{clave, valor, sucursal_id?, disciplina_id?, grado_id?}`: cierra el vigente de ese alcance y abre uno nuevo, con bitácora |
| GET | /parametros/historial | parametros.ver | `?clave=`: todos los valores, del más nuevo al más viejo, con sucursal y quién lo cambió |
| GET | /conceptos | horarios.ver | `?tipo=` lista de lo que se cobra |
| POST | /conceptos | precios.gestionar | `{nombre, tipo}` alta de concepto (producto, mensualidad...) |
| GET | /precios | horarios.ver | `?sucursal_id=` cada concepto con su precio vigente (el de la sucursal gana al global) |
| POST | /precios | precios.gestionar | `{concepto_id, monto, sucursal_id?}` cierra el vigente y abre uno nuevo, con bitácora |
| GET | /precios/historial | precios.gestionar | `?concepto_id=` todos los precios que ha tenido |
| GET | /promociones | horarios.ver | `?vigentes=1` paquetes, convenios y descuentos con lo que descuentan |
| POST | /promociones | promociones.gestionar | `{nombre, tipo, codigo?, institucion?, sucursal_id?, vigente_desde, vigente_hasta?, conceptos[]}` |
| PUT | /promociones/{id}/desactivar | promociones.gestionar | baja lógica de la promoción |
| POST | /cotizar | inscripciones.crear | `{sucursal_id?, codigo?, conceptos[{concepto_id, cantidad?}]}` precio, descuento y total por línea |

## Cómo agregar un endpoint
1. Ruta en `api/src/rutas.php` con su permiso.
2. Si el permiso es nuevo: agregarlo en una migración nueva (`INSERT INTO permisos` y `rol_permisos`).
3. Controlador en `api/src/Modulos/<Modulo>/`; copiar el patrón de `SucursalControlador` (transacción + bitácora).
4. Prueba en `pruebas/`, fila en esta tabla y entrada en `CHANGELOG.md`.

## Endpoints · 2.1 Horarios, 2.4 Personas, 2.5 Inscripción

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| PUT | /disciplinas/{id} | disciplinas.gestionar | `{nombre?, activa?}` renombrar o dar de baja lógica |
| POST | /disciplinas/{id}/grados | grados.gestionar | `{nombre, color_cinta?}` agrega un grado al final del orden |
| GET | /horarios | horarios.ver | `?sucursal_id=&disciplina_id=&dia=` clases con instructor, rango de grados e inscritos |
| GET | /horarios/{id} | horarios.ver | La clase con la lista de alumnos inscritos y su grado |
| POST | /horarios | horarios.gestionar | `{sucursal_id, disciplina_id, instructor_id, dia_semana 1-7, hora_inicio, hora_fin, nivel?, grado_desde_id?, grado_hasta_id?, cupo?}`; 409 si el instructor ya tiene clase a esa hora |
| PUT | /horarios/{id}/desactivar | horarios.gestionar | `{forzar?}` 409 si tiene inscritos y no se manda forzar |
| GET | /instructores | horarios.ver | `?sucursal_id=` instructores con rol en esa sucursal |
| GET | /alumnos | alumnos.ver | `?buscar=&estado=` por nombre, matrícula, CURP o teléfono (máx. 100) |
| GET | /alumnos/{id} | alumnos.ver | Ficha: contactos, responsables, inscripciones y grados |
| GET | /alumnos/{id}/foto | alumnos.ver | La foto (imagen, no JSON) |
| POST | /alumnos | alumnos.crear | `{nombre, apellido_paterno, apellido_materno?, fecha_nacimiento, sexo?, curp, foto (data URL), telefono?, email?, sucursal_id?, responsable: {id, parentesco} \| {el_mismo: true} \| {nombre, apellido_paterno, telefono, email?, parentesco}}` → matrícula |
| PUT | /alumnos/{id}/estado | alumnos.baja | `{estado: activo\|suspendido\|baja}`; la baja termina sus inscripciones |
| GET | /responsables | responsables.gestionar | `?buscar=` (mín. 2 letras) con cuántos alumnos paga |
| POST | /inscripciones | inscripciones.crear | `{alumno_id, horario_id, grado_id?, forzar?}`; 409 con `detalle.avisos` si la clase está llena o el grado no entra (se puede forzar y queda en bitácora) |
| PUT | /inscripciones/{id}/terminar | inscripciones.crear | El alumno deja la clase (fecha_fin = hoy) |

## Endpoints · Fase 4 Caja y fase 5 Exámenes

Los adeudos no se guardan: se calculan con inscripciones, grados y pagos. Cada adeudo trae una `clave` (`insc:{alumno}`, `mens:{alumno}:{AAAA-MM}`, `rec:{alumno}:{AAAA-MM}`, `exa:{solicitud}`) y la caja cobra por clave; el servidor vuelve a calcular el precio y la promoción.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /caja/estado-cuenta/{responsable} | pagos.ver | Alumnos a cargo, adeudos (`estado`: vencida, pendiente, por_vencer), saldo a favor y últimos 10 pagos |
| POST | /caja/cotizar | pagos.cobrar | Mismo cuerpo que /caja/cobros; calcula sin guardar |
| POST | /caja/cobros | pagos.cobrar | `{responsable_id, metodo: efectivo\|transferencia, referencia?, codigo?, usar_saldo?, claves[], productos?[{concepto_id, cantidad, alumno_id?}]}` → `{id, folio, total, saldo_usado, a_pagar}`. 422 si una mensualidad vencida va sin su recargo; 409 si una clave ya no está pendiente |
| GET | /caja/pagos/{id} | pagos.ver | Recibo con líneas, descuento, saldo usado y quién cobró |
| PUT | /caja/pagos/{id}/cancelar | pagos.cancelar | `{motivo}` el pago queda reembolsado y lo cobrado vuelve a quedar pendiente |
| GET | /caja/corte | caja.corte | `?fecha=&sucursal_id=` pagos del día y totales por método |
| GET | /examenes | examenes.programar, validar o solicitar | `?estado=&sucursal_id=` fechas con fecha límite y conteo de solicitudes |
| POST | /examenes | examenes.programar | `{sucursal_id?, disciplina_id, fecha: "AAAA-MM-DD HH:MM", sede?}` |
| GET | /examenes/{id} | examenes.programar, validar o solicitar | La fecha con sus solicitudes (un alumno o responsable solo ve las suyas) |
| PUT | /examenes/{id}/estado | examenes.programar | `{estado: realizado\|cancelado}`; no se marca realizado con autorizados sin resultado |
| GET | /examenes/{id}/criterios | examenes.solicitar o validar | `?alumno_id=` grado actual y siguiente, meses y asistencia contra los parámetros, si está en plazo |
| POST | /examenes/{id}/solicitudes | examenes.solicitar | `{alumno_id}` → `por_autorizar` o `fuera_de_plazo`, con `avisos` si no cumple criterios |
| PUT | /solicitudes-examen/{id}/excepcion | examenes.excepcion | `{tipo: fuera_de_plazo\|presentar_sin_pago, decision: autorizada\|rechazada, motivo}` |
| PUT | /solicitudes-examen/{id}/validar | examenes.validar | `{decision: autorizada\|no_autorizada, observaciones}` (obligatorias al no autorizar) |
| PUT | /solicitudes-examen/{id}/resultado | examenes.resultados | `{resultado: aprobada\|reprobada}`; exige pago o excepción; al aprobar agrega el grado con origen examen |
| PUT | /solicitudes-examen/{id}/cancelar | examenes.programar o solicitar | `{motivo: no_pago\|no_se_presento\|a_peticion\|otro, detalle?}`; si ya pagó, genera saldo a favor |

## Endpoints · Fase 3 Asistencia

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /asistencias/clases | asistencia.registrar, validar, manual o ver | `?sucursal_id=&fecha=` clases de ese día con `estado` (en_curso, proxima, terminada), inscritos, registrados y `mia` (si es del instructor) |
| POST | /asistencias/qr | asistencia.registrar | `{codigo, horario_id}` → 201 `{resultado: bienvenido\|retardo, alumno, visita, minutos_tarde, avisos[]}`; 403 `detalle.motivo`: no_inscrito, visita_rechazada, adeudo, alumno_baja (queda en accesos_rechazados); 409 si ya registró esa clase hoy o la clase no es ahora; 404 si el código no existe |
| POST | /asistencias | asistencia.manual | `{alumno_id, horario_id, fecha?, forzar?}` registro a mano (hasta 7 días atrás); 409 con `se_puede_forzar` si una regla lo impide; forzado queda en bitácora |
| GET | /asistencias/clase/{horario} | asistencia.validar, manual o ver | `?fecha=` inscritos con su registro, retardo y visita; rechazos; resumen |
| PUT | /asistencias/clase/{horario}/validar | asistencia.validar | `{fecha?}` marca validados los registros del día |
| DELETE | /asistencias/{id} | asistencia.validar | Quita un registro equivocado (bitácora) |
| GET | /alumnos/{id}/asistencia | asistencia.ver, validar o alumnos.ver | `?desde=&hasta=` (90 días por omisión) registros con retardo y visita, rechazos y resumen (retardos, faltas por retardo, visitas del mes) |
| PUT | /alumnos/{id}/qr | alumnos.editar | Nueva credencial: el QR anterior deja de servir |

El retardo no se guarda: se calcula con el parámetro `minutos_retardo` vigente (por sucursal y disciplina). `retardos_por_falta` dice cuántos retardos son una falta y `visitas_por_mes` cuántas clases puede tomar en otra sucursal.

## Endpoints · 2.6 Carga masiva e Inicio

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| POST | /alumnos/importar | alumnos.importar | `{archivo, csv, sucursal_id?, confirmar?}`. Sin `confirmar`: reporte `{filas, validas, con_error, errores[{fila, campo, mensaje}], muestra[]}` sin guardar. Con `confirmar`: importa solo los válidos → 201 `{importacion_id, creados}`. Máx. 2,000 renglones |
| GET | /importaciones | alumnos.importar | Últimas 50 cargas con estado (completada, con_errores, revertida) |
| PUT | /importaciones/{id}/revertir | alumnos.importar | Borra los alumnos y responsables que creó la carga; 409 si alguno ya tiene clases, pagos, asistencias o exámenes |
| GET | /inicio | (cualquier rol) | `?sucursal_id=` bloques según permisos: alumnos, caja, vencidos (lista de los 8 más atrasados), examenes, asistencia, clases |

Columnas del CSV (encabezado obligatorio, el orden no importa): **nombre, apellido_paterno, fecha_nacimiento, curp**, apellido_materno, sexo, telefono, email, fecha_alta, disciplina, grado, responsable_nombre, responsable_apellido, responsable_telefono, responsable_parentesco y, para un rol global, sucursal (clave o nombre). Fechas `AAAA-MM-DD` o `DD/MM/AAAA`.

## Endpoints · Fase 6 App del alumno y del responsable

El acceso a la app lo da recepción (no hay registro abierto). El alumno entra con su **matrícula**; el responsable con su **teléfono** (10 dígitos). `POST /auth/login` acepta en `email` el correo, la matrícula o el teléfono. Para alumnos y responsables la sesión dura `dias_sesion_app` días (30 por omisión) en lugar de `minutos_inactividad_sesion`.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /alumnos/{id}/app | alumnos.ver | El alumno y sus responsables con `estado` (sin_acceso, codigo_enviado, activo), `usuario`, `codigo_vence`, `ultimo_acceso` |
| POST | /alumnos/{id}/app | alumnos.editar o responsables.gestionar | `{para: alumno\|responsable, responsable_id?}` → 201 `{usuario, codigo, expira, telefono, mensaje}`. Crea el usuario y el rol si hace falta; código de 6 dígitos que vence en 72 h; el anterior deja de servir. Para un alumno sin teléfono, `telefono` es el de su responsable. 422 si el responsable no tiene teléfono; 409 si el teléfono ya es de otro responsable |
| POST | /app/activar | (pública) | `{usuario, codigo, password}` → `{token}`. Contraseña de 8 o más; 5 intentos fallidos bloquean el código (423); cierra las demás sesiones |
| GET | /app/yo | (sesión) | Persona, `alumno_id` (si entrena), `es_responsable` y la lista de alumnos que puede ver |
| GET | /app/alumnos/{id}/inicio | (sesión) | Alumno con `codigo_qr`, grado, clases de hoy, próxima clase, rumbo al siguiente grado con el próximo examen, semana (asistio, retardo, falta, hoy, proxima, sin_clase), racha, estado de pago y avatar puesto |
| GET | /app/alumnos/{id}/camino | (sesión) | Por disciplina: grados con estado (obtenido, actual, siguiente, bloqueado), fecha e insignia; rumbo y examen |
| GET / PUT | /app/alumnos/{id}/avatar | (sesión) | Accesorios con `desbloqueado`, insignias con `obtenida`, equipo puesto y `apariencia`. PUT `{equipo?:[ids], apariencia?:{piel, peinado, color_pelo, vello, complexion}}`: equipo uno por tipo y solo desbloqueados (422); si no se manda `equipo` no se toca. Valores fuera de la lista → 422 |
| GET | /app/alumnos/{id}/examenes | (sesión) | Precio, fechas programadas con criterios, fecha límite y su solicitud; historial |
| POST | /app/alumnos/{id}/examenes/{examen} | (sesión) | Solicita el examen (canal portal) → 201 con `examen` e `instructor` |
| GET | /app/familia | (sesión, responsable) | Alumnos con estado de pago, adeudos (sin los por vencer), total, vencido, saldo a favor, últimos pagos y próximo cargo; 403 si no es responsable |
| GET | /app/pagos/{id} | (sesión, responsable) | Recibo de un pago propio; 404 si es de otra familia |

| GET | /app/cuenta | (sesión) | Mi cuenta: nombre, matrícula, `telefono`, `email`, `domicilio`, `es_responsable` y `entra_con` (con qué puede entrar) |
| PUT | /app/cuenta | (sesión) | `{telefono?, email?, domicilio?:{calle, numero?, colonia?, cp, municipio, estado} \| null, password?}`. Cambiar teléfono o correo pide `password` (422 si falta o está mal). El responsable no puede quedarse sin teléfono (es su usuario) y no puede usar el de otro responsable (409). El correo también sirve para entrar; si ya lo usa otra cuenta → 409. Todo queda en bitácora con la sucursal del alumno |

El modo claro u oscuro de la app se guarda con `PUT /preferencias {tema}` (el mismo de Mi perfil del panel).

`apariencia` viene en inicio, camino, avatar, exámenes y en cada alumno de familia: `{piel 1-6, peinado (rapado, corto, despeinado, rizado, coleta, chongo, largo), color_pelo, vello (ninguno, bigote, candado, barba), complexion (delgada, media, robusta), etapa (nino < 12, joven < 18, adulto), disciplina, personalizada}`. `personalizada` es `false` mientras el alumno no haya guardado su apariencia: la app le pide armar su avatar la primera vez que entra. Un niño nunca lleva vello facial; la disciplina decide el uniforme y los movimientos.

En `/app/alumnos/{id}/…` el alumno solo se ve a sí mismo y el responsable a los alumnos por los que paga (403 "Ese alumno no está en tu cuenta").

## Endpoints · Marca blanca y preferencias

Cada instalación guarda su marca en la tabla `marca` (una fila). Todo lo de la empresa vive en la base de datos, no en el código ni en el `.env`: el mismo sistema sirve a cualquier cliente y, para pasar a SaaS, la fila única se cambia por una por empresa.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /marca | (pública) | `{nombre, lema, tema, color_primario, color_fondo, fuente, fuente_nombre, idioma, moneda, zona_horaria, pais, imagenes: {logo, logo_oscuro, icono}}`. Las imágenes son direcciones con `?v=` para que el navegador las vuelva a pedir cuando cambian |
| PUT | /marca | marca.editar | Cambia solo lo que se manda. `tema`: oceano, dojo, bosque, grafito, ciruela, atardecer o personalizado (requiere `color_primario`). `fuente`: dm-sans, inter, nunito, montserrat, poppins, source-sans, lora, sistema. `fuente_nombre` (letra solo del nombre comercial): igual, oswald, bebas, archivo, russo, playfair, marker. El `nombre` puede traer caracteres combinables (raya arriba U+0305, subrayado U+0332, tachado U+0336): el panel y la app los dibujan como una línea continua. `idioma`: es-MX, en-US. Queda en bitácora |
| GET | /marca/imagen/{tipo} | (pública) | `logo`, `logo_oscuro` o `icono`. Se sirve con `Content-Security-Policy` que no deja ejecutar nada (por los SVG) |
| PUT | /marca/imagen/{tipo} | marca.editar | `{imagen: dataURL}` PNG, JPG, WEBP o SVG hasta 512 KB. Un SVG con scripts, eventos o enlaces externos se rechaza (422) |
| DELETE | /marca/imagen/{tipo} | marca.editar | Vuelve al logo de Dojo OS |
| GET | /marca/manifest/{app} | (pública) | Manifest de la PWA (`app` o `panel`) con el nombre, ícono y color de la empresa |
| GET / PUT | /preferencias | (sesión) | `{idioma (null = el de la empresa), tema: sistema\|claro\|oscuro, letra: normal\|grande\|muy_grande}`. También vienen en `GET /auth/yo` como `preferencias` |

El router acepta parámetros de texto con `{nombre:texto}` (letras minúsculas y guion bajo); `{id}` sigue siendo solo número.

## Endpoints · Personal y accesos

Quién entra al panel, con qué rol y en qué sucursal. Solo se dan roles de **nivel menor** al propio: el súper admin da admin de sucursal, recepción, instructor y tableta; el admin de sucursal da recepción, instructor y tableta, y solo en su sucursal. Nadie cambia a alguien de su mismo nivel o mayor, ni sus propios accesos. Al dar de alta se genera una contraseña temporal (10 caracteres) que se muestra una sola vez, con el mensaje listo para WhatsApp.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /personal | roles.asignar | `?sucursal_id=&q=&inactivos=1`. Cada persona con `roles` (activos e inactivos, `se_puede_quitar`), `nivel`, `editable`, `debe_cambiar_password`, `ultima_vez`. El admin de sucursal solo ve a quien tiene rol en la suya |
| GET | /personal/opciones | roles.asignar | Roles que puede dar quien pregunta y en qué sucursales |
| GET | /personal/{id} | roles.asignar | Ficha |
| POST | /personal | roles.asignar | `{nombre, apellido_paterno, apellido_materno?, fecha_nacimiento (16 a 100 años), sexo?, email, telefono?, roles:[{rol, sucursal_id}]}` → `{usuario_id, email, password_temporal, telefono, mensaje, ficha}`. Correo ya usado → 409. Rol de instructor → queda también en `instructores` (para horarios) |
| PUT | /personal/{id} | roles.asignar | `{nombre?, apellido_paterno?, apellido_materno?, email?, telefono?, activo?}`. Desactivar cierra sus sesiones; no puedes desactivarte |
| POST | /personal/{id}/roles | roles.asignar | `{rol, sucursal_id}`; si lo tuvo antes se reactiva; repetido → 409 |
| DELETE | /personal/{id}/roles/{rid} | roles.asignar | Desactiva el rol (queda en el historial) y cierra las sesiones con ese rol |
| POST | /personal/{id}/contrasena | roles.asignar | Contraseña temporal nueva ("olvidé mi contraseña"); cierra sus sesiones y desbloquea la cuenta |

## Endpoints · Tabletas de asistencia

La tableta de la entrada se conecta con un código (como una tele con una app de video): abre `/tableta/vincular`, muestra 6 dígitos, el admin los escribe en Configuración → Tabletas y la tableta recibe su sesión. Por dentro usa una cuenta interna con rol `tableta` en la sucursal (sin contraseña con la que alguien pueda entrar). Su sesión **no se cierra por inactividad**; se corta con "Desconectar".

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| POST | /dispositivos/solicitar | pública | → `{codigo (6 dígitos), clave (secreta), expira_en: 600}`. Máximo 10 códigos vivos por IP (429) |
| POST | /dispositivos/estado | pública | `{clave}` → `{estado: esperando \| vinculado \| expirado}`; con `vinculado` trae `token` y `dispositivo {nombre, sucursal}` **una sola vez** |
| GET | /dispositivos | roles.asignar | `{tabletas: [{id, nombre, sucursal, activo, conectada, en_linea (habló en los últimos 10 min), ultima_vez, creado_por}], cuentas_con_correo}` (las tabletas de antes, con correo y contraseña). El admin de sucursal solo ve las suyas |
| POST | /dispositivos | roles.asignar | `{codigo, nombre, sucursal_id}`. Código inexistente, usado o vencido → 404 |
| PUT | /dispositivos/{id} | roles.asignar | `{nombre?, activo: 0}`. Desconectar cierra su sesión al momento; se vuelve a conectar con código nuevo (activo: 1 → 422) |

`POST /asistencias/qr` ya no exige `horario_id`: sin él, la clase se busca sola entre las de hoy en la sucursal de la tableta (desde 1 h antes hasta que terminan): la más cercana a esta hora en la que está inscrito y que no ha registrado; si no está inscrito en ninguna, una de su misma disciplina (visita); si tampoco, la más cercana (y se rechaza como no inscrito). Sin clases a esa hora → 409 con `resultado: sin_clase`. La respuesta trae `clase {id, disciplina, hora_inicio}`. Un rol global manda `sucursal_id`.

`GET /marca/manifest/tableta`: manifiesto para "Agregar a pantalla de inicio" en la tableta (abre `/tableta` a pantalla completa).

## Endpoints · Pago en línea (Mercado Pago)

El responsable paga desde la app lo que debe (mensualidad, recargo, inscripción, examen) con tarjeta, OXXO, SPEI o saldo de Mercado Pago (Checkout Pro, API de preferencias). Usa las mismas tablas de la caja: un pago `metodo = pasarela` que nace `pendiente` sin folio y recibe folio al aprobarse. Los montos los calcula el servidor (`Cotizador`, el mismo de la caja). Las llaves se guardan cifradas (`almacen/llaves/pasarela.key`, fuera de git); no se usa el `.env`.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /pasarela | pasarela.configurar | `{modo: apagado\|prueba\|real, public_key, tiene_token, token_final, tiene_secreto, url_publica, url_aviso, https, pagos_hoy}`. El token y la clave nunca se devuelven |
| PUT | /pasarela | pasarela.configurar | `{modo?, public_key?, access_token?, webhook_secret?, url_publica?}` (vacío = borrar). `real` sin token → 422 |
| POST | /pasarela/probar | pasarela.configurar | Llama a `GET /users/me` de Mercado Pago con el token → `{cuenta, correo, pais}` |
| POST | /app/pagos-en-linea | (sesión, responsable) | `{claves: [...]}` → `{pago_id, url, origen, total}`. Con `real` crea la preferencia y `url` es el checkout de Mercado Pago; con `prueba`, `url` es `/app/pago/{id}`. Una línea con un pago en proceso → 409 con `pago_id`. Apagado → 409 |
| GET | /app/pagos-en-linea/{id} | (sesión, dueño) | Estado: `pendiente\|aprobado\|rechazado\|reembolsado`, `vigente`, `medio` (credit_card, debit_card, ticket = OXXO, bank_transfer = SPEI), `ficha_url`, `expira`, `folio`, `mensaje_usuario`, `permite_reintento`, `lineas`, `a_favor`. Si está pendiente en modo real, antes le pregunta a Mercado Pago (busca por `external_reference`): así funciona aunque el aviso no pueda llegar (local) |
| POST | /app/pagos-en-linea/{id}/prueba | (sesión, dueño) | Solo en modo prueba: `{resultado: aprobado\|rechazado\|oxxo\|spei\|pagar_ficha\|vencer}` simula a Mercado Pago |
| POST | /pagos-en-linea/aviso | pública | Webhook de Mercado Pago. Con clave secreta configurada valida `x-signature` (HMAC-SHA256 de `id:{data.id};request-id:{x-request-id};ts:{ts};`) → 401 si no cuadra. Solo `type=payment` en modo real; el pago se vuelve a pedir a Mercado Pago con el token |

Reglas al aplicar lo que dice Mercado Pago: `approved` → folio, `aprobado`, solicitudes de examen ligadas; si alguna línea ya se había pagado en caja mientras tanto, su monto queda como **saldo a favor**. `pending/in_process` → sigue pendiente con la ficha. `rejected` → `rechazado` con el mensaje del catálogo (`fondos_insuficientes`, `datos_tarjeta`, `sospecha_fraude`, `rechazo_banco`); `cancelled` (ficha vencida) → `cancelado`. Un pago aprobado nunca baja a pendiente o rechazado; `refunded/charged_back` lo pasan a `reembolsado`. Cada intento es un pago (RN-35): los rechazados no salen en la app ni en el corte. `GET /app/familia` trae `pago_en_linea` (modo) y cada adeudo en proceso trae `en_linea {pago_id, medio}` (también en el estado de cuenta de la caja).

## Endpoints · Cobro automático mensual con tarjeta (Suscripciones de Mercado Pago)

El responsable lo activa en la app (Pagos → Cobro automático): autoriza su tarjeta una vez **en Mercado Pago** (la tarjeta nunca pasa por el sistema) y cada mes se cobra sola la mensualidad de sus alumnos activos. Usa la API de Suscripciones sin plan (`POST/GET/PUT /preapproval`, `GET /authorized_payments/search`). Tablas `cobros_automaticos` (una suscripción por responsable) y `cobros_automaticos_cobros` (cada intento). Clase `Pasarela\CobroAutomatico`.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /app/cobro-automatico | (sesión, responsable) | `{modo, email, cuentas: [{responsable_id, cobro\|null, monto, alumnos: [{nombre, monto}], dia_cobro, primer_cobro}]}`. `cobro` trae `estado` (pendiente = falta autorizar la tarjeta, activo, pausado), `proximo_cobro`, `medio`, `url_autorizar` (solo pendiente) e `historial` |
| POST | /app/cobro-automatico | (sesión, responsable) | `{email, responsable_id?}` (correo de su cuenta de Mercado Pago) → 201 con el cobro. En `real` crea la suscripción y `url_autorizar` es la página de Mercado Pago; necesita `url_publica` con https (si no, 409). Ya tiene uno → 409. Sin alumnos activos o sin precio → 422. Apagado → 409 |
| PUT | /app/cobro-automatico/{id} | (sesión, dueño) | `{estado: activo\|pausado\|cancelado}`: pausar, reanudar o cancelar (también en Mercado Pago) |
| GET | /app/cobro-automatico/{id}/revisar | (sesión, dueño) | Al volver de Mercado Pago: le pregunta el estado y las cuotas sin esperar el aviso |
| POST | /app/cobro-automatico/{id}/prueba | (sesión, dueño) | Solo en modo prueba: `{accion: autorizar\|aprobado\|rechazado}` |
| GET | /cobros-automaticos | pagos.cobrar | `?estado=vigentes\|cancelado\|todos&sucursal_id=` → `{modo, resumen: {activo, pausado, pendiente, cancelado, mensual}, cobros: [...]}` con nombre, teléfono, alumnos y último cobro. Recepción y admin de sucursal ven solo cuentas con alumnos de su sucursal |
| GET | /cobros-automaticos/{id} | pagos.cobrar | Con su `historial` |
| PUT | /cobros-automaticos/{id} | pagos.cobrar | `{estado, motivo?}` — p. ej. el papá pide cancelarlo en mostrador. Otra sucursal → 403 |
| POST | /cobros-automaticos/{id}/prueba | pagos.cobrar | Igual que en la app (solo modo prueba) |

Reglas: monto = suma de la mensualidad vigente de cada alumno activo; día de cobro = el de su fecha de alta (máximo 28); si debe el mes en curso, el primer cobro es hoy. Cada cuota aprobada se convierte en un pago `pasarela` con folio y `pagos_en_linea.canal = automatico`: paga la mensualidad más vieja pendiente de cada alumno (o adelanta el mes siguiente si está al corriente); lo que sobre queda como saldo a favor; los recargos no se cobran solos. La revisión de cada hora (junto con los avisos) consulta a Mercado Pago (por si el aviso no llegó), ajusta el monto si cambió el precio o los hijos (`PUT /preapproval`) y cancela la suscripción si ya no hay alumnos activos. En modo prueba, el día de cobro simula un cobro aprobado. Mercado Pago reintenta un cobro rechazado y cancela la suscripción tras 3 rechazos (en prueba también). Con cobro automático activo no se manda el aviso de "pago por vencer". El webhook `/pagos-en-linea/aviso` acepta además `subscription_preapproval` y `subscription_authorized_payment` (en Mercado Pago marcar "Planes y suscripciones"). `GET /caja/estado-cuenta/{id}` trae `cobro_automatico`, `/caja/por-cobrar` marca `automatico` y `GET /app/familia` trae `cobro_automatico` y el `canal` de cada pago.

**Precio de los adeudos atrasados:** cada línea del estado de cuenta trae `precio` y `precio_fecha`. La mensualidad se cobra al precio vigente en su día de cobro, el recargo al de su vencimiento y la inscripción al de la fecha de alta (`Tarifas::precioVigente($concepto, $sucursal, $fecha)`). Si en esa fecha no había precio registrado, se usa el de hoy. `Cotizador` y `Tarifas::cotizar` usan esa misma fecha, así que caja, app, QR y cobro automático cobran lo mismo.

## Endpoints · Facturación electrónica (CFDI 4.0 con Facturama)

Clases `Facturacion\Cfdi` (reglas), `Facturacion\Facturama` (cliente de la API Multiemisor: `POST /api-lite/4/cfdis`, `GET /api/Cfdi/{pdf|xml}/issuedLite/{id}`, `DELETE /api-lite/cfdis/{id}?motive=`, `POST /api-lite/csds`). Tablas: `facturacion_config` (una fila), `emisores_fiscales` (RFC que factura: uno general y, si hace falta, uno por sucursal), `perfiles_fiscales` (datos fiscales de cada responsable) y `facturas` (copia de lo timbrado + XML). Modos: `apagado`, `prueba` (todo simulado aquí, XML y hoja "sin validez fiscal"), `sandbox` (Facturama de pruebas) y `real`.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /facturacion | facturacion.configurar | Modo, usuario de Facturama (`tiene_password`, nunca la contraseña), serie, IVA, clave SAT por omisión, plazo, `permitir_app`, `emisores`, `conceptos` (con `clave_sat`/`unidad_sat`), `regimenes`, facturas del mes |
| PUT | /facturacion | facturacion.configurar | `{modo?, usuario?, password?, serie?, iva?: incluido\|no_objeto, clave_sat?, permitir_app?, plazo_dias?, conceptos?: [{id, clave_sat, unidad_sat}]}`. Sandbox/real piden usuario y contraseña; cualquier modo distinto de apagado pide un RFC activo |
| POST | /facturacion/probar | facturacion.configurar | Entra a Facturama (sandbox o real) y marca qué RFC ya tienen sello digital |
| POST/PUT | /facturacion/emisores(/{id}) | facturacion.configurar | `{sucursal_id (null = todas), rfc, razon_social, regimen_fiscal, cp_expedicion, activo?}` |
| POST | /facturacion/emisores/{id}/csd | facturacion.configurar | `{cer, key (base64), password}` → directo a Facturama; no se guarda en el sistema. Solo sandbox/real |
| GET | /facturas | facturas.ver | `?desde&hasta&estado=vigentes\|canceladas&sucursal_id&q` (RFC, nombre, recibo o UUID) → `{modo, resumen, facturas}` |
| GET | /facturas/pago/{id} | facturas.ver | Si ese recibo se puede facturar (`facturable`, `motivo`), vista previa (subtotal, IVA, total, conceptos), su `factura` y el `perfil` fiscal guardado |
| POST | /facturas | facturas.emitir | `{pago_id, rfc, razon_social, regimen_fiscal, cp_fiscal, uso_cfdi, email?}` → 201 timbrada. Guarda los datos fiscales del responsable |
| GET | /facturas/{id}/{pdf\|xml} | facturas.ver | `{nombre, tipo, base64}`. En modo prueba el "pdf" es una hoja HTML |
| POST | /facturas/{id}/cancelar | facturas.cancelar | `{motivo: 02\|03}`. En sandbox/real puede quedar `cancelando` (el SAT espera al receptor) |
| GET | /app/facturas | (sesión, responsable) | Sus pagos de los últimos 3 meses con su factura o si se puede pedir, sus datos fiscales y los catálogos |
| POST | /app/facturas | (sesión, dueño del pago) | Igual que `POST /facturas`; 409 si el dojo apagó `permitir_app` |
| PUT | /app/datos-fiscales | (sesión) | Guarda sus datos fiscales sin facturar |
| GET | /app/facturas/{id}/{pdf\|xml} | (sesión, dueño) | Descarga |

Reglas: una factura vigente por pago (cancelada → se puede volver a facturar, con el folio siguiente). Solo pagos aprobados, no pagados con saldo a favor, dentro de `plazo_dias`. Conceptos = líneas del recibo al precio cobrado (sin las de 100 % de descuento); con IVA incluido el total no cambia y se desglosa base + 16 % por concepto. Forma de pago: efectivo 01, transferencia 03, Mercado Pago según el medio (04 crédito, 28 débito, 01 OXXO, 03 SPEI, 31 otro). Validaciones: RFC, régimen según persona o empresa, uso (G03/G01 no van con régimen 605/616: S01), C.P. de 5 dígitos, sin "S.A. de C.V.", sin público en general. Un pago con factura vigente no se puede cancelar en caja (primero la factura).

## Endpoints · Factura global (público en general)

Los pagos del mes que nadie facturó a su nombre van en una sola factura por RFC: receptor `XAXX010101000` "PUBLICO EN GENERAL", régimen 616, uso S01, C.P. = el de expedición, con `InformacionGlobal` (periodicidad 04 mensual, mes y año). Cada pago es un concepto: clave 01010101, unidad ACT, "Venta", `NoIdentificacion` = folio del recibo, con su IVA. Forma de pago: la del pago de mayor importe. Tabla `factura_global_pagos` (qué pagos ampara); en `facturas`, `tipo = global`, `periodo` y `pago_id` NULL.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /facturas/global | facturas.ver | `?periodo=AAAA-MM` (por omisión el mes pasado) → `{modo, periodo, mes, automatica, mes_anterior, emisores: [{emisor_id, rfc, sucursal_id, factura\|null, pagos, subtotal, iva, total, recibos, se_puede, motivo}]}`. Recepción y admin de sucursal solo ven el RFC propio de su sucursal |
| POST | /facturas/global | facturas.emitir | `{periodo, emisor_id}` → 201. Solo meses cerrados (en modo prueba también el mes en curso). Ya hecha → 409; sin pagos → 409; el RFC general solo lo hace quien ve todas las sucursales (403) |

Reglas: un pago que va en una global vigente ya no se factura a nombre de nadie ni se cancela en caja; si la global se cancela, sus pagos quedan libres. Con `global_automatica` (Configuración → Facturación, activado por omisión), la revisión de cada hora hace sola, los días 1 a 3, la global del mes anterior de cada RFC (el SAT pide emitirla dentro de las 24 horas siguientes al cierre). `GET /facturas` trae `tipo`, `periodo` y `pagos` en las globales y busca también por los recibos que incluyen.

## Endpoints · Avisos automáticos (WhatsApp en 1 toque y notificaciones en la app)

`Avisos::revisar()` arma los avisos y los guarda en `notificaciones` (una fila por canal). Cada uno lleva una `clave` única (`vc:{responsable}:{mes más viejo}`, `pv:{responsable}:{mes}:{días}`, `au:{alumno}:{última fecha}:{persona}`, `ex:{solicitud}:{persona}`), así nunca se repite. Eventos: `pago_por_vencer` (`dias_aviso_pago`), `pago_vencido`, `ausencia` (`dias_sin_asistir`; cuenta desde la última asistencia o desde la inscripción) y `examen_autorizado`. Canal `app`: solo si la persona tiene cuenta (va a la campanita y por Web Push si hay celular suscrito). Canal `whatsapp`: solo si tiene teléfono; lo manda recepción. Las ausencias y exámenes también le llegan al alumno en su app.

`notificaciones.motivo` dice por qué un aviso no salió: `sin_celular` (app: no activó notificaciones, queda en la campanita), `ya_no_aplica` (ya pagó, ya vino o cambió el examen), `vencido` (WhatsApp sin mandar en 7 días), `recepcion` (decidieron no mandarlo). La campanita no muestra los `ya_no_aplica`. A quien ya debe algo vencido no se le arma además "por vencer".

Sin cron: `public/index.php` llama `Avisos::siToca()` en cada petición con sesión; revisa como mucho cada hora, de 8:00 a 21:00, al terminar de responder (`fastcgi_finish_request`). Al autorizar un examen se revisa al momento. Antes de mostrar o mandar, cada aviso se vuelve a validar (si ya pagó, ya vino o el examen se canceló, pasa a `omitida`). Un WhatsApp sin mandar en 7 días también pasa a `omitida`.

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /avisos | avisos.enviar | `?vista=pendientes\|enviados&sucursal_id=` → `{avisos: [{id, evento, persona, telefono, mensaje, fecha_programada, estado, fecha_envio, enviada_por, sucursal, alumno_id}], conteo {por evento}, ultima_revision}`. Solo canal WhatsApp; el admin de sucursal y recepción ven solo su sucursal. Enviados = últimos 30 días |
| PUT | /avisos/{id} | avisos.enviar | `{estado: enviada \| omitida \| programada}` (Ya lo mandé, No mandar, regresar a pendientes). "No mandar" guarda `motivo = recepcion` y quién. Otra sucursal → 403 |
| GET | /avisos/historial | avisos.enviar (o alumnos.ver con `alumno_id`) | `?dias=7&buscar=&evento=&sucursal_id=&alumno_id=` → `{avisos: [{clave, evento, persona, alumnos[], fecha, sucursal, alumno_id, con_app, es_alumno, resumen, app: {estado, motivo, fecha, leida} \| null, whatsapp: {id, estado, motivo, fecha, quien, telefono, mensaje} \| null}], resumen: {avisos, llegaron_celular, leidos, whatsapp_mandados, whatsapp_por_mandar}}`. Una fila por aviso (junta los dos canales). `alumno_id`: los del alumno y los de quien paga por él (ficha) |
| POST | /avisos/revisar | avisos.enviar | Revisa ya → `{pago_por_vencer, pago_vencido, ausencia, examen_autorizado, notificaciones_enviadas}` (nuevos). Si otra revisión está corriendo → `{ocupado: true}` |
| GET | /avisos/plantillas | avisos.configurar | `{plantillas: [{id, evento, canal, titulo, cuerpo, activa}], parametros {dias_aviso_pago, dias_sin_asistir}, celulares_con_notificaciones}` |
| PUT | /avisos/plantillas/{id} | avisos.configurar | `{cuerpo?, titulo? (solo app), activa?}`. Variables: `{nombre} {alumno} {periodo} {monto} {fecha} {dias} {grado} {sucursal} {dojo}`; otra → 422 |
| GET | /app/avisos | (sesión) | La campanita: `{avisos: [{id, evento, titulo, mensaje, fecha, leida, ruta}], sin_leer}` (últimos 60 días de la persona que entró) |
| POST | /app/avisos/leidas | (sesión) | `{ids?}`; sin ids marca todas |
| GET | /app/notificaciones | (sesión) | `{llave (VAPID pública), celulares}` |
| POST | /app/notificaciones | (sesión) | La suscripción del navegador (`PushSubscription.toJSON()`: `{endpoint (https), keys {p256dh, auth}}`). Máximo 5 celulares por cuenta |
| POST | /app/notificaciones/quitar | (sesión) | `{endpoint}`. La app la llama al cerrar sesión |

Web Push sin librerías (`Modulos/Avisos/WebPush.php`): cifrado RFC 8291 (`aes128gcm`) y firma VAPID (RFC 8292, JWT ES256) con OpenSSL. Las llaves VAPID se crean la primera vez y la privada se guarda cifrada en `sistema_estado` (con la misma llave de `almacen/llaves/`). Si se pierde esa llave se crean otras y los celulares se vuelven a suscribir solos al abrir la app. El service worker es `app-code/public/sw.js` (solo notificaciones, sin caché). Necesita https (o `localhost`) y que el servidor pueda salir a internet (fcm.googleapis.com, web.push.apple.com, updates.push.services.mozilla.com).

## Endpoints · Recepción en caja: por cobrar y cobro con QR

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /caja/por-cobrar | pagos.cobrar | `?sucursal_id=&dias=7` → `{cuentas: [{responsable_id, nombre, telefono, alumnos[], total, vencido, estado: vencido\|por_vencer\|pendiente, vencido_desde, vence, en_linea}], conteo, total_vencido}`. Vencidos primero (el más viejo arriba). Recepción y admin de sucursal ven solo la suya |
| POST | /caja/cobro-qr | pagos.cobrar | `{responsable_id, claves, codigo?}` → `{pago_id, url, origen, total}` (201). Mismo cálculo y tablas que el pago desde la app (`PagoEnLineaControlador::iniciar`), con `pagos_en_linea.canal = caja` y sin OXXO/SPEI. `url` es el checkout de Mercado Pago (la pantalla lo muestra como QR). Cuenta de otra sucursal → 409; línea ya en proceso → 409; cobro en línea apagado → 409 |
| GET | /caja/cobro-qr/{id} | pagos.cobrar | Cómo va (la pantalla pregunta cada 3 s). En modo real le pregunta a Mercado Pago; tras una tarjeta rechazada sigue preguntando 1 h (puede intentar con otra en el mismo QR) |
| POST | /caja/cobro-qr/{id}/prueba | pagos.cobrar | Solo modo prueba: `{resultado: aprobado\|rechazado}` |
| PUT | /caja/cobro-qr/{id}/cancelar | pagos.cobrar | Lo cancela (`rechazado`, código `cancelado`). Ya pagado → 409. Si de todos modos pagan después, Mercado Pago avisa y se aplica |

`GET /caja/estado-cuenta/{id}` trae `cobro_qr` (apagado | prueba | real) para mostrar o no la opción "Tarjeta". El recibo y el corte dicen `QR en caja · {correo}` en `cobro`.

## Endpoints · Mi cuenta (cualquier persona con sesión)

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /auth/perfil | (sesión) | `{nombre, apellido_paterno, apellido_materno, email, telefono, roles[]}` |
| PUT | /auth/perfil | (sesión) | `{telefono?, email?, password?}`. Cambiar el correo (con el que entra) pide `password`; correo de otra cuenta → 409. Queda en bitácora |
| GET | /auth/sesiones | (sesión) | Sesiones abiertas de los últimos 30 días: `[{id, ip, equipo ("Chrome · Windows"), creada, ultima_actividad, actual}]` |
| POST | /auth/sesiones/cerrar | (sesión) | `{id}` cierra esa; sin `id` cierra todas menos la actual → `{cerradas}`. La actual → 422 (para eso es logout) |

`GET /app/cuenta` trae además `sucursal {nombre, telefono, direccion}` (para "Ayuda" en la app).

## Endpoints · Reportes

| Método | Ruta | Permiso | Qué hace |
|---|---|---|---|
| GET | /reportes | reportes.ver | `?mes=AAAA-MM&sucursal_id=` (un mes futuro se queda en el actual; el admin de sucursal siempre ve la suya) → `{mes, kpi: {ingresos, ingresos_anterior, cobros, ticket_promedio, activos, activos_anterior, altas, bajas, asistencias, asistencias_por_alumno, vencido, cuentas_vencidas}, serie: [12 × {mes, ingresos, efectivo, transferencia, en_linea, cobros, altas, bajas, activos, asistencias}], por_concepto: [{concepto, total, lineas}], por_sucursal: [{id, sucursal, ingresos, activos, vencido}] (solo con todas), deuda: {d1_30, d31_60, d61, cuentas}, clases: [top 8 {disciplina, dia_semana, hora, nivel, sucursal, asistencias, inscritos}], dias_semana: [7], riesgo: [top 20 {alumno_id, nombre, sucursal, motivos: sin_venir\|debe, dias_sin_venir, nunca_vino, debe, dias_vencido}]}` |

Cómo se calcula: **ingresos** = pagos aprobados del mes (total menos el saldo a favor que se usó; sin pagos hechos solo con saldo, sin cancelados ni rechazados). **Lo vendido por concepto** sí incluye lo pagado con saldo a favor. **Activos al cierre** = alta antes del fin de mes y sin baja antes de esa fecha (la fecha de baja sale de la bitácora). **Vencido** y **riesgo** son de hoy (no del mes elegido): riesgo = más de `dias_sin_asistir` días sin venir (o desde su alta si nunca ha venido) o algo vencido hace más de 30 días.

