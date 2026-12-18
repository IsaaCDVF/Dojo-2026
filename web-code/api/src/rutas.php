<?php
// Tabla de rutas de la API. Cada ruta indica el permiso que exige (null = pública,
// '' = solo requiere sesión). Al agregar una ruta, actualizar docs/api.md.
use Dojo\Modulos\Sistema\{SaludControlador, MarcaControlador, PreferenciasControlador};
use Dojo\Modulos\Auth\AuthControlador;
use Dojo\Modulos\Catalogos\{SucursalControlador, DisciplinaControlador, ParametroControlador,
    ConceptoControlador, PrecioControlador, PromocionControlador};
use Dojo\Modulos\Bitacora\BitacoraControlador;
use Dojo\Modulos\Horarios\HorarioControlador;
use Dojo\Modulos\Personas\AlumnoControlador;
use Dojo\Modulos\Inscripciones\InscripcionControlador;
use Dojo\Modulos\Pagos\CajaControlador;
use Dojo\Modulos\Facturacion\{FacturacionControlador, FacturasControlador};
use Dojo\Modulos\Pagos\Pasarela\{PasarelaControlador, PagoEnLineaControlador, CobroQrControlador, CobroAutomaticoControlador};
use Dojo\Modulos\Examenes\ExamenControlador;
use Dojo\Modulos\Asistencia\AsistenciaControlador;
use Dojo\Modulos\Inicio\InicioControlador;
use Dojo\Modulos\App\AccesoControlador;
use Dojo\Modulos\App\AppControlador;
use Dojo\Modulos\Personas\ImportacionControlador;
use Dojo\Modulos\Personal\{PersonalControlador, DispositivoControlador};
use Dojo\Modulos\Avisos\AvisosControlador;

/** @var Dojo\Nucleo\Router $router */
$router->get('/api/salud',                       [SaludControlador::class, 'ver'],             null);

$router->post('/api/auth/login',                 [AuthControlador::class, 'login'],            null);
$router->post('/api/auth/rol',                   [AuthControlador::class, 'elegirRol'],        '');
$router->get('/api/auth/yo',                     [AuthControlador::class, 'yo'],               '');
$router->post('/api/auth/logout',                [AuthControlador::class, 'logout'],           '');
$router->put('/api/auth/contrasena',             [AuthControlador::class, 'cambiarContrasena'], '');
$router->get('/api/auth/perfil',                 [AuthControlador::class, 'perfil'],           '');
$router->put('/api/auth/perfil',                 [AuthControlador::class, 'guardarPerfil'],    '');
$router->get('/api/auth/sesiones',               [AuthControlador::class, 'sesiones'],         '');
$router->post('/api/auth/sesiones/cerrar',       [AuthControlador::class, 'cerrarSesiones'],   '');

$router->get('/api/sucursales',                  [SucursalControlador::class, 'listar'],       'horarios.ver');
$router->post('/api/sucursales',                 [SucursalControlador::class, 'crear'],        'sucursales.gestionar');
$router->put('/api/sucursales/{id}',             [SucursalControlador::class, 'editar'],       'sucursales.gestionar');
$router->get('/api/sucursales/{id}',             [SucursalControlador::class, 'ver'],          'horarios.ver');

// Personal y accesos: alta del personal, sus roles por sucursal y contraseñas temporales
$router->get('/api/personal',                    [PersonalControlador::class, 'listar'],       'roles.asignar');
$router->get('/api/personal/opciones',           [PersonalControlador::class, 'opciones'],     'roles.asignar');
$router->get('/api/personal/{id}',               [PersonalControlador::class, 'ver'],          'roles.asignar');
$router->post('/api/personal',                   [PersonalControlador::class, 'crear'],        'roles.asignar');
$router->put('/api/personal/{id}',               [PersonalControlador::class, 'editar'],       'roles.asignar');
$router->post('/api/personal/{id}/roles',        [PersonalControlador::class, 'darRol'],       'roles.asignar');
$router->delete('/api/personal/{id}/roles/{rid}',[PersonalControlador::class, 'quitarRol'],    'roles.asignar');
$router->post('/api/dispositivos/solicitar',      [DispositivoControlador::class, 'solicitar'], null);
$router->post('/api/dispositivos/estado',         [DispositivoControlador::class, 'estado'],    null);
$router->get('/api/dispositivos',                 [DispositivoControlador::class, 'listar'],    'roles.asignar');
$router->post('/api/dispositivos',                [DispositivoControlador::class, 'vincular'],  'roles.asignar');
$router->put('/api/dispositivos/{id}',            [DispositivoControlador::class, 'editar'],    'roles.asignar');
$router->post('/api/personal/{id}/contrasena',   [PersonalControlador::class, 'restablecer'],  'roles.asignar');

$router->get('/api/disciplinas',                 [DisciplinaControlador::class, 'listar'],     'horarios.ver');
$router->post('/api/disciplinas',                [DisciplinaControlador::class, 'crear'],      'disciplinas.gestionar');
$router->put('/api/disciplinas/{id}',            [DisciplinaControlador::class, 'editar'],     'disciplinas.gestionar');
$router->get('/api/disciplinas/{id}/grados',     [DisciplinaControlador::class, 'grados'],     'horarios.ver');
$router->post('/api/disciplinas/{id}/grados',    [DisciplinaControlador::class, 'crearGrado'], 'grados.gestionar');

// 2.2 Parámetros
$router->get('/api/parametros',                  [ParametroControlador::class, 'vigentes'],    'parametros.ver');
$router->post('/api/parametros/valores',         [ParametroControlador::class, 'guardarValor'],'parametros.editar');
$router->get('/api/parametros/historial',        [ParametroControlador::class, 'historial'],   'parametros.ver');

// 2.3 Tarifas y promociones
$router->get('/api/conceptos',                   [ConceptoControlador::class, 'listar'],       'horarios.ver');
$router->post('/api/conceptos',                  [ConceptoControlador::class, 'crear'],        'precios.gestionar');
$router->get('/api/precios',                     [PrecioControlador::class, 'listar'],         'horarios.ver');
$router->post('/api/precios',                    [PrecioControlador::class, 'guardar'],        'precios.gestionar');
$router->get('/api/precios/historial',           [PrecioControlador::class, 'historial'],      'precios.gestionar');
$router->get('/api/promociones',                 [PromocionControlador::class, 'listar'],      'horarios.ver');
$router->post('/api/promociones',                [PromocionControlador::class, 'crear'],       'promociones.gestionar');
$router->put('/api/promociones/{id}/desactivar', [PromocionControlador::class, 'desactivar'],  'promociones.gestionar');
$router->post('/api/cotizar',                    [PromocionControlador::class, 'cotizar'],     'inscripciones.crear');

// 2.1 Horarios
$router->get('/api/horarios',                    [HorarioControlador::class, 'listar'],        'horarios.ver');
$router->get('/api/horarios/{id}',               [HorarioControlador::class, 'ver'],           'horarios.ver');
$router->post('/api/horarios',                   [HorarioControlador::class, 'crear'],         'horarios.gestionar');
$router->put('/api/horarios/{id}/desactivar',    [HorarioControlador::class, 'desactivar'],    'horarios.gestionar');
$router->get('/api/instructores',                [HorarioControlador::class, 'instructores'],  'horarios.ver');

// 2.4 Personas
$router->get('/api/alumnos',                     [AlumnoControlador::class, 'buscar'],         'alumnos.ver');
$router->post('/api/alumnos',                    [AlumnoControlador::class, 'crear'],          'alumnos.crear');
$router->post('/api/alumnos/importar',           [ImportacionControlador::class, 'importar'],  'alumnos.importar');
$router->get('/api/importaciones',               [ImportacionControlador::class, 'listar'],    'alumnos.importar');
$router->put('/api/importaciones/{id}/revertir', [ImportacionControlador::class, 'revertir'],  'alumnos.importar');
$router->get('/api/inicio',                      [InicioControlador::class, 'resumen'],        '');
$router->get('/api/alumnos/{id}',                [AlumnoControlador::class, 'ver'],            'alumnos.ver');
$router->get('/api/alumnos/{id}/foto',           [AlumnoControlador::class, 'foto'],           'alumnos.ver,asistencia.registrar');
$router->put('/api/alumnos/{id}/estado',         [AlumnoControlador::class, 'cambiarEstado'],  'alumnos.baja');
$router->get('/api/responsables',                [AlumnoControlador::class, 'responsables'],   'responsables.gestionar');

// 2.5 Inscripción
$router->post('/api/inscripciones',              [InscripcionControlador::class, 'crear'],     'inscripciones.crear');
$router->put('/api/inscripciones/{id}/terminar', [InscripcionControlador::class, 'terminar'],  'inscripciones.crear');

// Fase 3 · Asistencia
$router->get('/api/asistencias/clases',          [AsistenciaControlador::class, 'clases'],     'asistencia.registrar,asistencia.validar,asistencia.manual,asistencia.ver');
$router->post('/api/asistencias/qr',             [AsistenciaControlador::class, 'qr'],         'asistencia.registrar');
$router->post('/api/asistencias',                [AsistenciaControlador::class, 'manual'],     'asistencia.manual');
$router->get('/api/asistencias/clase/{id}',      [AsistenciaControlador::class, 'lista'],      'asistencia.validar,asistencia.manual,asistencia.ver');
$router->put('/api/asistencias/clase/{id}/validar', [AsistenciaControlador::class, 'validar'], 'asistencia.validar');
$router->delete('/api/asistencias/{id}',         [AsistenciaControlador::class, 'quitar'],     'asistencia.validar');
$router->get('/api/alumnos/{id}/asistencia',     [AsistenciaControlador::class, 'historial'],  'asistencia.ver,asistencia.validar,alumnos.ver');
$router->put('/api/alumnos/{id}/qr',             [AsistenciaControlador::class, 'regenerarQr'],'alumnos.editar');

// Fase 6 · App del alumno y del responsable (sin permiso de personal: cada quien ve solo lo suyo)
$router->get('/api/app/cuenta',                  [\Dojo\Modulos\App\CuentaControlador::class, 'ver'],     '');
$router->put('/api/app/cuenta',                  [\Dojo\Modulos\App\CuentaControlador::class, 'guardar'], '');
$router->get('/api/alumnos/{id}/app',            [AccesoControlador::class, 'estado'],        'alumnos.ver');
$router->post('/api/alumnos/{id}/app',           [AccesoControlador::class, 'dar'],           'alumnos.editar,responsables.gestionar');
$router->post('/api/app/activar',                [AccesoControlador::class, 'activar'],       null);
$router->get('/api/app/yo',                      [AppControlador::class, 'yo'],               '');
$router->get('/api/app/alumnos/{id}/inicio',     [AppControlador::class, 'inicio'],           '');
$router->get('/api/app/alumnos/{id}/camino',     [AppControlador::class, 'camino'],           '');
$router->get('/api/app/alumnos/{id}/avatar',     [AppControlador::class, 'avatar'],           '');
$router->put('/api/app/alumnos/{id}/avatar',     [AppControlador::class, 'guardarAvatar'],    '');
$router->get('/api/app/alumnos/{id}/examenes',   [AppControlador::class, 'examenes'],         '');
$router->post('/api/app/alumnos/{id}/examenes/{examen}', [AppControlador::class, 'solicitar'], '');
$router->get('/api/app/familia',                 [AppControlador::class, 'familia'],          '');
$router->get('/api/app/pagos/{id}',              [AppControlador::class, 'recibo'],           '');

// Fase 4 · Caja
$router->get('/api/caja/por-cobrar',              [CajaControlador::class, 'porCobrar'],        'pagos.cobrar');
$router->post('/api/caja/cobro-qr',                [CobroQrControlador::class, 'crear'],        'pagos.cobrar');
$router->get('/api/caja/cobro-qr/{id}',            [CobroQrControlador::class, 'ver'],          'pagos.cobrar');
$router->post('/api/caja/cobro-qr/{id}/prueba',    [CobroQrControlador::class, 'prueba'],       'pagos.cobrar');
$router->put('/api/caja/cobro-qr/{id}/cancelar',   [CobroQrControlador::class, 'cancelar'],     'pagos.cobrar');
$router->get('/api/caja/estado-cuenta/{id}',     [CajaControlador::class, 'estadoCuenta'],     'pagos.ver');
$router->post('/api/caja/cotizar',               [CajaControlador::class, 'cotizar'],          'pagos.cobrar');
$router->post('/api/caja/cobros',                [CajaControlador::class, 'cobrar'],           'pagos.cobrar');
$router->get('/api/caja/pagos/{id}',             [CajaControlador::class, 'recibo'],           'pagos.ver');
$router->put('/api/caja/pagos/{id}/cancelar',    [CajaControlador::class, 'cancelar'],         'pagos.cancelar');
$router->get('/api/caja/corte',                  [CajaControlador::class, 'corte'],            'caja.corte');

// Pago en línea (Mercado Pago). La configuración solo la toca el súper admin; el aviso de Mercado Pago es público (se valida su firma)
$router->get('/api/pasarela',                     [PasarelaControlador::class, 'ver'],          'pasarela.configurar');
$router->put('/api/pasarela',                     [PasarelaControlador::class, 'guardar'],      'pasarela.configurar');
$router->post('/api/pasarela/probar',             [PasarelaControlador::class, 'probar'],       'pasarela.configurar');

// Facturación electrónica (CFDI 4.0 con Facturama)
$router->get('/api/facturacion',                          [FacturacionControlador::class, 'ver'],          'facturacion.configurar');
$router->put('/api/facturacion',                          [FacturacionControlador::class, 'guardar'],      'facturacion.configurar');
$router->post('/api/facturacion/probar',                  [FacturacionControlador::class, 'probar'],       'facturacion.configurar');
$router->post('/api/facturacion/emisores',                [FacturacionControlador::class, 'crearEmisor'],  'facturacion.configurar');
$router->put('/api/facturacion/emisores/{id}',            [FacturacionControlador::class, 'editarEmisor'], 'facturacion.configurar');
$router->post('/api/facturacion/emisores/{id}/csd',       [FacturacionControlador::class, 'subirCsd'],     'facturacion.configurar');
$router->get('/api/facturas',                             [FacturasControlador::class, 'listar'],          'facturas.ver');
$router->post('/api/facturas',                            [FacturasControlador::class, 'emitir'],          'facturas.emitir');
$router->get('/api/facturas/global',                      [FacturasControlador::class, 'verGlobal'],       'facturas.ver');
$router->post('/api/facturas/global',                     [FacturasControlador::class, 'emitirGlobal'],    'facturas.emitir');
$router->get('/api/facturas/pago/{id}',                   [FacturasControlador::class, 'dePago'],          'facturas.ver');
$router->get('/api/facturas/{id}/{formato:texto}',        [FacturasControlador::class, 'documento'],       'facturas.ver');
$router->post('/api/facturas/{id}/cancelar',              [FacturasControlador::class, 'cancelar'],        'facturas.cancelar');
$router->get('/api/app/facturas',                         [FacturasControlador::class, 'verApp'],          '');
$router->post('/api/app/facturas',                        [FacturasControlador::class, 'emitirApp'],       '');
$router->put('/api/app/datos-fiscales',                   [FacturasControlador::class, 'guardarPerfilApp'],'');
$router->get('/api/app/facturas/{id}/{formato:texto}',    [FacturasControlador::class, 'documentoApp'],    '');
$router->post('/api/app/pagos-en-linea',          [PagoEnLineaControlador::class, 'crear'],     '');
$router->get('/api/app/pagos-en-linea/{id}',      [PagoEnLineaControlador::class, 'ver'],       '');
$router->post('/api/app/pagos-en-linea/{id}/prueba', [PagoEnLineaControlador::class, 'prueba'], '');
$router->post('/api/pagos-en-linea/aviso',        [PagoEnLineaControlador::class, 'aviso'],     null);

// Cobro automático mensual con tarjeta (Suscripciones de Mercado Pago)
$router->get('/api/app/cobro-automatico',                [CobroAutomaticoControlador::class, 'verApp'],     '');
$router->post('/api/app/cobro-automatico',               [CobroAutomaticoControlador::class, 'activar'],    '');
$router->put('/api/app/cobro-automatico/{id}',           [CobroAutomaticoControlador::class, 'cambiarApp'], '');
$router->get('/api/app/cobro-automatico/{id}/revisar',   [CobroAutomaticoControlador::class, 'revisarApp'], '');
$router->post('/api/app/cobro-automatico/{id}/prueba',   [CobroAutomaticoControlador::class, 'pruebaApp'],  '');
$router->get('/api/cobros-automaticos',                  [CobroAutomaticoControlador::class, 'listar'],     'pagos.cobrar');
$router->get('/api/cobros-automaticos/{id}',             [CobroAutomaticoControlador::class, 'ver'],        'pagos.cobrar');
$router->put('/api/cobros-automaticos/{id}',             [CobroAutomaticoControlador::class, 'cambiar'],    'pagos.cobrar');
$router->post('/api/cobros-automaticos/{id}/prueba',     [CobroAutomaticoControlador::class, 'prueba'],     'pagos.cobrar');

// Fase 5 · Exámenes
$router->get('/api/examenes',                    [ExamenControlador::class, 'listar'],         'examenes.programar,examenes.validar,examenes.solicitar');
$router->post('/api/examenes',                   [ExamenControlador::class, 'programar'],      'examenes.programar');
$router->get('/api/examenes/{id}',               [ExamenControlador::class, 'ver'],            'examenes.programar,examenes.validar,examenes.solicitar');
$router->put('/api/examenes/{id}/estado',        [ExamenControlador::class, 'cambiarEstado'],  'examenes.programar');
$router->get('/api/examenes/{id}/criterios',     [ExamenControlador::class, 'criterios'],      'examenes.solicitar,examenes.validar');
$router->post('/api/examenes/{id}/solicitudes',  [ExamenControlador::class, 'solicitar'],      'examenes.solicitar');
$router->put('/api/solicitudes-examen/{id}/excepcion', [ExamenControlador::class, 'excepcion'], 'examenes.excepcion');
$router->put('/api/solicitudes-examen/{id}/validar',   [ExamenControlador::class, 'validar'],   'examenes.validar');
$router->put('/api/solicitudes-examen/{id}/resultado', [ExamenControlador::class, 'resultado'], 'examenes.resultados');
$router->put('/api/solicitudes-examen/{id}/cancelar',  [ExamenControlador::class, 'cancelar'],  'examenes.programar,examenes.solicitar');

$router->get('/api/bitacora',                    [BitacoraControlador::class, 'buscar'],       'bitacora.ver');

// Marca blanca y preferencias: cada empresa pone su logo, colores, letra e idioma; cada usuario su tema y letra
$router->get('/api/marca',                       [MarcaControlador::class, 'ver'],             null);
$router->put('/api/marca',                       [MarcaControlador::class, 'guardar'],         'marca.editar');
$router->get('/api/marca/imagen/{tipo:texto}',   [MarcaControlador::class, 'imagen'],          null);
$router->put('/api/marca/imagen/{tipo:texto}',   [MarcaControlador::class, 'subirImagen'],     'marca.editar');
$router->delete('/api/marca/imagen/{tipo:texto}', [MarcaControlador::class, 'quitarImagen'],   'marca.editar');
$router->get('/api/marca/manifest/{app:texto}',  [MarcaControlador::class, 'manifest'],        null);
$router->get('/api/preferencias',                [PreferenciasControlador::class, 'ver'],      '');
$router->put('/api/preferencias',                [PreferenciasControlador::class, 'guardar'],  '');

// Avisos automáticos: WhatsApp en 1 toque desde recepción y notificaciones en la app
$router->get('/api/avisos',                        [AvisosControlador::class, 'listar'],          'avisos.enviar');
$router->get('/api/avisos/historial',              [AvisosControlador::class, 'historial'],       'avisos.enviar,alumnos.ver');
$router->post('/api/avisos/revisar',               [AvisosControlador::class, 'revisar'],         'avisos.enviar');
$router->get('/api/avisos/plantillas',             [AvisosControlador::class, 'plantillas'],      'avisos.configurar');
$router->put('/api/avisos/plantillas/{id}',        [AvisosControlador::class, 'guardarPlantilla'],'avisos.configurar');
$router->put('/api/avisos/{id}',                   [AvisosControlador::class, 'marcar'],          'avisos.enviar');
$router->get('/api/app/avisos',                    [AvisosControlador::class, 'bandeja'],         '');
$router->post('/api/app/avisos/leidas',            [AvisosControlador::class, 'leidas'],          '');
$router->get('/api/app/notificaciones',            [AvisosControlador::class, 'llave'],           '');
$router->post('/api/app/notificaciones',           [AvisosControlador::class, 'suscribir'],       '');
$router->post('/api/app/notificaciones/quitar',    [AvisosControlador::class, 'desuscribir'],     '');

// Reportes del dueño y los administradores
$router->get('/api/reportes',                      [\Dojo\Modulos\Reportes\ReportesControlador::class, 'resumen'], 'reportes.ver');

