-- ============================================================================
-- DOJO OS - DATOS DE SIMULACION (solo para pruebas; NO usar en produccion)
-- Archivo generado. Contiene unicamente INSERT. Ejecutar UNA sola vez, completo.
--
-- COMO USARLO (TablePlus): abrir la conexion a la base "dojo", pegar TODO este archivo
-- en una pestana de consulta, seleccionar todo (Ctrl+A) y ejecutar (Ctrl+Enter).
-- Todo va dentro de una transaccion: si algo falla no queda nada a medias.
-- Despues del COMMIT final recarga el panel (http://localhost:8080).
--
-- COMO IDENTIFICAR LO SIMULADO
--   * usuarios: correos @sim.dojoos.mx  (contrasena de todos: Dojo2026!)
--   * promociones: codigos SIM-...      * permiso/rol: prefijo sim
--   * importacion tipo datos_prueba: carga_simulada.sql
--
-- COBERTURA: las 67 tablas de la base, con todos los valores de cada ENUM (estados de pagos, examenes,
-- facturas, avisos, cobros automaticos, activaciones de la app, tabletas, etc.).
--
-- APP MOVIL (codigos de activacion de la simulacion): todos los codigos valen 482913.
--   La consulta final de este archivo lista los accesos pendientes (usuario = matricula o telefono).
--   Los usuarios de la app ya activados entran con su usuario y la contrasena Dojo2026!
--
-- ATENCION - 3 tablas de configuracion YA traen su unica fila vacia desde la instalacion
-- (marca, pasarela_config, facturacion_config). Como solo hay una fila posible, esta carga la llena
-- con "INSERT ... ON DUPLICATE KEY UPDATE" (sigue siendo un INSERT). Si no quieres tocar tu
-- configuracion, borra los 3 bloques marcados como "OPCIONAL" antes de ejecutar.
-- Las credenciales de Mercado Pago y Facturama son FICTICIAS (el sistema las marcara como ilegibles
-- hasta que captures las tuyas en Configuracion). Ninguna llave real vive en este archivo.
--
-- Las fechas son relativas a la fecha en que se ejecute (CURDATE()), por eso "hoy",
-- los adeudos vencidos y los proximos examenes se ven vivos.
-- Las matriculas y recibos continuan desde folios.ultimo de cada sucursal.
-- ============================================================================
START TRANSACTION;
SET NAMES utf8mb4;
SET @hoy  = CURDATE();
SET @mes0 = DATE_SUB(CURDATE(), INTERVAL DAYOFMONTH(CURDATE()) - 1 DAY);
SET @anio = YEAR(CURDATE());
SET @yy   = RIGHT(YEAR(CURDATE()), 2);

SET @s_cent = (SELECT id FROM sucursales WHERE clave = 'CENT');
SET @s_nort = (SELECT id FROM sucursales WHERE clave = 'NORT');
SET @s_poni = (SELECT id FROM sucursales WHERE clave = 'PONI');
SET @d_tkd  = (SELECT id FROM disciplinas WHERE nombre = 'Taekwondo');
SET @d_kar  = (SELECT id FROM disciplinas WHERE nombre = 'Karate');
SET @d_jj   = (SELECT id FROM disciplinas WHERE nombre = 'Jiu-Jitsu');
SET @d_box  = (SELECT id FROM disciplinas WHERE nombre = 'Box');
SET @u_admin = (SELECT id FROM usuarios WHERE email = 'admin@dojoos.mx');
SET @u_laura = (SELECT id FROM usuarios WHERE email = 'laura@dojoos.mx');
SET @i_laura = (SELECT i.id FROM instructores i JOIN usuarios u ON u.persona_id = i.persona_id WHERE u.email = 'laura@dojoos.mx');
SET @r_super = (SELECT id FROM roles WHERE nombre = 'super_admin');
SET @r_admin = (SELECT id FROM roles WHERE nombre = 'admin_sucursal');
SET @r_recep = (SELECT id FROM roles WHERE nombre = 'recepcion');
SET @r_instr = (SELECT id FROM roles WHERE nombre = 'instructor');
SET @r_resp  = (SELECT id FROM roles WHERE nombre = 'responsable');
SET @r_alum  = (SELECT id FROM roles WHERE nombre = 'alumno');
SET @r_tabl  = (SELECT id FROM roles WHERE nombre = 'tableta');
SET @c_mens = (SELECT id FROM conceptos WHERE tipo = 'mensualidad' ORDER BY id LIMIT 1);
SET @c_insc = (SELECT id FROM conceptos WHERE tipo = 'inscripcion' ORDER BY id LIMIT 1);
SET @c_exam = (SELECT id FROM conceptos WHERE tipo = 'examen' ORDER BY id LIMIT 1);
SET @c_pase = (SELECT id FROM conceptos WHERE tipo = 'pase_dia' ORDER BY id LIMIT 1);
SET @c_reca = (SELECT id FROM conceptos WHERE tipo = 'recargo' ORDER BY id LIMIT 1);
SET @pl_ok = (SELECT COUNT(*) FROM plantillas_notificacion WHERE evento IN ('pago_por_vencer', 'pago_vencido', 'ausencia', 'examen_autorizado') AND canal IN ('app', 'whatsapp'));

-- Verificacion: este INSERT solo falla (a proposito) si faltan los datos base de las semillas.
INSERT INTO usuarios (persona_id, email, password_hash)
  SELECT NULL, 'verificacion', 'x' FROM DUAL
  WHERE @s_cent IS NULL OR @s_nort IS NULL OR @s_poni IS NULL OR @d_tkd IS NULL OR @d_kar IS NULL OR @d_jj IS NULL OR @d_box IS NULL
     OR @u_admin IS NULL OR @i_laura IS NULL OR @r_super IS NULL OR @r_tabl IS NULL OR @c_mens IS NULL OR @c_reca IS NULL
     OR @r_resp IS NULL OR @r_alum IS NULL OR @pl_ok < 8;

-- Candado: evita cargar el archivo dos veces. Si ya se cargo, esta instruccion falla (nombre de rol repetido)
-- y no se inserta nada mas.
INSERT INTO roles (nombre, descripcion, nivel, alcance) VALUES ('sim_auditor', 'Auditoría de solo consulta (simulado)', 3, 'global');

-- ======================================================================
-- 1. CATALOGOS: sucursales, disciplinas, grados, conceptos, precios, parametros, pasarela, roles
-- ======================================================================
INSERT INTO domicilios (persona_id, calle, numero, colonia, cp, municipio, estado) VALUES
  (NULL, 'Av. Universidad', '1200', 'Del Valle', '03100', 'Benito Juárez', 'Ciudad de México'),
  (NULL, 'Calzada Ignacio Zaragoza', '2500', 'Agrícola Oriental', '08500', 'Iztacalco', 'Ciudad de México');
SET @dom_s0 = LAST_INSERT_ID();
INSERT INTO sucursales (clave, nombre, telefono, domicilio_id, activa) VALUES
  ('SURE', 'Sucursal Sur', '5555126400', @dom_s0, 1),
  ('ORIE', 'Sucursal Oriente', '5555984700', @dom_s0 + 1, 0);
SET @s_sure = (SELECT id FROM sucursales WHERE clave = 'SURE');
SET @s_orie = (SELECT id FROM sucursales WHERE clave = 'ORIE');
INSERT IGNORE INTO disciplinas (nombre, activa) VALUES
  ('Judo', 1),
  ('Muay Thai', 0);
SET @d_jud = (SELECT id FROM disciplinas WHERE nombre = 'Judo');
SET @d_mt  = (SELECT id FROM disciplinas WHERE nombre = 'Muay Thai');
INSERT IGNORE INTO grados (disciplina_id, nombre, orden, color_cinta, activo) VALUES
  (@d_kar, '9 kyu', 1, 'Blanca', 1),
  (@d_kar, '8 kyu', 2, 'Amarilla', 1),
  (@d_kar, '7 kyu', 3, 'Naranja', 1),
  (@d_kar, '6 kyu', 4, 'Verde', 1),
  (@d_kar, '5 kyu', 5, 'Azul', 1),
  (@d_kar, '4 kyu', 6, 'Morada', 1),
  (@d_kar, '3 kyu', 7, 'Café', 1),
  (@d_kar, '1 dan', 8, 'Negra', 1),
  (@d_jj, 'Cinta blanca', 1, 'Blanca', 1),
  (@d_jj, 'Cinta azul', 2, 'Azul', 1),
  (@d_jj, 'Cinta morada', 3, 'Morada', 1),
  (@d_jj, 'Cinta café', 4, 'Café', 1),
  (@d_jj, 'Cinta negra', 5, 'Negra', 1),
  (@d_box, 'Novato', 1, NULL, 1),
  (@d_box, 'Amateur', 2, NULL, 1),
  (@d_box, 'Avanzado', 3, NULL, 1),
  (@d_jud, '6 kyu', 1, 'Blanca', 1),
  (@d_jud, '5 kyu', 2, 'Amarilla', 1),
  (@d_jud, '4 kyu', 3, 'Naranja', 1),
  (@d_jud, '3 kyu', 4, 'Verde', 1),
  (@d_jud, '2 kyu', 5, 'Azul', 1),
  (@d_jud, '1 kyu', 6, 'Café', 1),
  (@d_jud, 'Shodan', 7, 'Negra', 1),
  (@d_mt, 'Nak Muay I', 1, 'Blanca', 1),
  (@d_mt, 'Nak Muay II', 2, 'Amarilla', 1),
  (@d_mt, 'Nak Muay III (en revisión)', 3, 'Verde', 0);
INSERT IGNORE INTO sucursal_disciplinas (sucursal_id, disciplina_id) VALUES
  (@s_cent, @d_jud),
  (@s_nort, @d_box),
  (@s_poni, @d_jud),
  (@s_sure, @d_tkd),
  (@s_sure, @d_kar),
  (@s_sure, @d_box),
  (@s_sure, @d_jud),
  (@s_orie, @d_jj),
  (@s_orie, @d_mt);
INSERT INTO conceptos (nombre, tipo, clave_sat, unidad_sat) VALUES
  ('Uniforme (dobok / gi)', 'producto', '53102700', 'H87'),
  ('Playera del dojo', 'producto', '53101902', 'H87'),
  ('Guantes y protecciones', 'producto', '49161500', 'H87');
SET @c_prod = LAST_INSERT_ID();
SET @c_uni = @c_prod;
SET @c_play = @c_prod + 1;
SET @c_guan = @c_prod + 2;
-- Precios vigentes globales: solo si todavia no hay precio de ese concepto (no pisa lo que ya configuraste en Tarifas)
INSERT INTO precios (concepto_id, sucursal_id, monto, vigente_desde, vigente_hasta)
  SELECT c.id, NULL, 850.00, '2026-01-01', NULL FROM conceptos c WHERE c.id = @c_mens AND NOT EXISTS (SELECT 1 FROM precios p WHERE p.concepto_id = c.id AND p.vigente_hasta IS NULL);
INSERT INTO precios (concepto_id, sucursal_id, monto, vigente_desde, vigente_hasta)
  SELECT c.id, NULL, 600.00, '2026-01-01', NULL FROM conceptos c WHERE c.id = @c_insc AND NOT EXISTS (SELECT 1 FROM precios p WHERE p.concepto_id = c.id AND p.vigente_hasta IS NULL);
INSERT INTO precios (concepto_id, sucursal_id, monto, vigente_desde, vigente_hasta) VALUES
  (@c_mens, NULL, 700.00, '2024-01-01', '2025-01-01'),
  (@c_mens, NULL, 780.00, '2025-01-01', '2026-01-01'),
  (@c_insc, NULL, 500.00, '2024-01-01', '2026-01-01'),
  (@c_uni, NULL, 650.00, '2026-01-01', NULL),
  (@c_play, NULL, 250.00, '2026-01-01', NULL),
  (@c_guan, NULL, 450.00, '2026-01-01', NULL),
  (@c_mens, @s_sure, 900.00, '2026-01-01', NULL),
  (@c_insc, @s_sure, 650.00, '2026-01-01', NULL),
  (@c_mens, @s_sure, 820.00, '2025-06-01', '2026-01-01'),
  (@c_mens, @s_orie, 700.00, '2026-01-01', NULL),
  (@c_insc, @s_orie, 450.00, '2026-01-01', NULL);
INSERT IGNORE INTO codigos_respuesta_pasarela (codigo, descripcion, mensaje_usuario, permite_reintento) VALUES
  ('3ds_requerido', 'Requiere autenticación 3D Secure', 'Tu banco necesita confirmar el pago. Autoriza el cargo desde la app de tu banco e intenta de nuevo.', 1),
  ('tarjeta_robada', 'Tarjeta reportada como robada', 'No pudimos procesar este método de pago. Usa otra tarjeta o paga en la sucursal.', 0),
  ('timeout_pasarela', 'La pasarela no respondió a tiempo', 'El pago no se pudo confirmar. No se hizo ningún cargo; inténtalo de nuevo en unos minutos.', 1);
INSERT IGNORE INTO parametros (clave, descripcion, tipo_dato, unidad) VALUES
  ('factor_recargo_tardio', 'Multiplicador del recargo por pago tardío (simulación)', 'decimal', 'x'),
  ('tolerancia_visita_minutos', 'Minutos de margen para registrar visitas a otra sucursal (simulación)', 'minutos', 'min'),
  ('mensaje_bienvenida', 'Texto de bienvenida para alumnos nuevos (simulación)', 'texto', NULL);
INSERT IGNORE INTO permisos (clave, modulo, descripcion, nivel_minimo) VALUES
  ('sim.auditoria.ver', 'sistema', 'Consultar la auditoría completa (simulado)', 3),
  ('sim.reportes.exportar', 'sistema', 'Exportar reportes a archivo (simulado)', 3);
INSERT IGNORE INTO rol_permisos (rol_id, permiso_id)
  SELECT r.id, p.id FROM roles r JOIN permisos p ON p.clave LIKE 'sim.%' WHERE r.nombre IN ('sim_auditor', 'super_admin', 'admin_sucursal');

-- ======================================================================
-- 2. PERSONAL: instructores, administradores, recepcion y tabletas
-- ======================================================================
INSERT INTO personas (nombre, apellido_paterno, apellido_materno, fecha_nacimiento, sexo, curp, foto) VALUES
  ('Iván', 'Cárdenas', 'Lugo', '1988-09-25', 'M', 'CALI880925HDFRGVL4', NULL),
  ('Marisol', 'Vega', 'Ponce', '1993-07-13', 'F', 'VEPM930713MPLGNRF8', NULL),
  ('Rubén', 'Ibarra', 'Salas', '1985-05-26', 'M', 'IASR850526HJCBLBF8', NULL),
  ('Alicia', 'Zamora', 'Frías', '1997-04-25', 'F', 'ZAFA970425MQTMRLJ6', NULL),
  ('Patricia', 'Montoya', 'Lara', '1981-06-24', 'F', 'MOLP810624MJCNRT94', NULL),
  ('Gerardo', 'Lozano', 'Pineda', '1976-02-15', 'M', 'LOPG760215HQTZNR72', NULL),
  ('Brenda', 'Ávila', 'Santos', '1999-01-05', 'F', 'AISB990105MVZVNRC6', NULL),
  ('Omar', 'Treviño', 'Ruiz', '1995-03-10', 'M', 'TERO950310HQTRZMC7', NULL),
  ('Itzel', 'Cabrera', 'Mora', '2000-11-28', 'F', 'CAMI001128MQTBRTK4', NULL),
  ('Hugo', 'Barrera', 'Lima', '1991-07-01', 'M', 'BALH910701HPLRMGR5', NULL),
  ('Fabiola', 'Nava', 'Ponce', '1996-07-17', 'F', 'NAPF960717MVZVNBE1', NULL),
  ('Entrada Norte', 'Tableta', NULL, '2000-01-01', NULL, NULL, NULL),
  ('Recepción Poniente', 'Tableta', NULL, '2000-01-01', NULL, NULL, NULL),
  ('Tableta', 'Sur', NULL, '2000-01-01', NULL, NULL, NULL),
  ('Entrada Centro', 'Tableta', NULL, '2000-01-01', NULL, NULL, NULL),
  ('Gimnasio Norte', 'Tableta', NULL, '2000-01-01', NULL, NULL, NULL);
SET @p_st = LAST_INSERT_ID();
INSERT INTO instructores (persona_id, fecha_ingreso) VALUES
  (@p_st, DATE_SUB(@hoy, INTERVAL 900 DAY)),
  (@p_st + 1, DATE_SUB(@hoy, INTERVAL 760 DAY)),
  (@p_st + 2, DATE_SUB(@hoy, INTERVAL 1300 DAY)),
  (@p_st + 3, DATE_SUB(@hoy, INTERVAL 410 DAY));
SET @ins0 = LAST_INSERT_ID();

-- ======================================================================
-- 3. PERSONAS: responsables de pago
-- ======================================================================
INSERT INTO personas (nombre, apellido_paterno, apellido_materno, fecha_nacimiento, sexo, curp, foto) VALUES
  ('Alondra', 'López', 'Herrera', '1991-10-15', 'F', 'LOHA911015MDFPRL79', NULL),
  ('Diana', 'García', 'Núñez', '1976-05-25', 'F', 'GAND760525MVZRXN33', NULL),
  ('María', 'Rodríguez', 'Torres', '1989-05-17', 'F', 'ROTM890517MNLDRRJ4', NULL),
  ('Paulina', 'Peña', 'Campos', '1965-05-04', 'F', 'PECP650504MMCXMLD1', NULL),
  ('Andrea', 'Gutiérrez', 'Aguilar', '1969-06-09', 'F', 'GUAA690609MMCTGN52', NULL),
  ('Camila', 'Castillo', 'Romero', '1967-02-26', 'F', 'CARC670226MJCSMMA3', NULL),
  ('Paola', 'Gutiérrez', 'Sánchez', '1992-06-26', 'F', 'GUSP920626MQTTNLD6', NULL),
  ('Fernanda', 'Núñez', 'Martínez', '1982-02-08', 'F', 'NUMF820208MDFXRRV3', NULL),
  ('Mariana', 'Gutiérrez', 'Pérez', '1980-04-11', 'F', 'GUPM800411MPLTRRS0', NULL),
  ('Alondra', 'Vázquez', 'Estrada', '1997-06-12', 'F', 'VAEA970612MVZZSLA8', NULL),
  ('Camila', 'Navarro', NULL, '1975-05-19', 'F', 'NAXC750519MVZVXMY6', NULL),
  ('Regina', 'Sánchez', 'Núñez', '1983-02-07', 'F', 'SANR830207MMCNXGL5', NULL),
  ('Paola', 'Ramos', 'Rojas', '1980-07-11', 'F', 'RARP800711MGTMJL64', NULL),
  ('Mateo', 'Rojas', NULL, '1989-03-29', 'M', 'ROXM890329HQTJXTM7', NULL),
  ('Gabriela', 'García', NULL, '1980-03-24', 'F', 'GAXG800324MQTRXB90', NULL);
SET @p_re = LAST_INSERT_ID();

-- ======================================================================
-- 4. PERSONAS: alumnos
-- ======================================================================
INSERT INTO personas (nombre, apellido_paterno, apellido_materno, fecha_nacimiento, sexo, curp, foto) VALUES
  ('Jimena', 'Rojas', NULL, '2013-03-20', 'F', 'ROXJ130320MMCJXMM8', 'fotos/sim_001.jpg'),
  ('Camila', 'Rojas', 'Gutiérrez', '2014-08-03', 'F', 'ROGC140803MJCJTMO9', 'fotos/sim_002.jpg'),
  ('Ana', 'Rojas', 'Campos', '2011-11-11', 'F', 'ROCA111111MQTJMNR5', 'fotos/sim_003.jpg'),
  ('Ana', 'López', 'García', '2016-08-26', 'F', 'LOGA160826MNLPRNJ1', NULL),
  ('Héctor', 'López', 'García', '2017-11-22', 'M', 'LOGH171122HVZPRCT0', 'fotos/sim_005.jpg'),
  ('José', 'García', 'Ramírez', '2013-10-07', 'M', 'GARJ131007HVZRMSL4', 'fotos/sim_006.jpg'),
  ('Luis', 'Vázquez', 'Flores', '1994-06-02', 'M', 'VAFL940602HNLZLSK7', 'fotos/sim_007.jpg'),
  ('Mateo', 'García', 'Salazar', '1994-12-23', 'M', 'GASM941223HPLRLTQ0', 'fotos/sim_008.jpg'),
  ('Luis', 'Reyes', 'Gutiérrez', '1995-12-24', 'M', 'REGL951224HNLYTS58', 'fotos/sim_009.jpg'),
  ('Santiago', 'Cruz', NULL, '1998-02-14', 'M', 'CUXS980214HDFRXN38', 'fotos/sim_010.jpg'),
  ('Diana', 'Flores', 'Martínez', '1996-09-23', 'F', 'FOMD960923MNLLRNR5', 'fotos/sim_011.jpg'),
  ('Fernanda', 'López', 'Martínez', '2004-12-31', 'X', 'LOMF041231XMCPRR28', 'fotos/sim_012.jpg'),
  ('Andrea', 'Ramírez', 'Hernández', '2007-02-22', 'F', 'RAHA070222MDFMRN73', NULL),
  ('Lucía', 'García', 'Ramírez', '2020-09-15', 'F', 'GARL200915MVZRMCN4', 'fotos/sim_014.jpg'),
  ('Valentina', 'García', 'Ramírez', '2018-07-28', 'F', 'GARV180728MJCRMLJ7', 'fotos/sim_015.jpg'),
  ('Daniel', 'Ramos', 'Torres', '1998-03-19', 'M', 'RATD980319HQTMRNK9', 'fotos/sim_016.jpg'),
  ('Fernanda', 'Pérez', 'Romero', '2012-07-29', 'F', 'PERF120729MJCRMRA4', 'fotos/sim_017.jpg'),
  ('Ángel', 'Pérez', 'Romero', '2012-10-26', 'M', 'PERA121026HNLRMNO9', 'fotos/sim_018.jpg'),
  ('Natalia', 'Rodríguez', 'Sánchez', '2009-04-30', 'F', 'ROSN090430MMCDNT91', 'fotos/sim_019.jpg'),
  ('Gabriela', 'Peña', NULL, '2015-11-14', 'F', 'PEXG151114MDFXXBN5', 'fotos/sim_020.jpg'),
  ('Luis', 'Peña', 'Estrada', '2016-01-13', 'M', 'PEEL160113HMCXSS99', 'fotos/sim_021.jpg'),
  ('Renata', 'Peña', 'Díaz', '1988-02-06', 'F', 'PEDR880206MNLXZND1', 'fotos/sim_022.jpg'),
  ('Iker', 'Gutiérrez', 'Estrada', '2016-01-02', 'M', 'GUEI160102HMCTSK50', 'fotos/sim_023.jpg'),
  ('Andrea', 'Gutiérrez', 'Ramírez', '1999-10-17', 'F', 'GURA991017MDFTMNA1', 'fotos/sim_024.jpg'),
  ('Gabriela', 'Ramos', 'Cruz', '2005-06-02', 'F', 'RACG050602MNLMRBI0', 'fotos/sim_025.jpg'),
  ('Diana', 'Guerrero', 'Navarro', '2001-11-15', 'F', 'GUND011115MDFRVNX7', NULL),
  ('Daniela', 'Castillo', 'Chávez', '2012-01-28', 'F', 'CACD120128MJCSHN09', 'fotos/sim_027.jpg'),
  ('Iker', 'Castillo', 'Chávez', '2015-01-28', 'M', 'CACI150128HDFSHKI2', 'fotos/sim_028.jpg'),
  ('María', 'Ortiz', NULL, '2009-01-10', 'F', 'OIXM090110MGTRXRO2', 'fotos/sim_029.jpg'),
  ('Gabriela', 'Ramírez', 'Martínez', '1998-11-20', 'F', 'RAMG981120MMCMRBJ3', 'fotos/sim_030.jpg'),
  ('Diego', 'Núñez', 'García', '2019-05-02', 'M', 'NUGD190502HDFXRGJ4', 'fotos/sim_031.jpg'),
  ('Adrián', 'Núñez', 'López', '2013-03-15', 'M', 'NULA130315HVZXPD70', 'fotos/sim_032.jpg'),
  ('Mariana', 'Navarro', 'Gutiérrez', '2017-05-02', 'F', 'NAGM170502MGTVTRJ9', 'fotos/sim_033.jpg'),
  ('Alondra', 'Gutiérrez', 'García', '2011-01-03', 'F', 'GUGA110103MDFTRLF4', 'fotos/sim_034.jpg'),
  ('Fernando', 'López', 'Romero', '1989-01-05', 'M', 'LORF890105HQTPMR25', 'fotos/sim_035.jpg'),
  ('Adrián', 'Morales', NULL, '1997-05-28', 'M', 'MOXA970528HNLRXDE3', 'fotos/sim_036.jpg'),
  ('Jimena', 'Gutiérrez', 'García', '2013-10-06', 'F', 'GUGJ131006MGTTRMW4', 'fotos/sim_037.jpg'),
  ('Leonardo', 'Sánchez', 'Jiménez', '2018-09-12', 'M', 'SAJL180912HNLNMNW6', 'fotos/sim_038.jpg'),
  ('Sofía', 'Torres', NULL, '1999-05-31', 'F', 'TOXS990531MGTRXFE1', NULL),
  ('Isabella', 'Ramos', 'Estrada', '2015-11-24', 'F', 'RAEI151124MMCMSSG2', 'fotos/sim_040.jpg');
SET @p_al = LAST_INSERT_ID();

-- ======================================================================
-- 5. PERSONAS: visitantes con pase de un dia
-- ======================================================================
INSERT INTO personas (nombre, apellido_paterno, apellido_materno, fecha_nacimiento, sexo, curp, foto) VALUES
  ('María', 'Campos', 'Sánchez', '1982-01-13', 'F', 'CASM820113MDFMNRR7', NULL),
  ('Mariana', 'Chávez', 'Ramos', '2006-04-16', 'F', 'CARM060416MVZHMR95', NULL),
  ('Eduardo', 'García', 'Salazar', '1993-12-31', 'M', 'GASE931231HVZRLD62', NULL),
  ('Leonardo', 'Cruz', 'García', '1992-08-22', 'M', 'CUGL920822HDFRRN98', NULL),
  ('Bruno', 'Jiménez', NULL, '2001-06-20', 'M', 'JIXB010620HPLMXRQ2', NULL),
  ('Gabriela', 'García', 'Morales', '1981-09-05', 'F', 'GAMG810905MNLRRBA4', NULL);
SET @p_pd = LAST_INSERT_ID();

-- ======================================================================
-- 6. CONTACTOS, DOMICILIOS Y DATOS ACADEMICOS
-- ======================================================================
INSERT INTO contactos (persona_id, tipo, valor, principal) VALUES
  (@p_st, 'telefono', '3321419524', 1),
  (@p_st, 'whatsapp', '5597901907', 0),
  (@p_st, 'email', 'ivan.cardenas@sim.dojoos.mx', 0),
  (@p_st + 1, 'telefono', '3372366992', 1),
  (@p_st + 1, 'email', 'marisol.vega@sim.dojoos.mx', 0),
  (@p_st + 2, 'telefono', '5608225343', 1),
  (@p_st + 2, 'whatsapp', '5691209253', 0),
  (@p_st + 2, 'email', 'ruben.ibarra@sim.dojoos.mx', 0),
  (@p_st + 3, 'telefono', '8167525539', 1),
  (@p_st + 3, 'email', 'alicia.zamora@sim.dojoos.mx', 0),
  (@p_st + 4, 'telefono', '3302151702', 1),
  (@p_st + 4, 'email', 'patricia.montoya@sim.dojoos.mx', 0),
  (@p_st + 5, 'telefono', '5580280225', 1),
  (@p_st + 5, 'email', 'gerardo.lozano@sim.dojoos.mx', 0),
  (@p_st + 6, 'telefono', '8149802017', 1),
  (@p_st + 6, 'whatsapp', '3384194828', 0),
  (@p_st + 6, 'email', 'brenda.avila@sim.dojoos.mx', 0),
  (@p_st + 7, 'telefono', '5547917147', 1),
  (@p_st + 7, 'email', 'omar.trevixo@sim.dojoos.mx', 0),
  (@p_st + 8, 'telefono', '5577610134', 1),
  (@p_st + 8, 'email', 'itzel.cabrera@sim.dojoos.mx', 0),
  (@p_st + 9, 'telefono', '3300987885', 1),
  (@p_st + 9, 'email', 'hugo.barrera@sim.dojoos.mx', 0),
  (@p_st + 10, 'telefono', '3357091961', 1),
  (@p_st + 10, 'email', 'fabiola.nava@sim.dojoos.mx', 0),
  (@p_re, 'telefono', '5634005763', 1),
  (@p_re, 'whatsapp', '8124358791', 0),
  (@p_re, 'email', 'alondra.lopez@yahoo.com.mx', 0),
  (@p_re + 1, 'telefono', '5509600582', 1),
  (@p_re + 1, 'email', 'diana.garcia@yahoo.com.mx', 0),
  (@p_re + 2, 'telefono', '5531471175', 1),
  (@p_re + 2, 'whatsapp', '8144195100', 0),
  (@p_re + 2, 'email', 'maria.rodriguez@yahoo.com.mx', 0),
  (@p_re + 3, 'telefono', '5501887043', 1),
  (@p_re + 3, 'email', 'paulina.pexa@yahoo.com.mx', 0),
  (@p_re + 4, 'telefono', '5561764316', 1),
  (@p_re + 4, 'whatsapp', '5585954608', 0),
  (@p_re + 4, 'email', 'andrea.gutierrez@hotmail.com', 0),
  (@p_re + 5, 'telefono', '5688985658', 1),
  (@p_re + 5, 'whatsapp', '8140523755', 0),
  (@p_re + 5, 'email', 'camila.castillo@yahoo.com.mx', 0),
  (@p_re + 6, 'telefono', '5531692509', 1),
  (@p_re + 6, 'email', 'paola.gutierrez@outlook.com', 0),
  (@p_re + 7, 'telefono', '8101324451', 1),
  (@p_re + 7, 'whatsapp', '5571658888', 0),
  (@p_re + 7, 'email', 'fernanda.nuxez@gmail.com', 0),
  (@p_re + 8, 'telefono', '8193408189', 1),
  (@p_re + 8, 'email', 'mariana.gutierrez@gmail.com', 0),
  (@p_re + 9, 'telefono', '5504988674', 1),
  (@p_re + 9, 'whatsapp', '5671048389', 0),
  (@p_re + 9, 'email', 'alondra.vazquez@outlook.com', 0),
  (@p_re + 10, 'telefono', '8109554727', 1),
  (@p_re + 10, 'email', 'camila.navarro@yahoo.com.mx', 0),
  (@p_re + 11, 'telefono', '5538747666', 1),
  (@p_re + 11, 'whatsapp', '5610625281', 0),
  (@p_re + 11, 'email', 'regina.sanchez@yahoo.com.mx', 0),
  (@p_re + 12, 'telefono', '3335274382', 1),
  (@p_re + 12, 'whatsapp', '8158039499', 0),
  (@p_re + 12, 'email', 'paola.ramos@gmail.com', 0),
  (@p_re + 13, 'telefono', '8101874193', 1),
  (@p_re + 13, 'email', 'mateo.rojas@yahoo.com.mx', 0),
  (@p_re + 14, 'telefono', '5501969873', 1),
  (@p_re + 14, 'email', 'gabriela.garcia@outlook.com', 0),
  (@p_al, 'telefono', '5693775177', 1),
  (@p_al, 'whatsapp', '8178922152', 0),
  (@p_al + 3, 'telefono', '5671477813', 1),
  (@p_al + 6, 'telefono', '5678223104', 1),
  (@p_al + 6, 'email', 'luis.vazquez@yahoo.com.mx', 0),
  (@p_al + 7, 'telefono', '5586356081', 1),
  (@p_al + 7, 'email', 'mateo.garcia@yahoo.com.mx', 0),
  (@p_al + 8, 'telefono', '5595961234', 1),
  (@p_al + 8, 'whatsapp', '8150011131', 0),
  (@p_al + 8, 'email', 'luis.reyes@hotmail.com', 0),
  (@p_al + 9, 'telefono', '5623669004', 1),
  (@p_al + 9, 'email', 'santiago.cruz@gmail.com', 0),
  (@p_al + 10, 'telefono', '5541594442', 1),
  (@p_al + 10, 'email', 'diana.flores@yahoo.com.mx', 0),
  (@p_al + 11, 'telefono', '3356089459', 1),
  (@p_al + 11, 'email', 'fernanda.lopez@hotmail.com', 0),
  (@p_al + 12, 'telefono', '5626681574', 1),
  (@p_al + 12, 'whatsapp', '8145329880', 0),
  (@p_al + 12, 'email', 'andrea.ramirez@hotmail.com', 0),
  (@p_al + 15, 'telefono', '3351707916', 1),
  (@p_al + 15, 'email', 'daniel.ramos@yahoo.com.mx', 0),
  (@p_al + 18, 'telefono', '5623595033', 1),
  (@p_al + 18, 'email', 'natalia.rodriguez@hotmail.com', 0),
  (@p_al + 21, 'telefono', '5691734105', 1),
  (@p_al + 21, 'email', 'renata.pexa@yahoo.com.mx', 0),
  (@p_al + 23, 'telefono', '5647151506', 1),
  (@p_al + 23, 'email', 'andrea.gutierrez@yahoo.com.mx', 0),
  (@p_al + 24, 'telefono', '5537739399', 1),
  (@p_al + 24, 'whatsapp', '5677480014', 0),
  (@p_al + 24, 'email', 'gabriela.ramos@outlook.com', 0),
  (@p_al + 25, 'telefono', '8134211989', 1),
  (@p_al + 25, 'email', 'diana.guerrero@hotmail.com', 0),
  (@p_al + 27, 'telefono', '8141235583', 1),
  (@p_al + 29, 'telefono', '5589571342', 1),
  (@p_al + 29, 'email', 'gabriela.ramirez@hotmail.com', 0),
  (@p_al + 30, 'telefono', '5663196766', 1),
  (@p_al + 33, 'telefono', '8140581401', 1),
  (@p_al + 33, 'email', 'alondra.gutierrez@hotmail.com', 0),
  (@p_al + 34, 'telefono', '3327020908', 1),
  (@p_al + 34, 'email', 'fernando.lopez@gmail.com', 0),
  (@p_al + 35, 'telefono', '5632169430', 1),
  (@p_al + 35, 'email', 'adrian.morales@gmail.com', 0),
  (@p_al + 36, 'telefono', '5650202493', 1),
  (@p_al + 36, 'whatsapp', '5598511341', 0),
  (@p_al + 38, 'telefono', '5657633913', 1),
  (@p_al + 38, 'email', 'sofia.torres@outlook.com', 0),
  (@p_al + 39, 'telefono', '5542340928', 1),
  (@p_pd, 'telefono', '5660650880', 1),
  (@p_pd + 1, 'telefono', '3323942970', 1),
  (@p_pd + 2, 'telefono', '3310583431', 1),
  (@p_pd + 3, 'telefono', '3313213444', 1),
  (@p_pd + 4, 'telefono', '5545441009', 1),
  (@p_pd + 5, 'telefono', '3346761424', 1);
INSERT INTO domicilios (persona_id, calle, numero, colonia, cp, municipio, estado) VALUES
  (@p_st, 'Calle Hidalgo', '13', 'Lindavista', '07300', 'Gustavo A. Madero', 'Ciudad de México'),
  (@p_st + 1, 'Calle Madero', '547', 'Vallejo', '07870', 'Gustavo A. Madero', 'Ciudad de México'),
  (@p_st + 2, 'Av. División del Norte', '896', 'Portales', '03300', 'Benito Juárez', 'Ciudad de México'),
  (@p_st + 3, 'Av. Insurgentes Sur', NULL, 'Agrícola Oriental', '08500', 'Iztacalco', 'Ciudad de México'),
  (@p_st + 4, 'Av. Insurgentes Sur', '513', 'Agrícola Oriental', '08500', 'Iztacalco', 'Ciudad de México'),
  (@p_st + 5, 'Calle Juárez', '612', 'Narvarte', '03020', 'Benito Juárez', 'Ciudad de México'),
  (@p_st + 6, 'Calzada de Tlalpan', '334', 'Portales', '03300', 'Benito Juárez', 'Ciudad de México'),
  (@p_st + 7, 'Av. Río Churubusco', '310', 'Clavería', '02080', 'Azcapotzalco', 'Ciudad de México'),
  (@p_st + 8, 'Calle Allende', '391', 'Narvarte', '03020', 'Benito Juárez', 'Ciudad de México'),
  (@p_st + 9, 'Av. Revolución', '783', 'Agrícola Oriental', '08500', 'Iztacalco', 'Ciudad de México'),
  (@p_st + 10, 'Calzada de Tlalpan', '255', 'Santa Úrsula', '04650', 'Coyoacán', 'Ciudad de México'),
  (@p_re, 'Calzada de Tlalpan', '836', 'Vallejo', '07870', 'Gustavo A. Madero', 'Ciudad de México'),
  (@p_re + 1, 'Calle Zaragoza', '856', 'Narvarte', '03020', 'Benito Juárez', 'Ciudad de México'),
  (@p_re + 2, 'Av. Universidad', '508', NULL, '03100', 'Benito Juárez', 'Ciudad de México'),
  (@p_re + 3, 'Av. Revolución', '458', 'Vallejo', '07870', 'Gustavo A. Madero', 'Ciudad de México'),
  (@p_re + 4, 'Calle Hidalgo', '852', 'Portales', '03300', 'Benito Juárez', 'Ciudad de México'),
  (@p_re + 5, 'Av. Universidad', '806', NULL, '04000', 'Coyoacán', 'Ciudad de México'),
  (@p_re + 6, 'Calle Juárez', '708', 'Roma Norte', '06700', 'Cuauhtémoc', 'Ciudad de México'),
  (@p_re + 7, 'Av. División del Norte', '713', 'Coyoacán Centro', '04000', 'Coyoacán', 'Ciudad de México'),
  (@p_re + 8, 'Calle Zaragoza', '261', 'Vallejo', '07870', 'Gustavo A. Madero', 'Ciudad de México'),
  (@p_re + 9, 'Calle Madero', '467', 'Tlalpan Centro', '14000', 'Tlalpan', 'Ciudad de México'),
  (@p_re + 10, 'Av. Universidad', '173', 'Santa Úrsula', '04650', 'Coyoacán', 'Ciudad de México'),
  (@p_re + 11, 'Calle Madero', '970', 'Del Valle', '03100', 'Benito Juárez', 'Ciudad de México'),
  (@p_re + 12, 'Calle Allende', '725', 'Tlalpan Centro', '14000', 'Tlalpan', 'Ciudad de México'),
  (@p_al + 6, 'Av. Insurgentes Sur', '796', 'Tlalpan Centro', '14000', 'Tlalpan', 'Ciudad de México'),
  (@p_al + 7, 'Av. Revolución', '697', 'Tlalpan Centro', '14000', 'Tlalpan', 'Ciudad de México'),
  (@p_al + 8, 'Calle Zaragoza', '597', 'Roma Norte', '06700', 'Cuauhtémoc', 'Ciudad de México'),
  (@p_al + 9, 'Calle Morelos', '230', 'Portales', '03300', 'Benito Juárez', 'Ciudad de México'),
  (@p_al + 10, 'Calle Juárez', '822', 'Coyoacán Centro', '04000', 'Coyoacán', 'Ciudad de México'),
  (@p_al + 11, 'Calzada de Tlalpan', '26', 'Coyoacán Centro', '04000', 'Coyoacán', 'Ciudad de México'),
  (@p_al + 12, 'Calle Allende', '177', 'Clavería', '02080', 'Azcapotzalco', 'Ciudad de México'),
  (@p_al + 15, 'Av. Río Churubusco', '856', 'Tlalpan Centro', '14000', 'Tlalpan', 'Ciudad de México'),
  (@p_al + 21, 'Calle Madero', '396', 'Clavería', '02080', 'Azcapotzalco', 'Ciudad de México'),
  (@p_al + 23, 'Av. Universidad', '286', 'Portales', '03300', 'Benito Juárez', 'Ciudad de México'),
  (@p_al + 24, 'Calle Morelos', '167', 'Coyoacán Centro', '04000', 'Coyoacán', 'Ciudad de México'),
  (@p_al + 25, 'Calzada de Tlalpan', '673', 'Lindavista', '07300', 'Gustavo A. Madero', 'Ciudad de México'),
  (@p_al + 29, 'Calle Hidalgo', '206', 'Del Valle', '03100', 'Benito Juárez', 'Ciudad de México'),
  (@p_al + 34, 'Calle Hidalgo', NULL, 'Escandón', '11800', 'Miguel Hidalgo', 'Ciudad de México'),
  (@p_al + 35, 'Calle Juárez', NULL, 'Roma Norte', '06700', 'Cuauhtémoc', 'Ciudad de México'),
  (@p_al + 38, 'Av. Revolución', '518', 'Agrícola Oriental', '08500', 'Iztacalco', 'Ciudad de México');
INSERT INTO datos_academicos (persona_id, escuela, nivel) VALUES
  (@p_st, 'Escuela Superior de Educación Física', 'Licenciatura'),
  (@p_st + 1, 'Universidad del Deporte', 'Licenciatura'),
  (@p_st + 2, 'Centro Deportivo Nacional', 'Licenciatura'),
  (@p_st + 3, 'Universidad del Deporte', 'Licenciatura'),
  (@p_al, NULL, 'Preparatoria'),
  (@p_al + 1, 'CCH Sur', 'Preparatoria'),
  (@p_al + 2, 'CCH Sur', 'Preparatoria'),
  (@p_al + 3, 'Preparatoria Oficial No. 5', 'Preparatoria'),
  (@p_al + 4, 'Secundaria Diurna 45', 'Secundaria'),
  (@p_al + 5, 'Secundaria Técnica 12', 'Secundaria'),
  (@p_al + 8, 'IPN ESIME', 'Licenciatura'),
  (@p_al + 11, 'Instituto Cumbres', 'Secundaria'),
  (@p_al + 12, 'UNAM Facultad de Ingeniería', 'Licenciatura'),
  (@p_al + 13, 'Secundaria Diurna 45', 'Secundaria'),
  (@p_al + 14, NULL, 'Primaria'),
  (@p_al + 16, 'Colegio Americano de Coyoacán', 'Primaria'),
  (@p_al + 17, 'Secundaria Técnica 12', 'Secundaria'),
  (@p_al + 18, 'Colegio Americano de Coyoacán', 'Primaria'),
  (@p_al + 19, 'Preparatoria Oficial No. 5', 'Preparatoria'),
  (@p_al + 20, 'Colegio Americano de Coyoacán', 'Primaria'),
  (@p_al + 22, 'Colegio Americano de Coyoacán', 'Primaria'),
  (@p_al + 24, 'IPN ESIME', 'Licenciatura'),
  (@p_al + 26, 'Secundaria Diurna 45', 'Secundaria'),
  (@p_al + 27, 'Colegio Americano de Coyoacán', 'Primaria'),
  (@p_al + 28, NULL, 'Preparatoria'),
  (@p_al + 30, 'Preparatoria Oficial No. 5', 'Preparatoria'),
  (@p_al + 31, 'Secundaria Técnica 12', 'Secundaria'),
  (@p_al + 32, 'Preparatoria Oficial No. 5', 'Preparatoria'),
  (@p_al + 33, 'Preparatoria Oficial No. 5', 'Preparatoria'),
  (@p_al + 36, 'CCH Sur', 'Preparatoria'),
  (@p_al + 37, 'Secundaria Técnica 12', 'Secundaria'),
  (@p_al + 39, 'Primaria Miguel Hidalgo', 'Primaria');

-- ======================================================================
-- 7. USUARIOS, ROLES Y SESIONES
-- ======================================================================
INSERT INTO usuarios (persona_id, email, password_hash, debe_cambiar_password, activo, intentos_fallidos, bloqueado_hasta) VALUES
  (@p_st, 'ivan.cardenas@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 1, 'marisol.vega@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 2, 'ruben.ibarra@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 3, 'alicia.zamora@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 1, 1, 0, NULL),
  (@p_st + 4, 'patricia.montoya@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 5, 'gerardo.lozano@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 6, 'brenda.avila@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 7, 'omar.trevixo@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 8, 'itzel.cabrera@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_st + 9, 'hugo.barrera@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 0, 0, NULL),
  (@p_st + 10, 'fabiola.nava@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 5, NOW() + INTERVAL 12 MINUTE),
  (@p_st + 11, 'tableta-norte@sim.dojoos.mx', CONCAT('$2y$10$', SUBSTRING(SHA2('sim-sin-contrasena-TNOR', 256), 1, 53)), 0, 1, 0, NULL),
  (@p_st + 12, 'tableta-poniente@sim.dojoos.mx', CONCAT('$2y$10$', SUBSTRING(SHA2('sim-sin-contrasena-TPON', 256), 1, 53)), 0, 1, 0, NULL),
  (@p_st + 14, 'tableta-centro@sim.dojoos.mx', CONCAT('$2y$10$', SUBSTRING(SHA2('sim-sin-contrasena-TCE1', 256), 1, 53)), 0, 1, 0, NULL),
  (@p_st + 15, 'tableta-gimnasio@sim.dojoos.mx', CONCAT('$2y$10$', SUBSTRING(SHA2('sim-sin-contrasena-TNO2', 256), 1, 53)), 0, 0, 0, NULL),
  (@p_st + 13, 'tableta.sur@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_re, 'alondra.lopez@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_re + 1, 'diana.garcia@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_re + 2, 'maria.rodriguez@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL),
  (@p_re + 3, 'paulina.pexa@sim.dojoos.mx', CONCAT('$2y$10$', SUBSTRING(SHA2('sim-sin-contrasena-R11', 256), 1, 53)), 0, 1, 0, NULL),
  (@p_al + 8, 'luis.reyes@sim.dojoos.mx', CONCAT('$2y$10$', SUBSTRING(SHA2('sim-sin-contrasena-A8', 256), 1, 53)), 0, 1, 0, NULL),
  (@p_al + 9, 'santiago.cruz@sim.dojoos.mx', CONCAT('$2y$10$', SUBSTRING(SHA2('sim-sin-contrasena-A9', 256), 1, 53)), 0, 1, 0, NULL),
  (@p_al + 10, 'diana.flores@sim.dojoos.mx', '$2y$10$IKLlkoO0VtYbYtsUYPd.KOGsCOygwlWhgdY91MH12K83XGa5gfMKq', 0, 1, 0, NULL);
SET @usr0 = LAST_INSERT_ID();
INSERT INTO usuario_roles (usuario_id, rol_id, sucursal_id, activo) VALUES
  (@usr0, @r_instr, @s_cent, 1),
  (@usr0, @r_instr, @s_nort, 1),
  (@usr0 + 1, @r_instr, @s_cent, 1),
  (@usr0 + 1, @r_instr, @s_nort, 1),
  (@usr0 + 1, @r_instr, @s_sure, 1),
  (@usr0 + 2, @r_instr, @s_cent, 1),
  (@usr0 + 2, @r_instr, @s_poni, 1),
  (@usr0 + 2, @r_instr, @s_sure, 1),
  (@usr0 + 3, @r_instr, @s_cent, 1),
  (@usr0 + 3, @r_instr, @s_poni, 1),
  (@usr0 + 3, @r_instr, @s_sure, 1),
  (@usr0 + 3, @r_instr, @s_orie, 0),
  (@usr0 + 1, @r_recep, @s_nort, 1),
  (@usr0 + 4, @r_admin, @s_poni, 1),
  (@usr0 + 5, @r_admin, @s_sure, 1),
  (@usr0 + 6, @r_recep, @s_cent, 1),
  (@usr0 + 7, @r_recep, @s_nort, 1),
  (@usr0 + 8, @r_recep, @s_poni, 1),
  (@usr0 + 9, @r_recep, @s_sure, 1),
  (@usr0 + 10, @r_recep, @s_nort, 1),
  (@usr0 + 11, @r_tabl, @s_nort, 1),
  (@usr0 + 12, @r_tabl, @s_poni, 1),
  (@usr0 + 15, @r_tabl, @s_sure, 1),
  (@usr0 + 13, @r_tabl, @s_cent, 1),
  (@usr0 + 14, @r_tabl, @s_nort, 0),
  (@usr0 + 16, @r_resp, @s_cent, 1),
  (@usr0 + 17, @r_resp, @s_cent, 1),
  (@usr0 + 18, @r_resp, @s_nort, 1),
  (@usr0 + 19, @r_resp, @s_nort, 1),
  (@usr0 + 20, @r_alum, @s_cent, 1),
  (@usr0 + 21, @r_alum, @s_cent, 1),
  (@usr0 + 22, @r_alum, @s_cent, 1);
SET @ur0 = LAST_INSERT_ID();
INSERT INTO sesiones (usuario_id, usuario_rol_id, token_hash, ip, dispositivo, creada, ultima_actividad, revocada) VALUES
  (@usr0 + 6, @ur0 + 15, SHA2('sim-token-1', 256), '192.168.1.20', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36', NOW() - INTERVAL 35 MINUTE, NOW() - INTERVAL 5 MINUTE, NULL),
  (@usr0 + 7, @ur0 + 16, SHA2('sim-token-2', 256), '192.168.1.27', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36 Edg/131.0.0.0', NOW() - INTERVAL 70 MINUTE, NOW() - INTERVAL 40 MINUTE, NULL),
  (@usr0, @ur0, SHA2('sim-token-3', 256), '192.168.1.34', 'Mozilla/5.0 (Linux; Android 14; SM-A546E) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36', NOW() - INTERVAL 160 MINUTE, NOW() - INTERVAL 130 MINUTE, NOW() - INTERVAL 120 MINUTE),
  (@usr0 + 4, @ur0 + 13, SHA2('sim-token-4', 256), '192.168.1.41', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:133.0) Gecko/20100101 Firefox/133.0', NOW() - INTERVAL 1530 MINUTE, NOW() - INTERVAL 1500 MINUTE, NOW() - INTERVAL 1400 MINUTE),
  (@usr0 + 5, @ur0 + 14, SHA2('sim-token-5', 256), '192.168.1.48', 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15', NOW() - INTERVAL 3030 MINUTE, NOW() - INTERVAL 3000 MINUTE, NOW() - INTERVAL 2990 MINUTE),
  (@usr0 + 11, @ur0 + 20, SHA2('sim-token-6', 256), '192.168.1.55', 'Mozilla/5.0 (Linux; Android 13; SM-X200) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36', NOW() - INTERVAL 45 MINUTE, NOW() - INTERVAL 15 MINUTE, NULL),
  (@usr0 + 1, NULL, SHA2('sim-token-7', 256), '192.168.1.62', NULL, NOW() - INTERVAL 6030 MINUTE, NOW() - INTERVAL 6000 MINUTE, NOW() - INTERVAL 5990 MINUTE),
  (@usr0 + 2, @ur0 + 6, SHA2('sim-token-8', 256), '192.168.1.69', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36', NOW() - INTERVAL 830 MINUTE, NOW() - INTERVAL 800 MINUTE, NOW() - INTERVAL 790 MINUTE),
  (@usr0 + 13, @ur0 + 23, SHA2('sim-token-9', 256), '192.168.1.76', 'Mozilla/5.0 (Linux; Android 13; SM-X200) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36', NOW() - INTERVAL 32 MINUTE, NOW() - INTERVAL 2 MINUTE, NULL),
  (@usr0 + 12, @ur0 + 21, SHA2('sim-token-10', 256), '192.168.1.83', 'Mozilla/5.0 (Linux; Android 13; SM-X200) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36', NOW() - INTERVAL 3630 MINUTE, NOW() - INTERVAL 3600 MINUTE, NULL),
  (@usr0 + 14, @ur0 + 24, SHA2('sim-token-11', 256), '192.168.1.90', 'Mozilla/5.0 (Linux; Android 13; SM-X200) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36', NOW() - INTERVAL 20030 MINUTE, NOW() - INTERVAL 20000 MINUTE, NOW() - INTERVAL 19990 MINUTE),
  (@usr0 + 16, NULL, SHA2('sim-token-12', 256), '192.168.1.97', 'Mozilla/5.0 (Linux; Android 14; SM-A546E) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36', NOW() - INTERVAL 90 MINUTE, NOW() - INTERVAL 60 MINUTE, NULL),
  (@usr0 + 17, NULL, SHA2('sim-token-13', 256), '192.168.1.104', 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1', NOW() - INTERVAL 330 MINUTE, NOW() - INTERVAL 300 MINUTE, NULL),
  (@usr0 + 18, NULL, SHA2('sim-token-14', 256), '192.168.1.111', 'Mozilla/5.0 (Linux; Android 14; SM-A546E) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36', NOW() - INTERVAL 2930 MINUTE, NOW() - INTERVAL 2900 MINUTE, NOW() - INTERVAL 2800 MINUTE),
  (@usr0 + 22, NULL, SHA2('sim-token-15', 256), '192.168.1.118', 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1', NOW() - INTERVAL 120 MINUTE, NOW() - INTERVAL 90 MINUTE, NULL),
  (@u_admin, NULL, SHA2('sim-token-16', 256), '192.168.1.125', 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15', NOW() - INTERVAL 50 MINUTE, NOW() - INTERVAL 20 MINUTE, NULL),
  (@u_laura, NULL, SHA2('sim-token-17', 256), '192.168.1.132', NULL, NOW() - INTERVAL 12030 MINUTE, NOW() - INTERVAL 12000 MINUTE, NOW() - INTERVAL 11990 MINUTE);

-- ======================================================================
-- 7b. APP MOVIL: ACTIVACIONES, PREFERENCIAS, TABLETAS (DISPOSITIVOS) Y NOTIFICACIONES PUSH
-- ======================================================================
INSERT INTO activaciones (usuario_id, codigo_hash, expira, usada, intentos, creada_por, creada) VALUES
  (@usr0 + 16, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 480 HOUR) + INTERVAL 72 HOUR, NOW() - INTERVAL 456 HOUR, 1, @usr0 + 6, NOW() - INTERVAL 480 HOUR),
  (@usr0 + 17, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 288 HOUR) + INTERVAL 72 HOUR, NOW() - INTERVAL 264 HOUR, 0, @usr0 + 6, NOW() - INTERVAL 288 HOUR),
  (@usr0 + 18, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 720 HOUR) + INTERVAL 72 HOUR, NOW() - INTERVAL 696 HOUR, 0, @usr0 + 7, NOW() - INTERVAL 720 HOUR),
  (@usr0 + 18, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 20 HOUR) + INTERVAL 72 HOUR, NULL, 2, @usr0 + 7, NOW() - INTERVAL 20 HOUR),
  (@usr0 + 19, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 216 HOUR) + INTERVAL 72 HOUR, NULL, 0, @usr0 + 7, NOW() - INTERVAL 216 HOUR),
  (@usr0 + 20, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 24 HOUR) + INTERVAL 72 HOUR, NULL, 0, @usr0 + 6, NOW() - INTERVAL 24 HOUR),
  (@usr0 + 21, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 30 HOUR) + INTERVAL 72 HOUR, NULL, 5, @usr0 + 6, NOW() - INTERVAL 30 HOUR),
  (@usr0 + 22, '$2y$10$D517M7yuMO0jNchNxIGJbuF1QuD1UFF3LDPTUIKrB.6CNwF96wDiG', (NOW() - INTERVAL 144 HOUR) + INTERVAL 72 HOUR, NOW() - INTERVAL 120 HOUR, 0, @usr0 + 6, NOW() - INTERVAL 144 HOUR);
INSERT INTO usuario_preferencias (usuario_id, idioma, tema, letra, actualizado) VALUES
  (@u_admin, 'es-MX', 'oscuro', 'normal', NOW() - INTERVAL 57600 MINUTE),
  (@u_laura, NULL, 'claro', 'grande', NOW() - INTERVAL 17280 MINUTE),
  (@usr0, 'en-US', 'sistema', 'normal', NOW() - INTERVAL 12960 MINUTE),
  (@usr0 + 6, NULL, 'sistema', 'muy_grande', NOW() - INTERVAL 4320 MINUTE),
  (@usr0 + 4, 'es-MX', 'claro', 'normal', NOW() - INTERVAL 43200 MINUTE),
  (@usr0 + 5, NULL, 'oscuro', 'grande', NOW() - INTERVAL 30240 MINUTE),
  (@usr0 + 16, NULL, 'oscuro', 'muy_grande', NOW() - INTERVAL 5760 MINUTE),
  (@usr0 + 17, 'es-MX', 'sistema', 'grande', NOW() - INTERVAL 2880 MINUTE),
  (@usr0 + 22, 'en-US', 'oscuro', 'normal', NOW() - INTERVAL 1440 MINUTE);
INSERT INTO dispositivos (nombre, sucursal_id, usuario_id, activo, creado, creado_por) VALUES
  ('Entrada Centro', @s_cent, @usr0 + 13, 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:00:00'), @u_admin),
  ('Entrada Norte', @s_nort, @usr0 + 11, 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 120 DAY), '09:00:00'), @u_laura),
  ('Recepción Poniente', @s_poni, @usr0 + 12, 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 75 DAY), '09:00:00'), @usr0 + 4),
  ('Gimnasio Norte (retirada)', @s_nort, @usr0 + 14, 0, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '09:00:00'), @u_laura);
SET @disp0 = LAST_INSERT_ID();
INSERT INTO dispositivo_vinculos (codigo, clave_hash, ip, creado, expira, dispositivo_id, entregado) VALUES
  ('482051', SHA2('sim-clave-tableta-1', 256), '192.168.1.40', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '08:55:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '08:55:00') + INTERVAL 10 MINUTE, @disp0, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:00:30')),
  ('715204', SHA2('sim-clave-tableta-2', 256), '192.168.1.41', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 120 DAY), '10:20:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 120 DAY), '10:20:00') + INTERVAL 10 MINUTE, @disp0 + 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 120 DAY), '10:22:10')),
  ('390816', SHA2('sim-clave-tableta-3', 256), '192.168.2.15', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 75 DAY), '16:40:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 75 DAY), '16:40:00') + INTERVAL 10 MINUTE, @disp0 + 2, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 75 DAY), '16:41:00')),
  ('264957', SHA2('sim-clave-tableta-4', 256), '192.168.1.43', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '12:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '12:00:00') + INTERVAL 10 MINUTE, @disp0 + 3, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '12:03:00')),
  ('908123', SHA2('sim-clave-tableta-5', 256), '192.168.1.44', NOW() - INTERVAL 3 HOUR, NOW() - INTERVAL 3 HOUR + INTERVAL 10 MINUTE, NULL, NULL),
  ('557310', SHA2('sim-clave-tableta-6', 256), '192.168.1.45', NOW() - INTERVAL 2 MINUTE, NOW() - INTERVAL 2 MINUTE + INTERVAL 10 MINUTE, NULL, NULL),
  ('631472', SHA2('sim-clave-tableta-7', 256), '192.168.1.46', NOW() - INTERVAL 1 MINUTE, NOW() - INTERVAL 1 MINUTE + INTERVAL 10 MINUTE, @disp0, NULL);
INSERT INTO push_suscripciones (usuario_id, endpoint, endpoint_hash, p256dh, auth, dispositivo, creada, ultima_ok, fallos) VALUES
  (@usr0 + 16, 'https://fcm.googleapis.com/fcm/send/sim-01-ffcebdfb589851e6aae19de0b39e858c', SHA2('https://fcm.googleapis.com/fcm/send/sim-01-ffcebdfb589851e6aae19de0b39e858c', 256), 'BCqWuu-fmGsgwvflFU3uFM_XfUCPWjW6mwPQ5LMDzWnQsxWLGzgoi2D0FlwRl4Wi45VYX2mBudTbuSsGuHmz9yg', 'f3s9sfmSvvTuCK2ypdy6OQ', 'Chrome · Android', NOW() - INTERVAL 20 DAY, NOW() - INTERVAL 2 HOUR, 0),
  (@usr0 + 16, 'https://fcm.googleapis.com/fcm/send/sim-02-0f49726b2fdd532c9b7a24637d3ba588', SHA2('https://fcm.googleapis.com/fcm/send/sim-02-0f49726b2fdd532c9b7a24637d3ba588', 256), 'BHl0gJdTn-O7CHffoLKnq0-gY-ycLoyGbMut9HcQagL7sBtrg3djfw9NpeGVcZp-SYq27E9m3R5FNgPLMJmiOdc', 'HGhc5o1dtJRhSJaF9J-OsQ', 'Chrome · Windows', NOW() - INTERVAL 15 DAY, NOW() - INTERVAL 40 HOUR, 1),
  (@usr0 + 17, 'https://fcm.googleapis.com/fcm/send/sim-03-fe7e0601c59358e6b11395021d9fe8e2', SHA2('https://fcm.googleapis.com/fcm/send/sim-03-fe7e0601c59358e6b11395021d9fe8e2', 256), 'BMcUNNOivveVEdMX81lJcekoUYl7mqOecmrEoSoYyAFL1fVjEs0Kd_4LrXAjVc8_HcSOVL31JEbclOKRVmSjQmw', 'SKqbdzAUC6cl83olNvtHOg', 'Safari · iPhone', NOW() - INTERVAL 12 DAY, NOW() - INTERVAL 5 HOUR, 0),
  (@usr0 + 18, 'https://fcm.googleapis.com/fcm/send/sim-04-1490f604d3785e168670fff281b90db3', SHA2('https://fcm.googleapis.com/fcm/send/sim-04-1490f604d3785e168670fff281b90db3', 256), 'BIyisw-BVJV4y2nsGb-x7ehdqLDn-ro2S1BSZujy3Vq2mVdPjFcxTPquTXlaPcAs1peKx7kd6C4y9uFDaD4zKGs', 'BdaAVDs_BcKDcbklwxO-0w', 'Chrome · Android', NOW() - INTERVAL 40 DAY, NOW() - INTERVAL 700 HOUR, 20),
  (@usr0 + 22, 'https://fcm.googleapis.com/fcm/send/sim-05-45960ec7e81d5f25bc5d6079ab8d2c9d', SHA2('https://fcm.googleapis.com/fcm/send/sim-05-45960ec7e81d5f25bc5d6079ab8d2c9d', 256), 'BHTE5lGhFcy2ibwjstJv3gzw6W6myi5QNiSA2bqT8puKFhze8jja8vp2P1z-FkR0h4dJeFaIrPek8rRHOnlNTpg', 'YOkOSGkkh_Kmm0Pvyl5_NQ', 'Safari · iPhone', NOW() - INTERVAL 6 DAY, NOW() - INTERVAL 1 HOUR, 3),
  (@usr0 + 17, 'https://fcm.googleapis.com/fcm/send/sim-06-5b8b83430faf5ce4bdb4766e46bea804', SHA2('https://fcm.googleapis.com/fcm/send/sim-06-5b8b83430faf5ce4bdb4766e46bea804', 256), 'BL7VhdADSWHp1Pep4CZpzkWXxI9drABsEI-jPR9LgLINd5M0Qza4A73O8SJUwI6V_c4nMj7AUDVp5l7yu4PwTk0', 'N4i6lwP76SHt6tkACaC_tQ', 'Chrome · Android', NOW() - INTERVAL 3 DAY, NULL, 0);

-- ======================================================================
-- 8. HORARIOS
-- ======================================================================
INSERT INTO horarios (sucursal_id, disciplina_id, instructor_id, dia_semana, hora_inicio, hora_fin, cupo, nivel, grado_desde_id, grado_hasta_id, activo) VALUES
  (@s_cent, @d_kar, @ins0, 2, '17:30:00', '18:30:00', 15, 'Infantil', (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 3), 1),
  (@s_cent, @d_kar, @ins0, 2, '19:00:00', '20:30:00', 20, 'Juvenil y adultos', (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 4), (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 8), 1),
  (@s_cent, @d_box, @ins0 + 1, 4, '19:00:00', '20:00:00', 12, 'Principiantes', (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 2), 1),
  (@s_cent, @d_jj, @ins0 + 2, 6, '10:00:00', '11:30:00', 14, 'Todos los niveles', NULL, NULL, 1),
  (@s_cent, @d_jud, @ins0 + 3, 3, '17:00:00', '18:00:00', 10, 'Infantil', (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 4), 1),
  (@s_cent, @d_tkd, @i_laura, 5, '18:00:00', '19:00:00', 8, 'Poomsae y técnica', NULL, NULL, 1),
  (@s_cent, @d_tkd, @i_laura, 6, '09:00:00', '10:00:00', NULL, 'Sábado infantil', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), 1),
  (@s_nort, @d_tkd, @ins0, 1, '18:00:00', '19:00:00', 12, 'Infantil y juvenil', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 8), 1),
  (@s_nort, @d_tkd, @ins0, 3, '18:00:00', '19:00:00', 12, 'Intermedios y avanzados', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 13), 1),
  (@s_nort, @d_kar, @ins0 + 1, 2, '18:00:00', '19:00:00', 12, 'Todos los niveles', NULL, NULL, 1),
  (@s_nort, @d_kar, @ins0 + 1, 4, '18:00:00', '19:00:00', 12, 'Todos los niveles (suspendida)', NULL, NULL, 0),
  (@s_nort, @d_box, @ins0 + 1, 5, '19:00:00', '20:00:00', 10, 'Principiantes y amateur', NULL, NULL, 1),
  (@s_poni, @d_tkd, @ins0 + 2, 2, '17:00:00', '18:00:00', 10, 'Infantil', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), 1),
  (@s_poni, @d_tkd, @ins0 + 2, 4, '17:00:00', '18:00:00', 10, 'Juvenil y adultos', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 4), (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 13), 1),
  (@s_poni, @d_kar, @ins0 + 3, 1, '19:00:00', '20:00:00', 10, 'Todos los niveles', NULL, NULL, 1),
  (@s_poni, @d_jud, @ins0 + 3, 6, '11:00:00', '12:00:00', 8, 'Infantil y juvenil', NULL, NULL, 1),
  (@s_sure, @d_tkd, @ins0 + 2, 1, '17:00:00', '18:00:00', 12, 'Infantil', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), 1),
  (@s_sure, @d_tkd, @ins0 + 2, 3, '17:00:00', '18:00:00', 12, 'Juvenil y adultos', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 13), 1),
  (@s_sure, @d_kar, @ins0 + 3, 2, '17:00:00', '18:00:00', 12, 'Todos los niveles', NULL, NULL, 1),
  (@s_sure, @d_box, @ins0 + 1, 6, '11:00:00', '12:00:00', 10, 'Principiantes', NULL, NULL, 1),
  (@s_sure, @d_jud, @ins0 + 3, 5, '17:00:00', '18:00:00', 10, 'Infantil', (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 4), 1),
  (@s_orie, @d_mt, @ins0 + 1, 1, '19:00:00', '20:00:00', 15, 'Apertura (sucursal inactiva)', (SELECT id FROM grados WHERE disciplina_id = @d_mt AND orden = 1), (SELECT id FROM grados WHERE disciplina_id = @d_mt AND orden = 2), 0);
SET @hor0 = LAST_INSERT_ID();
SET @h_tkd_lun1 = (SELECT id FROM horarios WHERE sucursal_id = @s_cent AND disciplina_id = @d_tkd AND instructor_id = @i_laura AND dia_semana = 1 AND hora_inicio = '17:00:00' ORDER BY id LIMIT 1);
SET @h_tkd_lun2 = (SELECT id FROM horarios WHERE sucursal_id = @s_cent AND disciplina_id = @d_tkd AND instructor_id = @i_laura AND dia_semana = 1 AND hora_inicio = '18:00:00' ORDER BY id LIMIT 1);
SET @h_tkd_mie  = (SELECT id FROM horarios WHERE sucursal_id = @s_cent AND disciplina_id = @d_tkd AND instructor_id = @i_laura AND dia_semana = 3 AND hora_inicio = '19:00:00' ORDER BY id LIMIT 1);

-- ======================================================================
-- 9. PARAMETROS CON HISTORIAL
-- ======================================================================
INSERT INTO parametro_valores (parametro_id, sucursal_id, disciplina_id, grado_id, valor, vigente_desde, vigente_hasta, modificado_por) VALUES
  ((SELECT id FROM parametros WHERE clave = 'minutos_retardo'), @s_nort, NULL, NULL, '15', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 120 DAY), '09:00:00'), NULL, @u_laura),
  ((SELECT id FROM parametros WHERE clave = 'minutos_retardo'), NULL, NULL, NULL, '20', '2025-01-01 00:00:00', '2026-01-01 00:00:00', @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'meses_minimos_grado'), NULL, @d_tkd, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 11), '12', '2026-01-01 00:00:00', NULL, @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'meses_minimos_grado'), NULL, @d_tkd, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 12), '12', '2026-01-01 00:00:00', NULL, @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'meses_minimos_grado'), NULL, @d_kar, NULL, '4', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '10:00:00'), NULL, @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'dias_tolerancia_pago'), @s_poni, NULL, NULL, '3', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '10:30:00'), NULL, @usr0 + 4),
  ((SELECT id FROM parametros WHERE clave = 'dias_anticipacion_examen'), @s_sure, @d_tkd, NULL, '7', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 60 DAY), '12:00:00'), NULL, @usr0 + 5),
  ((SELECT id FROM parametros WHERE clave = 'asistencia_minima_examen'), NULL, NULL, NULL, '70', '2025-01-01 00:00:00', '2026-01-01 00:00:00', @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'visitas_por_mes'), @s_cent, NULL, NULL, '4', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 60 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 10 DAY), '09:00:00'), @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'intentos_login'), @s_sure, NULL, NULL, '3', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 45 DAY), '16:00:00'), NULL, @usr0 + 5),
  ((SELECT id FROM parametros WHERE clave = 'factor_recargo_tardio'), NULL, NULL, NULL, '1.00', '2026-01-01 00:00:00', NULL, @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'tolerancia_visita_minutos'), NULL, NULL, NULL, '15', '2026-01-01 00:00:00', NULL, @u_admin),
  ((SELECT id FROM parametros WHERE clave = 'mensaje_bienvenida'), NULL, NULL, NULL, 'Bienvenido al dojo: respeto, disciplina y constancia.', '2026-01-01 00:00:00', NULL, @u_admin);
SET @pv0 = LAST_INSERT_ID();

-- ======================================================================
-- 10. RESPONSABLES DE PAGO, ALUMNOS Y SU RELACION
-- ======================================================================
INSERT INTO responsables_pago (persona_id) VALUES
  (@p_al + 6),
  (@p_al + 7),
  (@p_re),
  (@p_re + 1),
  (@p_al + 8),
  (@p_al + 9),
  (@p_al + 10),
  (@p_al + 11),
  (@p_al + 12),
  (@p_al + 15),
  (@p_re + 2),
  (@p_re + 3),
  (@p_re + 4),
  (@p_al + 21),
  (@p_al + 23),
  (@p_al + 24),
  (@p_re + 5),
  (@p_re + 6),
  (@p_re + 7),
  (@p_al + 25),
  (@p_al + 29),
  (@p_re + 8),
  (@p_re + 9),
  (@p_re + 10),
  (@p_al + 34),
  (@p_al + 35),
  (@p_re + 11),
  (@p_al + 38),
  (@p_re + 12),
  (@p_re + 13),
  (@p_re + 14);
SET @res0 = LAST_INSERT_ID();
SET @m_cent = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_cent AND tipo = 'matricula' AND anio = @anio), 0);
SET @r_cent = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_cent AND tipo = 'recibo' AND anio = @anio), 0);
SET @m_nort = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_nort AND tipo = 'matricula' AND anio = @anio), 0);
SET @r_nort = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_nort AND tipo = 'recibo' AND anio = @anio), 0);
SET @m_poni = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_poni AND tipo = 'matricula' AND anio = @anio), 0);
SET @r_poni = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_poni AND tipo = 'recibo' AND anio = @anio), 0);
SET @m_sure = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_sure AND tipo = 'matricula' AND anio = @anio), 0);
SET @r_sure = COALESCE((SELECT ultimo FROM folios WHERE sucursal_id = @s_sure AND tipo = 'recibo' AND anio = @anio), 0);
INSERT INTO alumnos (matricula, persona_id, sucursal_id, fecha_alta, estado, codigo_qr) VALUES
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 1, 4, '0')), @p_al, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), 'activo', MD5('sim-qr-000')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 2, 4, '0')), @p_al + 1, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), 'activo', MD5('sim-qr-001')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 3, 4, '0')), @p_al + 2, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), 'activo', MD5('sim-qr-002')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 4, 4, '0')), @p_al + 3, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), 'activo', MD5('sim-qr-003')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 5, 4, '0')), @p_al + 4, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), 'activo', MD5('sim-qr-004')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 6, 4, '0')), @p_al + 5, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), 'activo', MD5('sim-qr-005')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 7, 4, '0')), @p_al + 6, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), 'activo', MD5('sim-qr-006')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 8, 4, '0')), @p_al + 7, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), 'activo', MD5('sim-qr-007')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 9, 4, '0')), @p_al + 8, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 10 MONTH), INTERVAL 16 DAY), 'activo', MD5('sim-qr-008')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 10, 4, '0')), @p_al + 9, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), 'activo', MD5('sim-qr-009')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 11, 4, '0')), @p_al + 10, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), 'activo', MD5('sim-qr-010')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 12, 4, '0')), @p_al + 11, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 13 DAY), 'activo', MD5('sim-qr-011')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 13, 4, '0')), @p_al + 12, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 14 DAY), 'activo', MD5('sim-qr-012')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 14, 4, '0')), @p_al + 13, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), 'baja', MD5('sim-qr-013')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 15, 4, '0')), @p_al + 14, @s_cent, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), 'suspendido', MD5('sim-qr-014')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 1, 4, '0')), @p_al + 15, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), 'activo', MD5('sim-qr-015')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 2, 4, '0')), @p_al + 16, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), 'activo', MD5('sim-qr-016')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 3, 4, '0')), @p_al + 17, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), 'baja', MD5('sim-qr-017')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 4, 4, '0')), @p_al + 18, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 4 DAY), 'activo', MD5('sim-qr-018')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 5, 4, '0')), @p_al + 19, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), 'activo', MD5('sim-qr-019')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 6, 4, '0')), @p_al + 20, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), 'suspendido', MD5('sim-qr-020')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 7, 4, '0')), @p_al + 21, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 11 MONTH), INTERVAL 24 DAY), 'activo', MD5('sim-qr-021')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 8, 4, '0')), @p_al + 22, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), 'activo', MD5('sim-qr-022')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 9, 4, '0')), @p_al + 23, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 4 DAY), 'activo', MD5('sim-qr-023')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 10, 4, '0')), @p_al + 24, @s_nort, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), 'activo', MD5('sim-qr-024')),
  (CONCAT('PONI-', @yy, '-', LPAD(@m_poni + 1, 4, '0')), @p_al + 25, @s_poni, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 5 DAY), 'activo', MD5('sim-qr-025')),
  (CONCAT('PONI-', @yy, '-', LPAD(@m_poni + 2, 4, '0')), @p_al + 26, @s_poni, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), 'suspendido', MD5('sim-qr-026')),
  (CONCAT('PONI-', @yy, '-', LPAD(@m_poni + 3, 4, '0')), @p_al + 27, @s_poni, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), 'activo', MD5('sim-qr-027')),
  (CONCAT('PONI-', @yy, '-', LPAD(@m_poni + 4, 4, '0')), @p_al + 28, @s_poni, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), 'baja', MD5('sim-qr-028')),
  (CONCAT('PONI-', @yy, '-', LPAD(@m_poni + 5, 4, '0')), @p_al + 29, @s_poni, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 5 DAY), 'activo', MD5('sim-qr-029')),
  (CONCAT('PONI-', @yy, '-', LPAD(@m_poni + 6, 4, '0')), @p_al + 30, @s_poni, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 10 DAY), 'activo', MD5('sim-qr-030')),
  (CONCAT('PONI-', @yy, '-', LPAD(@m_poni + 7, 4, '0')), @p_al + 31, @s_poni, DATE_SUB(@hoy, INTERVAL 33 DAY), 'activo', MD5('sim-qr-031')),
  (CONCAT('SURE-', @yy, '-', LPAD(@m_sure + 1, 4, '0')), @p_al + 32, @s_sure, DATE_SUB(@hoy, INTERVAL 33 DAY), 'activo', MD5('sim-qr-032')),
  (CONCAT('SURE-', @yy, '-', LPAD(@m_sure + 2, 4, '0')), @p_al + 33, @s_sure, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), 'activo', MD5('sim-qr-033')),
  (CONCAT('SURE-', @yy, '-', LPAD(@m_sure + 3, 4, '0')), @p_al + 34, @s_sure, DATE_SUB(@hoy, INTERVAL 41 DAY), 'activo', MD5('sim-qr-034')),
  (CONCAT('SURE-', @yy, '-', LPAD(@m_sure + 4, 4, '0')), @p_al + 35, @s_sure, DATE_SUB(@hoy, INTERVAL 41 DAY), 'activo', MD5('sim-qr-035')),
  (CONCAT('SURE-', @yy, '-', LPAD(@m_sure + 5, 4, '0')), @p_al + 36, @s_sure, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), 'activo', MD5('sim-qr-036')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 16, 4, '0')), @p_al + 37, @s_cent, DATE_SUB(@hoy, INTERVAL 2 DAY), 'activo', MD5('sim-qr-037')),
  (CONCAT('CENT-', @yy, '-', LPAD(@m_cent + 17, 4, '0')), @p_al + 38, @s_cent, DATE_SUB(@hoy, INTERVAL 5 DAY), 'activo', MD5('sim-qr-038')),
  (CONCAT('NORT-', @yy, '-', LPAD(@m_nort + 11, 4, '0')), @p_al + 39, @s_nort, DATE_SUB(@hoy, INTERVAL 9 DAY), 'activo', MD5('sim-qr-039'));
SET @alu0 = LAST_INSERT_ID();
INSERT INTO alumno_responsable (alumno_id, responsable_id, parentesco, vigente_desde, vigente_hasta) VALUES
  (@alu0 + 6, @res0, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0, @res0, 'padre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 1, @res0, 'padre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 7, @res0 + 1, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), NULL),
  (@alu0 + 2, @res0 + 1, 'padre', DATE_ADD(DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), INTERVAL 13 DAY), NULL),
  (@alu0 + 3, @res0 + 2, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), NULL),
  (@alu0 + 4, @res0 + 2, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), NULL),
  (@alu0 + 5, @res0 + 3, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), NULL),
  (@alu0 + 13, @res0 + 3, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), NULL),
  (@alu0 + 14, @res0 + 3, 'madre', DATE_ADD(DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), INTERVAL 13 DAY), NULL),
  (@alu0 + 8, @res0 + 4, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 10 MONTH), INTERVAL 16 DAY), NULL),
  (@alu0 + 9, @res0 + 5, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), NULL),
  (@alu0 + 10, @res0 + 6, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), NULL),
  (@alu0 + 11, @res0 + 7, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 13 DAY), NULL),
  (@alu0 + 12, @res0 + 8, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 14 DAY), NULL),
  (@alu0 + 15, @res0 + 9, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), NULL),
  (@alu0 + 16, @res0 + 9, 'padre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), NULL),
  (@alu0 + 17, @res0 + 9, 'padre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), NULL),
  (@alu0 + 18, @res0 + 10, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 4 DAY), NULL),
  (@alu0 + 19, @res0 + 11, 'abuela', DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), NULL),
  (@alu0 + 20, @res0 + 11, 'abuela', DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), NULL),
  (@alu0 + 22, @res0 + 12, 'abuela', DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), NULL),
  (@alu0 + 21, @res0 + 13, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 11 MONTH), INTERVAL 24 DAY), NULL),
  (@alu0 + 23, @res0 + 14, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 4 DAY), NULL),
  (@alu0 + 24, @res0 + 15, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), NULL),
  (@alu0 + 26, @res0 + 16, 'abuela', DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), NULL),
  (@alu0 + 27, @res0 + 16, 'abuela', DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), NULL),
  (@alu0 + 28, @res0 + 17, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), NULL),
  (@alu0 + 30, @res0 + 18, 'tutor legal', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 10 DAY), NULL),
  (@alu0 + 25, @res0 + 19, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 5 DAY), NULL),
  (@alu0 + 29, @res0 + 20, 'él mismo', DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 5 DAY), NULL),
  (@alu0 + 33, @res0 + 21, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), NULL),
  (@alu0 + 36, @res0 + 21, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), NULL),
  (@alu0 + 31, @res0 + 22, 'madre', DATE_SUB(@hoy, INTERVAL 33 DAY), NULL),
  (@alu0 + 32, @res0 + 23, 'madre', DATE_SUB(@hoy, INTERVAL 33 DAY), NULL),
  (@alu0 + 34, @res0 + 24, 'él mismo', DATE_SUB(@hoy, INTERVAL 41 DAY), NULL),
  (@alu0 + 35, @res0 + 25, 'él mismo', DATE_SUB(@hoy, INTERVAL 41 DAY), NULL),
  (@alu0 + 37, @res0 + 26, 'madre', DATE_SUB(@hoy, INTERVAL 2 DAY), NULL),
  (@alu0 + 38, @res0 + 27, 'él mismo', DATE_SUB(@hoy, INTERVAL 5 DAY), NULL),
  (@alu0 + 39, @res0 + 28, 'madre', DATE_SUB(@hoy, INTERVAL 9 DAY), NULL),
  (@alu0 + 2, @res0 + 29, 'padre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), DATE_ADD(DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), INTERVAL 12 DAY)),
  (@alu0 + 14, @res0 + 30, 'madre', DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), DATE_ADD(DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), INTERVAL 12 DAY));

-- ======================================================================
-- 11. INSCRIPCIONES Y GRADOS
-- ======================================================================
INSERT INTO inscripciones (alumno_id, horario_id, fecha_inicio, fecha_fin) VALUES
  (@alu0, @hor0 + 5, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 1, @hor0 + 6, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 1, @h_tkd_lun1, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 1, @hor0 + 5, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 2, @h_tkd_lun1, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), NULL),
  (@alu0 + 2, @hor0 + 5, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), NULL),
  (@alu0 + 2, @hor0, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), NULL),
  (@alu0 + 3, @h_tkd_lun2, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), NULL),
  (@alu0 + 3, @hor0 + 5, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), NULL),
  (@alu0 + 4, @h_tkd_mie, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), NULL),
  (@alu0 + 4, @hor0 + 5, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), NULL),
  (@alu0 + 5, @hor0 + 5, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), NULL),
  (@alu0 + 5, @hor0 + 6, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), NULL),
  (@alu0 + 6, @hor0 + 6, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 6, @hor0 + 5, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 7, @hor0 + 1, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), NULL),
  (@alu0 + 8, @hor0, DATE_ADD(DATE_SUB(@mes0, INTERVAL 10 MONTH), INTERVAL 16 DAY), NULL),
  (@alu0 + 9, @hor0 + 1, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), NULL),
  (@alu0 + 9, @hor0, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), NULL),
  (@alu0 + 10, @hor0 + 2, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), NULL),
  (@alu0 + 11, @hor0 + 3, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 13 DAY), NULL),
  (@alu0 + 12, @hor0 + 3, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 14 DAY), NULL),
  (@alu0 + 12, @hor0 + 4, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 14 DAY), NULL),
  (@alu0 + 13, @hor0 + 4, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), DATE_SUB(@hoy, INTERVAL 35 DAY)),
  (@alu0 + 14, @hor0 + 4, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), NULL),
  (@alu0 + 15, @hor0 + 8, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), NULL),
  (@alu0 + 16, @hor0 + 7, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), NULL),
  (@alu0 + 17, @hor0 + 8, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), DATE_SUB(@hoy, INTERVAL 35 DAY)),
  (@alu0 + 17, @hor0 + 7, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), DATE_SUB(@hoy, INTERVAL 35 DAY)),
  (@alu0 + 18, @hor0 + 7, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 4 DAY), NULL),
  (@alu0 + 19, @hor0 + 8, DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), NULL),
  (@alu0 + 20, @hor0 + 9, DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), NULL),
  (@alu0 + 21, @hor0 + 9, DATE_ADD(DATE_SUB(@mes0, INTERVAL 11 MONTH), INTERVAL 24 DAY), NULL),
  (@alu0 + 22, @hor0 + 9, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), NULL),
  (@alu0 + 23, @hor0 + 11, DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 4 DAY), NULL),
  (@alu0 + 24, @hor0 + 11, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), NULL),
  (@alu0 + 25, @hor0 + 13, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 5 DAY), NULL),
  (@alu0 + 25, @hor0 + 12, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 5 DAY), NULL),
  (@alu0 + 26, @hor0 + 12, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), NULL),
  (@alu0 + 27, @hor0 + 13, DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), NULL),
  (@alu0 + 28, @hor0 + 12, DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), DATE_SUB(@hoy, INTERVAL 35 DAY)),
  (@alu0 + 29, @hor0 + 14, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 5 DAY), NULL),
  (@alu0 + 30, @hor0 + 14, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 10 DAY), NULL),
  (@alu0 + 33, @hor0 + 17, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), NULL),
  (@alu0 + 33, @hor0 + 16, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), NULL),
  (@alu0 + 36, @hor0 + 20, DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), NULL),
  (@alu0 + 37, @h_tkd_lun1, DATE_SUB(@hoy, INTERVAL 2 DAY), NULL),
  (@alu0 + 37, @h_tkd_lun2, DATE_SUB(@hoy, INTERVAL 2 DAY), NULL),
  (@alu0 + 37, @hor0 + 5, DATE_SUB(@hoy, INTERVAL 2 DAY), NULL),
  (@alu0 + 38, @hor0, DATE_SUB(@hoy, INTERVAL 5 DAY), NULL),
  (@alu0 + 39, @hor0 + 8, DATE_SUB(@hoy, INTERVAL 9 DAY), NULL),
  (@alu0 + 1, @h_tkd_lun2, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), DATE_SUB(@hoy, INTERVAL 60 DAY)),
  (@alu0 + 16, @hor0 + 8, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), DATE_SUB(@hoy, INTERVAL 60 DAY));

-- ======================================================================
-- 12. PROMOCIONES, CONVENIOS Y DESCUENTOS
-- ======================================================================
INSERT INTO promociones (nombre, tipo, codigo, institucion, sucursal_id, vigente_desde, vigente_hasta, activa) VALUES
  ('Paquete diciembre: inscripción gratis y uniforme al 50%', 'paquete', 'SIM-DIC26', NULL, NULL, DATE_SUB(@hoy, INTERVAL 8 DAY), DATE_ADD(@hoy, INTERVAL 25 DAY), 1),
  ('Paquete inscripción gratis (octubre)', 'paquete', 'SIM-INSC0', NULL, @s_cent, DATE_SUB(@hoy, INTERVAL 80 DAY), DATE_SUB(@hoy, INTERVAL 50 DAY), 1),
  ('Convenio Prepa 5', 'convenio', NULL, 'Preparatoria Oficial No. 5 UNAM', NULL, '2026-01-01', NULL, 1),
  ('Convenio Colegio Americano', 'convenio', NULL, 'Colegio Americano de Coyoacán', @s_cent, '2026-01-01', DATE_ADD(@hoy, INTERVAL 120 DAY), 1),
  ('Descuento familiar', 'descuento', 'SIM-FAM', NULL, NULL, '2026-01-01', NULL, 1),
  ('Descuento tercer hermano', 'descuento', NULL, NULL, NULL, '2026-01-01', NULL, 1),
  ('Promoción de verano', 'paquete', 'SIM-VER26', NULL, NULL, '2026-06-01', '2026-08-31', 0),
  ('Convenio Acme Logística', 'convenio', NULL, 'Acme Logística S.A. de C.V.', @s_nort, '2026-03-01', NULL, 1);
SET @pro0 = LAST_INSERT_ID();
INSERT INTO promocion_conceptos (promocion_id, concepto_id, tipo, valor) VALUES
  (@pro0, @c_insc, 'porcentaje', 100.00),
  (@pro0, @c_uni, 'porcentaje', 50.00),
  (@pro0 + 1, @c_insc, 'porcentaje', 100.00),
  (@pro0 + 2, @c_mens, 'porcentaje', 15.00),
  (@pro0 + 2, @c_exam, 'monto', 100.00),
  (@pro0 + 3, @c_mens, 'monto', 100.00),
  (@pro0 + 4, @c_mens, 'porcentaje', 10.00),
  (@pro0 + 4, @c_play, 'monto', 50.00),
  (@pro0 + 5, @c_mens, 'monto', 150.00),
  (@pro0 + 6, @c_insc, 'porcentaje', 50.00),
  (@pro0 + 6, @c_play, 'porcentaje', 100.00),
  (@pro0 + 7, @c_insc, 'porcentaje', 50.00),
  (@pro0 + 7, @c_mens, 'porcentaje', 20.00);
INSERT INTO alumno_convenios (alumno_id, promocion_id, vigente_desde, vigente_hasta) VALUES
  (@alu0, @pro0 + 2, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 1, @pro0 + 2, DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), NULL),
  (@alu0 + 3, @pro0 + 3, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), NULL),
  (@alu0 + 4, @pro0 + 3, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), DATE_SUB(@hoy, INTERVAL 40 DAY)),
  (@alu0 + 15, @pro0 + 7, DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), NULL);

-- ======================================================================
-- 13. PAGOS Y DETALLES (cada pago con sus lineas; incluye rechazados, pendientes y reembolsados)
-- ======================================================================
INSERT INTO pagos (responsable_id, sucursal_id, folio, fecha, metodo, referencia_pasarela, codigo_respuesta, estado, registrado_por) VALUES
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 7, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 25 DAY)), '16:31:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 11, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 24 DAY)), '15:18:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 20, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 23 DAY)), '14:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 29, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 22 DAY)), '13:52:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 38, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 25 DAY)), '12:39:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 51, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 24 DAY)), '11:26:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 60, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 23 DAY)), '10:13:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 74, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 22 DAY)), '09:00:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 13, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 28 DAY)), '16:25:00'), 'transferencia', 'SPEI88164151', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 21, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 27 DAY)), '15:12:00'), 'transferencia', 'SPEI15329859', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 30, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 26 DAY)), '14:59:00'), 'transferencia', 'SPEI41507128', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 40, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 34 DAY)), '13:46:00'), 'transferencia', 'SPEI62065802', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 53, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 28 DAY)), '12:33:00'), 'transferencia', 'SPEI93474992', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 64, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 27 DAY)), '11:20:00'), 'transferencia', 'SPEI41843124', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 75, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 26 DAY)), '10:07:00'), 'transferencia', 'SPEI58291436', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 12, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY)), '17:32:00'), 'pasarela', '132000000206', 'aprobado', 'aprobado', NULL),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 22, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 29 DAY)), '16:19:00'), 'pasarela', '132000000205', 'aprobado', 'aprobado', NULL),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 31, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 28 DAY)), '15:06:00'), 'pasarela', 'PRUEBA-SIM-3', 'aprobado', 'aprobado', NULL),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 39, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 27 DAY)), '14:53:00'), 'pasarela', '132000000203', 'aprobado', 'aprobado', NULL),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 52, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 26 DAY)), '13:40:00'), 'pasarela', '132000000202', 'aprobado', 'aprobado', NULL),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 67, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 29 DAY)), '12:27:00'), 'pasarela', '132000000201', 'aprobado', 'aprobado', NULL),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 4, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 21 DAY)), '11:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 6, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 20 DAY)), '10:52:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 10, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 19 DAY)), '09:39:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 18, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 18 DAY)), '17:26:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 28, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 21 DAY)), '16:13:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 37, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 20 DAY)), '15:00:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 50, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 19 DAY)), '14:47:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 58, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 18 DAY)), '13:34:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 3, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 73, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 21 DAY)), '12:21:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 1, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 10 MONTH), INTERVAL 18 DAY)), '14:38:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 2, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 17 DAY)), '13:25:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 3, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 16 DAY)), '12:12:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 5, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 19 DAY)), '11:59:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 9, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 18 DAY)), '10:46:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 17, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 17 DAY)), '09:33:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 25, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 16 DAY)), '17:20:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 36, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 19 DAY)), '16:07:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 4, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 49, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 18 DAY)), '15:54:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 5, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 14, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 9 DAY)), '10:40:00'), 'pasarela', 'PRUEBA-SIM-7', 'aprobado', 'aprobado', NULL),
  (@res0 + 5, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 23, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 8 DAY)), '09:27:00'), 'pasarela', '132000000504', 'aprobado', 'aprobado', NULL),
  (@res0 + 5, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 33, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 16 DAY)), '17:14:00'), 'pasarela', '132000000503', 'aprobado', 'aprobado', NULL),
  (@res0 + 5, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 45, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 10 DAY)), '16:01:00'), 'pasarela', '132000000502', 'aprobado', 'aprobado', NULL),
  (@res0 + 5, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 54, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 9 DAY)), '15:48:00'), 'pasarela', 'PRUEBA-A5', 'aprobado', 'aprobado', NULL),
  (@res0 + 5, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 69, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 8 DAY)), '14:35:00'), 'pasarela', 'PRUEBA-A4', 'aprobado', 'aprobado', NULL),
  (@res0 + 6, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 19, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 18 DAY)), '11:47:00'), 'transferencia', 'SPEI66575472', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 6, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 27, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 17 DAY)), '10:34:00'), 'transferencia', 'SPEI99375299', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 6, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 34, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 16 DAY)), '09:21:00'), 'transferencia', 'SPEI70485391', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 6, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 47, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 15 DAY)), '17:08:00'), 'transferencia', 'SPEI30011724', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 6, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 72, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 17 DAY)), '15:42:00'), 'transferencia', 'SPEI81470866', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 7, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 8, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 14 DAY)), '13:07:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 7, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 15, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 13 DAY)), '12:54:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 7, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 26, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 16 DAY)), '11:41:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 7, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 32, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 15 DAY)), '10:28:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 7, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 46, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 14 DAY)), '09:15:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 7, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 56, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 13 DAY)), '17:02:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 7, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 71, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 16 DAY)), '16:49:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 8, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 16, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY)), '13:01:00'), 'transferencia', 'SPEI73415960', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 8, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 24, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 14 DAY)), '12:48:00'), 'transferencia', 'SPEI31972856', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 8, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 35, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 17 DAY)), '11:35:00'), 'transferencia', 'SPEI68570761', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 8, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 48, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 16 DAY)), '10:22:00'), 'transferencia', 'SPEI52634351', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 8, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 57, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 15 DAY)), '09:09:00'), 'transferencia', 'SPEI44479225', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 11, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 3 DAY)), '15:21:00'), 'pasarela', '132000000906', 'aprobado', 'aprobado', NULL),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 16, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 2 DAY)), '14:08:00'), 'pasarela', '132000000905', 'aprobado', 'aprobado', NULL),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 22, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 1 DAY)), '13:55:00'), 'pasarela', 'PRUEBA-SIM-15', 'aprobado', 'aprobado', NULL),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 31, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 9 DAY)), '12:42:00'), 'pasarela', '132000000903', 'aprobado', 'aprobado', NULL),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 34, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 3 DAY)), '11:29:00'), 'pasarela', '132000000902', 'aprobado', 'aprobado', NULL),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 45, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 2 DAY)), '10:16:00'), 'pasarela', '132000000901', 'aprobado', 'aprobado', NULL),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 53, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 1 DAY)), '09:03:00'), 'pasarela', '132000000900', 'aprobado', 'aprobado', NULL),
  (@res0 + 10, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 12, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 4 DAY)), '16:28:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 10, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 18, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY)), '15:15:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 10, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 24, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 6 DAY)), '14:02:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 10, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 28, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 5 DAY)), '13:49:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 3, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY)), '11:14:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 6, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 19 DAY)), '10:01:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 9, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 18 DAY)), '09:48:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 14, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 17 DAY)), '17:35:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 20, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 16 DAY)), '16:22:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 26, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 19 DAY)), '15:09:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 33, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 18 DAY)), '14:56:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 39, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 17 DAY)), '13:43:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 49, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 16 DAY)), '12:30:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 11, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 56, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 19 DAY)), '11:17:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 5, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY)), '11:08:00'), 'pasarela', '132000001208', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 8, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 6 DAY)), '10:55:00'), 'pasarela', '132000001207', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 13, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 5 DAY)), '09:42:00'), 'pasarela', '132000001206', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 17, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 4 DAY)), '17:29:00'), 'pasarela', 'PRUEBA-SIM-23', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 23, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 3 DAY)), '16:16:00'), 'pasarela', '132000001204', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 30, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 6 DAY)), '15:03:00'), 'pasarela', '132000001203', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 37, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 5 DAY)), '14:50:00'), 'pasarela', '132000001202', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 46, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 4 DAY)), '13:37:00'), 'pasarela', 'PRUEBA-SIM-27', 'aprobado', 'aprobado', NULL),
  (@res0 + 12, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 54, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 3 DAY)), '12:24:00'), 'pasarela', '132000001200', 'aprobado', 'aprobado', NULL),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 1, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 11 MONTH), INTERVAL 24 DAY)), '15:54:00'), 'transferencia', 'SPEI74520692', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 2, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 10 MONTH), INTERVAL 27 DAY)), '14:41:00'), 'transferencia', 'SPEI41480260', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 4, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 26 DAY)), '13:28:00'), 'transferencia', 'SPEI98161510', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 7, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 25 DAY)), '12:15:00'), 'transferencia', 'SPEI46493878', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 10, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 24 DAY)), '11:02:00'), 'transferencia', 'SPEI37432425', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 15, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 27 DAY)), '10:49:00'), 'transferencia', 'SPEI21991627', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 21, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 26 DAY)), '09:36:00'), 'transferencia', 'SPEI82326529', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 27, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 25 DAY)), '17:23:00'), 'transferencia', 'SPEI29780830', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 35, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 33 DAY)), '16:10:00'), 'transferencia', 'SPEI17369981', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 44, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 27 DAY)), '15:57:00'), 'transferencia', 'SPEI32345825', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 51, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 26 DAY)), '14:44:00'), 'transferencia', 'SPEI44347945', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 13, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 57, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 25 DAY)), '13:31:00'), 'transferencia', 'SPEI19097868', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 14, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 29, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 5 DAY)), '17:17:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 14, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 36, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 4 DAY)), '16:04:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 14, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 47, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), '15:51:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 15, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 19, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY)), '11:50:00'), 'transferencia', 'SPEI49073672', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 15, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 25, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 18 DAY)), '10:37:00'), 'transferencia', 'SPEI51961104', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 15, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 32, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 17 DAY)), '09:24:00'), 'transferencia', 'SPEI78849558', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 15, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 38, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 16 DAY)), '17:11:00'), 'transferencia', 'SPEI39561998', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 15, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 48, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 15 DAY)), '16:58:00'), 'transferencia', 'SPEI48606545', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 15, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 55, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 18 DAY)), '15:45:00'), 'transferencia', 'SPEI16949826', NULL, 'aprobado', @usr0 + 7),
  (@res0 + 16, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 9, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 8 DAY)), '12:57:00'), 'pasarela', '132000001605', 'aprobado', 'aprobado', NULL),
  (@res0 + 16, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 13, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 7 DAY)), '11:44:00'), 'pasarela', '132000001604', 'aprobado', 'aprobado', NULL),
  (@res0 + 16, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 18, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 10 DAY)), '10:31:00'), 'pasarela', 'PRUEBA-SIM-31', 'aprobado', 'aprobado', NULL),
  (@res0 + 16, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 25, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 9 DAY)), '09:18:00'), 'pasarela', '132000001602', 'aprobado', 'aprobado', NULL),
  (@res0 + 17, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 1, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 4 DAY)), '16:43:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 17, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 2, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 3 DAY)), '15:30:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 17, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 4, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 6 DAY)), '14:17:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 17, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 7, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 5 DAY)), '13:04:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 17, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 11, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 4 DAY)), '12:51:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 17, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 20, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 12 DAY)), '11:38:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 17, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 22, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 6 DAY)), '10:25:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 18, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 6, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 10 DAY)), '15:24:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 18, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 10, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 13 DAY)), '14:11:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 18, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 15, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 12 DAY)), '13:58:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 18, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 19, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 11 DAY)), '12:45:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 18, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 26, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 10 DAY)), '11:32:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 18, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 31, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 12 DAY)), '09:06:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0 + 19, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 14, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 8 DAY)), '14:05:00'), 'pasarela', '132000001904', 'aprobado', 'aprobado', NULL),
  (@res0 + 19, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 16, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 7 DAY)), '13:52:00'), 'pasarela', '132000001903', 'aprobado', 'aprobado', NULL),
  (@res0 + 19, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 23, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 6 DAY)), '12:39:00'), 'pasarela', 'PRUEBA-SIM-35', 'aprobado', 'aprobado', NULL),
  (@res0 + 19, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 27, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 5 DAY)), '11:26:00'), 'pasarela', '132000001901', 'aprobado', 'aprobado', NULL),
  (@res0 + 19, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 30, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 8 DAY)), '10:13:00'), 'pasarela', '132000001900', 'aprobado', 'aprobado', NULL),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 3, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 8 DAY)), '09:51:00'), 'transferencia', 'SPEI79804901', NULL, 'aprobado', @usr0 + 8),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 5, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 7 DAY)), '17:38:00'), 'transferencia', 'SPEI53464320', NULL, 'aprobado', @usr0 + 8),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 8, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 6 DAY)), '16:25:00'), 'transferencia', 'SPEI41480677', NULL, 'aprobado', @usr0 + 8),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 12, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 5 DAY)), '15:12:00'), 'transferencia', 'SPEI33303352', NULL, 'aprobado', @usr0 + 8),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 17, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 8 DAY)), '14:59:00'), 'transferencia', 'SPEI59484268', NULL, 'aprobado', @usr0 + 8),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 24, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 7 DAY)), '13:46:00'), 'transferencia', 'SPEI24703282', NULL, 'aprobado', @usr0 + 8),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 28, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 6 DAY)), '12:33:00'), 'transferencia', 'SPEI82599411', NULL, 'aprobado', @usr0 + 8),
  (@res0 + 21, @s_sure, CONCAT('SURE-R', @yy, '-', LPAD(@r_sure + 1, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 12 DAY)), '16:19:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 9),
  (@res0 + 21, @s_sure, CONCAT('SURE-R', @yy, '-', LPAD(@r_sure + 2, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 20 DAY)), '15:06:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 9),
  (@res0 + 21, @s_sure, CONCAT('SURE-R', @yy, '-', LPAD(@r_sure + 3, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 14 DAY)), '14:53:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 9),
  (@res0 + 21, @s_sure, CONCAT('SURE-R', @yy, '-', LPAD(@r_sure + 5, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 13 DAY)), '13:40:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 9),
  (@res0 + 21, @s_sure, CONCAT('SURE-R', @yy, '-', LPAD(@r_sure + 6, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 12 DAY)), '12:27:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 9),
  (@res0 + 26, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 65, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '10:20:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 27, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 62, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 5 DAY), '11:20:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 2, @s_cent, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 26 DAY)), '06:00:00'), 'pasarela', '133000000200', 'fondos_insuficientes', 'rechazado', NULL),
  (@res0 + 5, @s_cent, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), '06:00:00'), 'pasarela', 'PRUEBA-SIM-39', 'tarjeta_vencida', 'rechazado', NULL),
  (@res0 + 9, @s_nort, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 0 DAY)), '06:00:00'), 'pasarela', '133000000901', 'rechazo_banco', 'rechazado', NULL),
  (@res0 + 12, @s_nort, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 3 DAY)), '06:00:00'), 'pasarela', '133000001201', 'sospecha_fraude', 'rechazado', NULL),
  (@res0 + 16, @s_poni, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 7 DAY)), '06:00:00'), 'pasarela', '133000001600', '3ds_requerido', 'rechazado', NULL),
  (@res0 + 16, @s_poni, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), '06:00:00'), 'pasarela', 'PRUEBA-SIM-43', 'timeout_pasarela', 'rechazado', NULL),
  (@res0 + 19, @s_poni, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 5 DAY)), '06:00:00'), 'pasarela', '133000001901', 'fondos_insuficientes', 'rechazado', NULL),
  (@res0 + 4, @s_cent, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '16:05:00'), 'transferencia', 'SPEI94706046', NULL, 'pendiente', @usr0 + 6),
  (@res0 + 8, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 70, 6, '0')), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 15 DAY)), '12:40:00'), 'transferencia', 'SPEI54371370', NULL, 'reembolsado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 41, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 52 DAY), '11:10:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 42, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 52 DAY), '11:11:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 1, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 43, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 52 DAY), '11:12:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 44, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 52 DAY), '11:13:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 40, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 38 DAY), '11:25:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 41, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 38 DAY), '11:26:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 10, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 42, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 38 DAY), '11:28:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 20, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 21, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 75 DAY), '11:39:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (@res0, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 61, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '11:16:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 59, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '11:13:00'), 'transferencia', 'SPEI96319187', NULL, 'aprobado', @usr0 + 6),
  (@res0 + 9, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 52, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '11:25:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 2, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 63, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '17:45:00'), 'saldo_favor', NULL, NULL, 'aprobado', @usr0 + 6),
  (NULL, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 68, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (NULL, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 50, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '11:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (NULL, @s_poni, CONCAT('PONI-R', @yy, '-', LPAD(@r_poni + 29, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 13 DAY), '12:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 8),
  (NULL, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 55, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 20 DAY), '13:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 6),
  (NULL, @s_sure, CONCAT('SURE-R', @yy, '-', LPAD(@r_sure + 4, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 27 DAY), '14:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 9),
  (NULL, @s_nort, CONCAT('NORT-R', @yy, '-', LPAD(@r_nort + 43, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 34 DAY), '15:05:00'), 'efectivo', NULL, NULL, 'aprobado', @usr0 + 7),
  (@res0 + 2, @s_cent, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:30:00'), 'pasarela', NULL, 'pendiente', 'pendiente', NULL),
  (@res0 + 10, @s_nort, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '16:05:00'), 'pasarela', NULL, 'pendiente', 'pendiente', NULL),
  (@res0 + 14, @s_nort, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '09:15:00'), 'pasarela', NULL, 'pendiente', 'pendiente', NULL),
  (@res0 + 20, @s_poni, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '08:50:00'), 'pasarela', NULL, NULL, 'pendiente', @usr0 + 8),
  (@res0 + 2, @s_cent, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '12:00:00'), 'pasarela', NULL, 'cancelado', 'rechazado', NULL),
  (@res0 + 5, @s_cent, CONCAT('CENT-R', @yy, '-', LPAD(@r_cent + 66, 6, '0')), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '14:10:00'), 'pasarela', '135000000050', 'aprobado', 'reembolsado', NULL),
  (@res0 + 1, @s_cent, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '11:40:00'), 'pasarela', NULL, 'pendiente', 'pendiente', NULL);
SET @pag0 = LAST_INSERT_ID();
INSERT INTO pago_detalles (pago_id, alumno_id, concepto_id, periodo, monto_cobrado, descuento_aplicado, promocion_id) VALUES
  (@pag0, @alu0 + 6, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0, @alu0 + 6, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0, @alu0, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0, @alu0, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0, @alu0, @c_play, NULL, 250.00, 0.00, NULL),
  (@pag0, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0, @alu0 + 1, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 1, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 1, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 1, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 2, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 2, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 2, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 3, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 3, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 3, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 4, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 4, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 4, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 5, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 5, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 5, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 6, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 6, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 6, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 7, @alu0 + 6, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 7, @alu0, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 7, @alu0 + 1, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 127.50, @pro0 + 2),
  (@pag0 + 8, @alu0 + 7, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 8, @alu0 + 7, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 8, @alu0 + 2, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 8, @alu0 + 2, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 8, @alu0 + 2, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 9, @alu0 + 7, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 9, @alu0 + 2, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 10, @alu0 + 7, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 10, @alu0 + 2, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 11, @alu0 + 7, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 11, @alu0 + 7, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 11, @alu0 + 2, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 11, @alu0 + 2, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 12, @alu0 + 7, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 12, @alu0 + 2, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 13, @alu0 + 7, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 13, @alu0 + 2, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 14, @alu0 + 7, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 14, @alu0 + 2, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 15, @alu0 + 3, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 15, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 15, @alu0 + 4, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 15, @alu0 + 4, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 15, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 16, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 16, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 17, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 17, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 18, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 18, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 19, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 19, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 20, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 20, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 21, @alu0 + 5, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 21, @alu0 + 5, @c_play, NULL, 250.00, 0.00, NULL),
  (@pag0 + 21, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 21, @alu0 + 13, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 21, @alu0 + 13, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 21, @alu0 + 14, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 21, @alu0 + 14, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 22, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 22, @alu0 + 13, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 22, @alu0 + 14, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 23, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 23, @alu0 + 13, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 23, @alu0 + 14, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 24, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 24, @alu0 + 13, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 24, @alu0 + 14, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 25, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 25, @alu0 + 13, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 25, @alu0 + 14, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 26, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 26, @alu0 + 13, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 26, @alu0 + 14, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 27, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 27, @alu0 + 13, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 27, @alu0 + 14, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 28, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 29, @alu0 + 5, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 30, @alu0 + 8, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 30, @alu0 + 8, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 30, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 10 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 31, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 9 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 32, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 33, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 34, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 35, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 36, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 37, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 38, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 39, @alu0 + 9, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 39, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 40, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 41, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 41, @alu0 + 9, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 42, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 43, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 44, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 45, @alu0 + 10, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 45, @alu0 + 10, @c_play, NULL, 250.00, 0.00, NULL),
  (@pag0 + 45, @alu0 + 10, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 46, @alu0 + 10, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 47, @alu0 + 10, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 48, @alu0 + 10, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 49, @alu0 + 10, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 50, @alu0 + 11, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 50, @alu0 + 11, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 50, @alu0 + 11, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 51, @alu0 + 11, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 52, @alu0 + 11, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 53, @alu0 + 11, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 54, @alu0 + 11, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 55, @alu0 + 11, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 56, @alu0 + 11, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 57, @alu0 + 12, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 57, @alu0 + 12, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 58, @alu0 + 12, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 59, @alu0 + 12, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 60, @alu0 + 12, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 61, @alu0 + 12, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 62, @alu0 + 15, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 62, @alu0 + 15, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 62, @alu0 + 15, @c_play, NULL, 250.00, 0.00, NULL),
  (@pag0 + 62, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 62, @alu0 + 16, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 62, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 62, @alu0 + 17, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 62, @alu0 + 17, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 63, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 63, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 63, @alu0 + 17, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 64, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 64, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 64, @alu0 + 17, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 65, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 65, @alu0 + 15, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 65, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 65, @alu0 + 16, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 65, @alu0 + 17, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 65, @alu0 + 17, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 66, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 66, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 66, @alu0 + 17, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 150.00, @pro0 + 5),
  (@pag0 + 67, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 67, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 68, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 68, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 69, @alu0 + 18, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 69, @alu0 + 18, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 70, @alu0 + 18, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 71, @alu0 + 18, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 72, @alu0 + 18, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 73, @alu0 + 19, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 73, @alu0 + 19, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 73, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 9 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 73, @alu0 + 20, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 73, @alu0 + 20, @c_play, NULL, 250.00, 0.00, NULL),
  (@pag0 + 73, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 9 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 74, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 74, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 75, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 75, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 76, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 76, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 77, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 77, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 78, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 78, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 79, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 79, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 80, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 80, @alu0 + 20, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 81, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 82, @alu0 + 19, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 83, @alu0 + 22, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 83, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 84, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 85, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 86, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 87, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 88, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 89, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 90, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 91, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 92, @alu0 + 21, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 92, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 11 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 93, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 10 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 94, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 9 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 95, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 96, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 97, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 98, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 99, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 100, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 100, @alu0 + 21, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 101, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 102, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 103, @alu0 + 21, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 104, @alu0 + 23, @c_insc, NULL, 600.00, 600.00, @pro0 + 1),
  (@pag0 + 104, @alu0 + 23, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 105, @alu0 + 23, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 106, @alu0 + 23, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 107, @alu0 + 24, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 107, @alu0 + 24, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 107, @alu0 + 24, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 108, @alu0 + 24, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 109, @alu0 + 24, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 110, @alu0 + 24, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 111, @alu0 + 24, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 112, @alu0 + 24, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 113, @alu0 + 26, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 113, @alu0 + 26, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 113, @alu0 + 26, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 113, @alu0 + 27, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 113, @alu0 + 27, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 114, @alu0 + 26, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 114, @alu0 + 27, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 115, @alu0 + 26, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 115, @alu0 + 27, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 116, @alu0 + 26, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 116, @alu0 + 27, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 117, @alu0 + 28, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 117, @alu0 + 28, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 117, @alu0 + 28, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 8 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 118, @alu0 + 28, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 119, @alu0 + 28, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 120, @alu0 + 28, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 121, @alu0 + 28, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 122, @alu0 + 28, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 122, @alu0 + 28, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 123, @alu0 + 28, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 124, @alu0 + 30, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 124, @alu0 + 30, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 124, @alu0 + 30, @c_play, NULL, 250.00, 0.00, NULL),
  (@pag0 + 124, @alu0 + 30, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 125, @alu0 + 30, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 126, @alu0 + 30, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 127, @alu0 + 30, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 128, @alu0 + 30, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 129, @alu0 + 30, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 130, @alu0 + 25, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 130, @alu0 + 25, @c_play, NULL, 250.00, 0.00, NULL),
  (@pag0 + 130, @alu0 + 25, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 131, @alu0 + 25, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 132, @alu0 + 25, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 133, @alu0 + 25, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 134, @alu0 + 25, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 135, @alu0 + 29, @c_insc, NULL, 600.00, 0.00, NULL),
  (@pag0 + 135, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 7 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 136, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 6 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 137, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 5 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 138, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 139, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 140, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 141, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 142, @alu0 + 33, @c_insc, NULL, 650.00, 0.00, NULL),
  (@pag0 + 142, @alu0 + 33, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 142, @alu0 + 33, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 142, @alu0 + 36, @c_insc, NULL, 650.00, 0.00, NULL),
  (@pag0 + 142, @alu0 + 36, @c_uni, NULL, 650.00, 0.00, NULL),
  (@pag0 + 142, @alu0 + 36, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 4 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 143, @alu0 + 33, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 143, @alu0 + 33, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 143, @alu0 + 36, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 143, @alu0 + 36, @c_reca, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 3 MONTH), '%Y-%m'), 100.00, 0.00, NULL),
  (@pag0 + 144, @alu0 + 33, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 144, @alu0 + 36, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 145, @alu0 + 33, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 145, @alu0 + 36, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 146, @alu0 + 33, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 146, @alu0 + 36, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 900.00, 0.00, NULL),
  (@pag0 + 147, @alu0 + 37, @c_insc, NULL, 600.00, 600.00, @pro0),
  (@pag0 + 147, @alu0 + 37, @c_uni, NULL, 650.00, 325.00, @pro0),
  (@pag0 + 147, @alu0 + 37, @c_mens, DATE_FORMAT(DATE_SUB(@hoy, INTERVAL 2 DAY), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 148, @alu0 + 38, @c_insc, NULL, 600.00, 600.00, @pro0),
  (@pag0 + 148, @alu0 + 38, @c_uni, NULL, 650.00, 325.00, @pro0),
  (@pag0 + 148, @alu0 + 38, @c_mens, DATE_FORMAT(DATE_SUB(@hoy, INTERVAL 5 DAY), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 149, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 149, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 150, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 151, @alu0 + 15, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 170.00, @pro0 + 7),
  (@pag0 + 151, @alu0 + 16, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 152, @alu0 + 22, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 153, @alu0 + 27, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 154, @alu0 + 27, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 155, @alu0 + 25, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 156, @alu0 + 8, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 157, @alu0 + 12, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 158, @alu0, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 159, @alu0 + 1, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 160, @alu0 + 2, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 161, @alu0 + 3, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 162, @alu0 + 15, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 163, @alu0 + 16, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 164, @alu0 + 18, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 165, @alu0 + 29, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 166, @alu0 + 6, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 167, @alu0 + 3, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 168, @alu0 + 15, @c_exam, NULL, 450.00, 0.00, NULL),
  (@pag0 + 169, @alu0 + 3, @c_guan, NULL, 450.00, 0.00, NULL),
  (@pag0 + 170, NULL, @c_pase, NULL, 150.00, 0.00, NULL),
  (@pag0 + 171, NULL, @c_pase, NULL, 150.00, 0.00, NULL),
  (@pag0 + 172, NULL, @c_pase, NULL, 150.00, 0.00, NULL),
  (@pag0 + 173, NULL, @c_pase, NULL, 150.00, 0.00, NULL),
  (@pag0 + 174, NULL, @c_pase, NULL, 150.00, 0.00, NULL),
  (@pag0 + 175, NULL, @c_pase, NULL, 150.00, 0.00, NULL),
  (@pag0 + 176, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 176, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 177, @alu0 + 18, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 178, @alu0 + 23, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 179, @alu0 + 29, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 180, @alu0 + 3, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 100.00, @pro0 + 3),
  (@pag0 + 180, @alu0 + 4, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 181, @alu0 + 9, @c_mens, DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), 850.00, 0.00, NULL),
  (@pag0 + 182, @alu0 + 2, @c_exam, NULL, 450.00, 0.00, NULL);
SET @det0 = LAST_INSERT_ID();

-- ======================================================================
-- 14. SALDOS A FAVOR, PASES DE UN DIA, SUSCRIPCIONES Y FACTURACION
-- ======================================================================
INSERT INTO pases_dia (persona_id, sucursal_id, horario_id, fecha, pago_detalle_id) VALUES
  (@p_pd, @s_cent, @hor0 + 1, DATE_SUB(@hoy, INTERVAL 0 DAY), @det0 + 312),
  (@p_pd + 1, @s_nort, @hor0 + 11, DATE_SUB(@hoy, INTERVAL 6 DAY), @det0 + 313),
  (@p_pd + 2, @s_poni, @hor0 + 14, DATE_SUB(@hoy, INTERVAL 13 DAY), @det0 + 314),
  (@p_pd + 3, @s_cent, @hor0 + 3, DATE_SUB(@hoy, INTERVAL 20 DAY), @det0 + 315),
  (@p_pd + 4, @s_sure, @hor0 + 19, DATE_SUB(@hoy, INTERVAL 27 DAY), @det0 + 316),
  (@p_pd + 5, @s_nort, @hor0 + 9, DATE_SUB(@hoy, INTERVAL 34 DAY), @det0 + 317);
INSERT INTO saldos_favor (responsable_id, alumno_id, origen_pago_detalle_id, monto, fecha, aplicado_en_pago_id) VALUES
  (@res0 + 2, @alu0 + 3, @det0 + 303, 450.00, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 53 DAY), '13:00:00'), @pag0 + 169),
  (@res0 + 2, @alu0 + 3, @det0 + 309, 450.00, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '13:00:00'), NULL);
SET @sf0 = LAST_INSERT_ID();
INSERT INTO suscripciones (responsable_id, alumno_id, concepto_id, modo, frecuencia, pasarela_suscripcion_id, estado, dia_cargo) VALUES
  (@res0, @alu0 + 6, @c_mens, 'manual', 'mensual', NULL, 'activa', 23),
  (@res0, @alu0, @c_mens, 'manual', 'mensual', NULL, 'activa', 23),
  (@res0, @alu0 + 1, @c_mens, 'manual', 'mensual', NULL, 'activa', 23),
  (@res0 + 2, @alu0 + 3, @c_mens, 'automatico', 'mensual', 'sub_SIM00020', 'activa', 27),
  (@res0 + 2, @alu0 + 4, @c_mens, 'automatico', 'mensual', 'sub_SIM00021', 'activa', 27),
  (@res0 + 5, @alu0 + 9, @c_mens, 'automatico', 'quincenal', 'sub_SIM00050', 'activa', 8),
  (@res0 + 9, @alu0 + 15, @c_mens, 'automatico', 'mensual', 'sub_SIM00090', 'activa', 1),
  (@res0 + 9, @alu0 + 16, @c_mens, 'automatico', 'mensual', 'sub_SIM00091', 'activa', 1),
  (@res0 + 9, @alu0 + 17, @c_mens, 'automatico', 'mensual', 'sub_SIM00092', 'cancelada', 1),
  (@res0 + 10, @alu0 + 18, @c_mens, 'manual', 'mensual', NULL, 'activa', 5),
  (@res0 + 12, @alu0 + 22, @c_mens, 'automatico', 'mensual', 'sub_SIM00120', 'activa', 4),
  (@res0 + 15, @alu0 + 24, @c_mens, 'manual', 'mensual', NULL, 'activa', 16),
  (@res0 + 16, @alu0 + 26, @c_mens, 'automatico', 'mensual', 'sub_SIM00160', 'pausada', 8),
  (@res0 + 16, @alu0 + 27, @c_mens, 'automatico', 'mensual', 'sub_SIM00161', 'activa', 8),
  (@res0 + 19, @alu0 + 25, @c_mens, 'automatico', 'mensual', 'sub_SIM00190', 'activa', 6),
  (@res0 + 20, @alu0 + 29, @c_mens, 'manual', 'mensual', NULL, 'activa', 6);

-- ======================================================================
-- 14b. EMISORES FISCALES, PERFILES FISCALES Y FACTURAS (todos los estados y origenes)
-- ======================================================================
INSERT INTO emisores_fiscales (sucursal_id, rfc, razon_social, regimen_fiscal, cp_expedicion, csd_cargado, csd_cargado_en, activo, creado, actualizado) VALUES
  (NULL, 'DKA240115KL3', 'DOJO KAIZEN ARTES MARCIALES SA DE CV', '601', '03100', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '10:00:00'), 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '09:30:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '10:00:00')),
  (@s_sure, 'LOPG800215HX4', 'GERARDO LOZANO PINEDA', '612', '14000', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 100 DAY), '12:00:00'), 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 101 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 100 DAY), '12:00:00')),
  (@s_orie, 'ORI190830P12', 'ORIENTE DEPORTES SC', '601', '08500', 0, NULL, 0, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 60 DAY), '09:00:00'), NULL);
SET @emi0 = LAST_INSERT_ID();
INSERT INTO perfiles_fiscales (responsable_id, rfc, razon_social, regimen_fiscal, cp_fiscal, uso_cfdi, email, actualizado) VALUES
  (@res0 + 2, 'LOHA9110154D3', 'Alondra López Herrera', '612', '11800', 'G03', 'alondra.lopez.pagos@example.com', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 10 DAY), '12:00:00')),
  (@res0 + 3, 'GAND760525MRZ', 'Diana García Núñez', '605', '06700', 'D01', 'diana.garcia.pagos@example.com', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 21 DAY), '12:00:00')),
  (@res0 + 10, 'ROTM8905178M4', 'María Rodríguez Torres', '626', '08500', 'G03', 'maria.rodriguez.pagos@example.com', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 32 DAY), '12:00:00')),
  (@res0 + 11, 'PECP650504I1N', 'Paulina Peña Campos', '601', '08500', 'G01', 'paulina.pexa.pagos@example.com', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 43 DAY), '12:00:00')),
  (@res0 + 12, 'CAS690609A1B', 'Comercializadora Gutiérrez y Asociados S.A. de C.V.', '612', '03300', 'G03', 'andrea.gutierrez.pagos@example.com', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 54 DAY), '12:00:00')),
  (@res0, 'VAFL940602YFG', 'Luis Vázquez Flores', '605', '14000', 'D10', 'luis.vazquez.pagos@example.com', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 65 DAY), '12:00:00')),
  (@res0 + 1, 'GASM941223H9I', 'Mateo García Salazar', '606', '08500', 'G03', NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 76 DAY), '12:00:00')),
  (@res0 + 4, 'REGL9512241Z6', 'Luis Reyes Gutiérrez', '621', '07870', 'S01', 'luis.reyes.pagos@example.com', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 87 DAY), '12:00:00'));
SET @pf0 = LAST_INSERT_ID();
INSERT INTO facturas (pago_id, perfil_fiscal_id, emisor_id, uuid_sat, estado, origen, serie, folio, rfc_receptor, nombre_receptor, regimen_receptor, cp_receptor, uso_cfdi, email_receptor, forma_pago, subtotal, iva, total, pac_id, xml, error_detalle, solicitada_en, creado, creado_por, cancelada, cancelada_por, motivo_cancelacion, ruta_xml, ruta_pdf, fecha_timbrado) VALUES
  (@pag0 + 20, @pf0, @emi0, 'CE1D16C0-E1EF-51D9-903B-82ADF272EE8F', 'timbrada', 'prueba', 'F', 1, 'LOHA9110154D3', 'Alondra López Herrera', '612', '11800', 'G03', 'alondra.lopez.pagos@example.com', '04', 1379.31, 220.69, 1600.00, NULL, '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="1" Fecha="2026-12-03T18:20:00" FormaPago="04" SubTotal="1379.31" Moneda="MXN" Total="1600.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="LOHA9110154D3" Nombre="Alondra López Herrera" DomicilioFiscalReceptor="11800" RegimenFiscalReceptor="612" UsoCFDI="G03"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="1379.31" Importe="1379.31"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="CE1D16C0-E1EF-51D9-903B-82ADF272EE8F" FechaTimbrado="2026-12-03T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'app', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:19:00'), @usr0 + 16, NULL, NULL, NULL, 'facturas/sim/CE1D16C0-E1EF-51D9-903B-82ADF272EE8F.xml', 'facturas/sim/CE1D16C0-E1EF-51D9-903B-82ADF272EE8F.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:20:00')),
  (@pag0 + 167, @pf0, @emi0, '2DBDC9EF-7DDC-54E1-B52A-007F372E719A', 'cancelada', 'prueba', 'F', 2, 'LOHA9110154D3', 'Alondra López Herrera', '612', '11800', 'G03', 'alondra.lopez.pagos@example.com', '03', 387.93, 62.07, 450.00, NULL, '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="2" Fecha="2026-11-25T18:20:00" FormaPago="03" SubTotal="387.93" Moneda="MXN" Total="450.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="LOHA9110154D3" Nombre="Alondra López Herrera" DomicilioFiscalReceptor="11800" RegimenFiscalReceptor="612" UsoCFDI="G03"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="387.93" Importe="387.93"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="2DBDC9EF-7DDC-54E1-B52A-007F372E719A" FechaTimbrado="2026-11-25T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'caja', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '18:19:00'), @usr0 + 6, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 5 DAY), '10:30:00'), @u_admin, '03', 'facturas/sim/2DBDC9EF-7DDC-54E1-B52A-007F372E719A.xml', 'facturas/sim/2DBDC9EF-7DDC-54E1-B52A-007F372E719A.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '18:20:00')),
  (@pag0 + 29, @pf0 + 1, @emi0, '52ED6341-5735-52D2-AE9E-10679D5D8E73', 'timbrada', 'sandbox', 'F', 3, 'GAND760525MRZ', 'Diana García Núñez', '605', '06700', 'D01', 'diana.garcia.pagos@example.com', '01', 732.76, 117.24, 850.00, 'FAC4P1TUcs2HGloUqEAEc9', '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="3" Fecha="2026-12-03T18:20:00" FormaPago="01" SubTotal="732.76" Moneda="MXN" Total="850.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="GAND760525MRZ" Nombre="Diana García Núñez" DomicilioFiscalReceptor="06700" RegimenFiscalReceptor="605" UsoCFDI="D01"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="732.76" Importe="732.76"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="52ED6341-5735-52D2-AE9E-10679D5D8E73" FechaTimbrado="2026-12-03T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'app', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:19:00'), @usr0 + 17, NULL, NULL, NULL, 'facturas/sim/52ED6341-5735-52D2-AE9E-10679D5D8E73.xml', 'facturas/sim/52ED6341-5735-52D2-AE9E-10679D5D8E73.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:20:00')),
  (@pag0 + 164, @pf0 + 2, @emi0, '701377C3-BFC0-534A-BA92-5FFBA29221BE', 'timbrada', 'real', 'F', 4, 'ROTM8905178M4', 'María Rodríguez Torres', '626', '08500', 'G03', 'maria.rodriguez.pagos@example.com', '01', 387.93, 62.07, 450.00, 'FACu3YlRsXtS1Do1bL2NFo', '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="4" Fecha="2026-10-26T18:20:00" FormaPago="01" SubTotal="387.93" Moneda="MXN" Total="450.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="ROTM8905178M4" Nombre="María Rodríguez Torres" DomicilioFiscalReceptor="08500" RegimenFiscalReceptor="626" UsoCFDI="G03"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="387.93" Importe="387.93"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="701377C3-BFC0-534A-BA92-5FFBA29221BE" FechaTimbrado="2026-10-26T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'caja', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 38 DAY), '18:19:00'), @usr0 + 7, NULL, NULL, NULL, 'facturas/sim/701377C3-BFC0-534A-BA92-5FFBA29221BE.xml', 'facturas/sim/701377C3-BFC0-534A-BA92-5FFBA29221BE.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 38 DAY), '18:20:00')),
  (@pag0 + 82, @pf0 + 3, @emi0, '337D19A7-6325-5E43-9227-994A094F3473', 'timbrada', 'real', 'F', 5, 'PECP650504I1N', 'Paulina Peña Campos', '601', '08500', 'G01', 'paulina.pexa.pagos@example.com', '01', 732.76, 117.24, 850.00, 'FACCWGpWjMMp21xZUxe4R4', '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="5" Fecha="2026-12-03T18:20:00" FormaPago="01" SubTotal="732.76" Moneda="MXN" Total="850.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="PECP650504I1N" Nombre="Paulina Peña Campos" DomicilioFiscalReceptor="08500" RegimenFiscalReceptor="601" UsoCFDI="G01"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="732.76" Importe="732.76"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="337D19A7-6325-5E43-9227-994A094F3473" FechaTimbrado="2026-12-03T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'app', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:19:00'), @usr0 + 19, NULL, NULL, NULL, 'facturas/sim/337D19A7-6325-5E43-9227-994A094F3473.xml', 'facturas/sim/337D19A7-6325-5E43-9227-994A094F3473.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:20:00')),
  (@pag0 + 91, @pf0 + 4, @emi0, '130A7F48-91D7-5D2D-B27A-B59CD05A050B', 'cancelada', 'real', 'F', 6, 'CAS690609A1B', 'Comercializadora Gutiérrez y Asociados S.A. de C.V.', '612', '03300', 'G03', 'andrea.gutierrez.pagos@example.com', '31', 732.76, 117.24, 850.00, 'FACpedFzQDEu4XEgLnyT56', '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="6" Fecha="2026-12-03T18:20:00" FormaPago="31" SubTotal="732.76" Moneda="MXN" Total="850.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="CAS690609A1B" Nombre="Comercializadora Gutiérrez y Asociados S.A. de C.V." DomicilioFiscalReceptor="03300" RegimenFiscalReceptor="612" UsoCFDI="G03"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="732.76" Importe="732.76"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="130A7F48-91D7-5D2D-B27A-B59CD05A050B" FechaTimbrado="2026-12-03T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'caja', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:19:00'), @usr0 + 7, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:30:00'), @u_laura, '02', 'facturas/sim/130A7F48-91D7-5D2D-B27A-B59CD05A050B.xml', 'facturas/sim/130A7F48-91D7-5D2D-B27A-B59CD05A050B.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:20:00')),
  (@pag0 + 91, @pf0 + 4, @emi0, '83DCA359-AF41-59DA-8146-33C3CAC89081', 'timbrada', 'real', 'F', 7, 'CAS690609A1B', 'Comercializadora Gutiérrez y Asociados S.A. de C.V.', '612', '03300', 'G03', 'andrea.gutierrez.pagos@example.com', '31', 732.76, 117.24, 850.00, 'FACZ4kNdTopcqYySSgU9fb', '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="7" Fecha="2026-12-03T18:20:00" FormaPago="31" SubTotal="732.76" Moneda="MXN" Total="850.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="CAS690609A1B" Nombre="Comercializadora Gutiérrez y Asociados S.A. de C.V." DomicilioFiscalReceptor="03300" RegimenFiscalReceptor="612" UsoCFDI="G03"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="732.76" Importe="732.76"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="83DCA359-AF41-59DA-8146-33C3CAC89081" FechaTimbrado="2026-12-03T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'caja', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:19:00'), @usr0 + 7, NULL, NULL, NULL, 'facturas/sim/83DCA359-AF41-59DA-8146-33C3CAC89081.xml', 'facturas/sim/83DCA359-AF41-59DA-8146-33C3CAC89081.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:20:00')),
  (@pag0 + 7, @pf0 + 5, @emi0, 'B63F3F36-F65D-50BA-AC09-98CB35445069', 'cancelando', 'real', 'F', 8, 'VAFL940602YFG', 'Luis Vázquez Flores', '605', '14000', 'D10', 'luis.vazquez.pagos@example.com', '01', 1978.44, 316.56, 2295.00, 'FACG6IVTjSazeKJCo9yeOf', '<?xml version="1.0" encoding="UTF-8"?>
<cfdi:Comprobante Version="4.0" Serie="F" Folio="8" Fecha="2026-12-03T18:20:00" FormaPago="01" SubTotal="1978.44" Moneda="MXN" Total="2295.00" TipoDeComprobante="I" Exportacion="01" MetodoPago="PUE" LugarExpedicion="03100">
  <cfdi:Emisor Rfc="DKA240115KL3" Nombre="DOJO KAIZEN ARTES MARCIALES SA DE CV" RegimenFiscal="601"/>
  <cfdi:Receptor Rfc="VAFL940602YFG" Nombre="Luis Vázquez Flores" DomicilioFiscalReceptor="14000" RegimenFiscalReceptor="605" UsoCFDI="D10"/>
  <cfdi:Conceptos><cfdi:Concepto ClaveProdServ="86121800" Cantidad="1" ClaveUnidad="E48" Descripcion="Servicios de ensenanza (simulacion)" ValorUnitario="1978.44" Importe="1978.44"/></cfdi:Conceptos>
  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="B63F3F36-F65D-50BA-AC09-98CB35445069" FechaTimbrado="2026-12-03T18:20:00" RfcProvCertif="SPR190613I52"/></cfdi:Complemento>
</cfdi:Comprobante>', NULL, 'caja', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:19:00'), @usr0 + 6, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:30:00'), @u_admin, '03', 'facturas/sim/B63F3F36-F65D-50BA-AC09-98CB35445069.xml', 'facturas/sim/B63F3F36-F65D-50BA-AC09-98CB35445069.pdf', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:20:00')),
  (@pag0 + 14, @pf0 + 6, @emi0, NULL, 'pendiente', 'prueba', 'F', 9, 'GASM941223H9I', 'Mateo García Salazar', '606', '08500', 'G03', NULL, '03', 1465.52, 234.48, 1700.00, NULL, NULL, NULL, 'caja', NOW() - INTERVAL 5 MINUTE, @usr0 + 6, NULL, NULL, NULL, NULL, NULL, NULL),
  (@pag0 + 38, @pf0 + 7, @emi0, NULL, 'error', 'sandbox', 'F', 10, 'REGL9512241Z6', 'Luis Reyes Gutiérrez', '621', '07870', 'S01', 'luis.reyes.pagos@example.com', '01', 732.76, 117.24, 850.00, NULL, NULL, 'Facturama (400): el RFC del receptor no existe en la lista de contribuyentes del SAT.', 'caja', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '12:00:00'), @usr0 + 6, NULL, NULL, NULL, NULL, NULL, NULL);
SET @fac0 = LAST_INSERT_ID();

-- ======================================================================
-- 15. EXAMENES, SOLICITUDES, EXCEPCIONES, CANCELACIONES, EVALUACIONES Y GRADOS POR EXAMEN
-- ======================================================================
INSERT INTO examenes (sucursal_id, disciplina_id, fecha, sede, estado, programado_por) VALUES
  (@s_cent, @d_tkd, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '10:00:00'), 'Dojo Centro, salón principal', 'realizado', @u_admin),
  (@s_nort, @d_tkd, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '09:30:00'), 'Gimnasio Municipal Norte', 'realizado', @u_laura),
  (@s_poni, @d_kar, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 70 DAY), '11:00:00'), 'Dojo Poniente', 'realizado', @usr0 + 4),
  (@s_cent, @d_tkd, TIMESTAMP(DATE_ADD(@hoy, INTERVAL 16 DAY), '10:00:00'), 'Dojo Centro, salón principal', 'programado', @u_admin),
  (@s_cent, @d_kar, TIMESTAMP(DATE_ADD(@hoy, INTERVAL 3 DAY), '17:00:00'), 'Dojo Centro, salón principal', 'programado', @u_admin),
  (@s_nort, @d_tkd, TIMESTAMP(DATE_ADD(@hoy, INTERVAL 9 DAY), '10:00:00'), 'Gimnasio Municipal Norte', 'programado', @u_laura),
  (@s_nort, @d_box, TIMESTAMP(DATE_ADD(@hoy, INTERVAL 21 DAY), '12:00:00'), NULL, 'programado', @u_laura),
  (@s_sure, @d_tkd, TIMESTAMP(DATE_ADD(@hoy, INTERVAL 20 DAY), '10:00:00'), 'Dojo Sur', 'cancelado', @usr0 + 5),
  (@s_poni, @d_tkd, TIMESTAMP(DATE_ADD(@hoy, INTERVAL 40 DAY), '10:00:00'), 'Dojo Poniente', 'programado', @usr0 + 4);
SET @exa0 = LAST_INSERT_ID();
INSERT INTO solicitudes_examen (alumno_id, examen_id, grado_objetivo_id, fecha_envio, canal, registrada_por, cumplia_criterios, estado, instructor_id, fecha_resolucion, observaciones, pago_detalle_id) VALUES
  (@alu0, @exa0, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 11), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 56 DAY), '10:00:00'), 'portal', NULL, 1, 'aprobada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 50 DAY), '15:30:00'), NULL, @det0 + 300),
  (@alu0 + 1, @exa0, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 4), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 55 DAY), '11:01:00'), 'mostrador', @usr0 + 6, 1, 'aprobada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 50 DAY), '15:30:00'), NULL, @det0 + 301),
  (@alu0 + 2, @exa0, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 55 DAY), '12:02:00'), 'portal', NULL, 0, 'reprobada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 50 DAY), '15:30:00'), 'Autorizado por el instructor a pesar de no cumplir el mínimo de asistencia', @det0 + 302),
  (@alu0 + 3, @exa0, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 54 DAY), '13:03:00'), 'mostrador', @usr0 + 6, 1, 'cancelada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 50 DAY), '15:30:00'), NULL, @det0 + 303),
  (@alu0 + 15, @exa0 + 1, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '13:15:00'), 'portal', NULL, 1, 'aprobada', @ins0, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 36 DAY), '15:30:00'), NULL, @det0 + 304),
  (@alu0 + 16, @exa0 + 1, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 7), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '14:16:00'), 'mostrador', @usr0 + 7, 1, 'aprobada', @ins0, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 36 DAY), '15:30:00'), NULL, @det0 + 305),
  (@alu0 + 18, @exa0 + 1, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 4), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 39 DAY), '10:18:00'), 'portal', NULL, 1, 'reprobada', @ins0, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 36 DAY), '15:30:00'), NULL, @det0 + 306),
  (@alu0 + 29, @exa0 + 2, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 4), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 78 DAY), '15:29:00'), 'mostrador', @usr0 + 8, 1, 'aprobada', @ins0 + 2, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 74 DAY), '15:30:00'), NULL, @det0 + 307),
  (@alu0 + 30, @exa0 + 2, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 3), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 78 DAY), '10:30:00'), 'portal', NULL, 1, 'reprobada', @ins0 + 2, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 74 DAY), '15:30:00'), NULL, NULL),
  (@alu0, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 12), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '10:00:00'), 'mostrador', @usr0 + 6, 0, 'autorizada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '15:30:00'), 'Excepción del instructor: ya cuenta con el nivel técnico', NULL),
  (@alu0 + 4, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 7), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '14:04:00'), 'portal', NULL, 1, 'por_autorizar', NULL, NULL, NULL, NULL),
  (@alu0 + 5, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '15:05:00'), 'portal', NULL, 0, 'por_autorizar', NULL, NULL, NULL, NULL),
  (@alu0 + 6, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 8), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '10:06:00'), 'mostrador', @usr0 + 6, 1, 'autorizada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '15:30:00'), NULL, @det0 + 308),
  (@alu0 + 1, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 5 DAY), '11:01:00'), 'portal', NULL, 0, 'no_autorizada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '15:30:00'), 'Faltan clases de asistencia: debe cubrir el mínimo antes de presentar', NULL),
  (@alu0 + 2, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '12:02:00'), 'portal', NULL, 1, 'autorizada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '15:30:00'), NULL, NULL),
  (@alu0 + 3, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '13:03:00'), 'mostrador', @usr0 + 6, 1, 'cancelada', @i_laura, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '15:30:00'), NULL, @det0 + 309),
  (@alu0 + 37, @exa0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 2), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '11:37:00'), 'mostrador', @usr0 + 6, 0, 'cancelada', NULL, NULL, NULL, NULL),
  (@alu0 + 7, @exa0 + 4, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 3), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '11:07:00'), 'portal', NULL, 1, 'fuera_de_plazo', NULL, NULL, NULL, NULL),
  (@alu0 + 8, @exa0 + 4, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 2), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '12:08:00'), 'mostrador', @usr0 + 6, 1, 'por_autorizar', NULL, NULL, NULL, NULL),
  (@alu0 + 9, @exa0 + 4, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 8), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '13:09:00'), 'portal', NULL, 0, 'no_autorizada', NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '15:30:00'), 'Excepción de plazo rechazada: las cintas ya se pidieron', NULL),
  (@alu0 + 19, @exa0 + 5, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '11:19:00'), 'portal', NULL, 1, 'por_autorizar', NULL, NULL, NULL, NULL),
  (@alu0 + 15, @exa0 + 5, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '13:15:00'), 'mostrador', @usr0 + 7, 1, 'autorizada', @ins0, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '15:30:00'), NULL, @det0 + 310),
  (@alu0 + 23, @exa0 + 6, (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 2), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '15:23:00'), 'portal', NULL, 1, 'enviada', NULL, NULL, NULL, NULL),
  (@alu0 + 24, @exa0 + 6, (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 3), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:24:00'), 'mostrador', @usr0 + 7, 0, 'por_autorizar', NULL, NULL, NULL, NULL),
  (@alu0 + 33, @exa0 + 7, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '13:33:00'), 'mostrador', @usr0 + 9, 1, 'cancelada', NULL, NULL, NULL, NULL);
SET @sol0 = LAST_INSERT_ID();

-- ======================================================================
-- 13b. PAGOS EN LINEA (app, QR de caja y cobro automatico) Y COBROS AUTOMATICOS
-- ======================================================================
INSERT INTO pagos_en_linea (pago_id, referencia, origen, canal, preferencia_id, url_pago, mp_pago_id, medio, estado_pasarela, detalle_pasarela, ficha_url, solicitudes, creado, actualizado, expira) VALUES
  (@pag0 + 83, MD5('sim-pel-20'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-20')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-20')), '132000001208', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY)), '11:08:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY)), '11:08:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 84, MD5('sim-pel-21'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-21')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-21')), '132000001207', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 6 DAY)), '10:55:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 6 DAY)), '10:55:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 62, MD5('sim-pel-13'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-13')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-13')), '132000000906', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 3 DAY)), '15:21:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 3 DAY)), '15:21:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 85, MD5('sim-pel-22'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-22')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-22')), '132000001206', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 5 DAY)), '09:42:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 5 DAY)), '09:42:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 15, MD5('sim-pel-1'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-1')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-1')), '132000000206', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY)), '17:32:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY)), '17:32:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 63, MD5('sim-pel-14'), 'mercadopago', 'caja', CONCAT('1148225609-', MD5('sim-pref-14')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-14')), '132000000905', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 2 DAY)), '14:08:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 2 DAY)), '14:08:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 86, MD5('sim-pel-23'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-23')), 'PRUEBA-SIM-23', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 4 DAY)), '17:29:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 4 DAY)), '17:29:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 113, MD5('sim-pel-29'), 'mercadopago', 'caja', CONCAT('1148225609-', MD5('sim-pref-29')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-29')), '132000001605', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 8 DAY)), '12:57:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 8 DAY)), '12:57:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 39, MD5('sim-pel-7'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-7')), 'PRUEBA-SIM-7', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 9 DAY)), '10:40:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 9 DAY)), '10:40:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 16, MD5('sim-pel-2'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-2')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-2')), '132000000205', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 29 DAY)), '16:19:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 29 DAY)), '16:19:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 64, MD5('sim-pel-15'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-15')), 'PRUEBA-SIM-15', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 1 DAY)), '13:55:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 1 DAY)), '13:55:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 87, MD5('sim-pel-24'), 'mercadopago', 'caja', CONCAT('1148225609-', MD5('sim-pref-24')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-24')), '132000001204', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 3 DAY)), '16:16:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 3 DAY)), '16:16:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 114, MD5('sim-pel-30'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-30')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-30')), '132000001604', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 7 DAY)), '11:44:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 7 DAY)), '11:44:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 40, MD5('sim-pel-8'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-8')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-8')), '132000000504', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 8 DAY)), '09:27:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 8 DAY)), '09:27:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 130, MD5('sim-pel-33'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-33')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-33')), '132000001904', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 8 DAY)), '14:05:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 8 DAY)), '14:05:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 17, MD5('sim-pel-3'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-3')), 'PRUEBA-SIM-3', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 28 DAY)), '15:06:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 28 DAY)), '15:06:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 88, MD5('sim-pel-25'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-25')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-25')), '132000001203', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 6 DAY)), '15:03:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 6 DAY)), '15:03:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 131, MD5('sim-pel-34'), 'mercadopago', 'caja', CONCAT('1148225609-', MD5('sim-pref-34')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-34')), '132000001903', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 7 DAY)), '13:52:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 7 DAY)), '13:52:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 65, MD5('sim-pel-16'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-16')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-16')), '132000000903', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 9 DAY)), '12:42:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 9 DAY)), '12:42:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 115, MD5('sim-pel-31'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-31')), 'PRUEBA-SIM-31', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 10 DAY)), '10:31:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 10 DAY)), '10:31:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 41, MD5('sim-pel-9'), 'mercadopago', 'caja', CONCAT('1148225609-', MD5('sim-pref-9')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-9')), '132000000503', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 16 DAY)), '17:14:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 16 DAY)), '17:14:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 18, MD5('sim-pel-4'), 'mercadopago', 'automatico', NULL, NULL, '132000000203', 'visa', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 27 DAY)), '14:53:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 27 DAY)), '14:53:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 66, MD5('sim-pel-17'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-17')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-17')), '132000000902', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 3 DAY)), '11:29:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 3 DAY)), '11:29:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 89, MD5('sim-pel-26'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-26')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-26')), '132000001202', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 5 DAY)), '14:50:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 5 DAY)), '14:50:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 132, MD5('sim-pel-35'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-35')), 'PRUEBA-SIM-35', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 6 DAY)), '12:39:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 6 DAY)), '12:39:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 116, MD5('sim-pel-32'), 'mercadopago', 'automatico', NULL, NULL, '132000001602', 'amex', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 9 DAY)), '09:18:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 9 DAY)), '09:18:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 42, MD5('sim-pel-10'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-10')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-10')), '132000000502', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 10 DAY)), '16:01:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 10 DAY)), '16:01:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 19, MD5('sim-pel-5'), 'mercadopago', 'automatico', NULL, NULL, '132000000202', 'visa', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 26 DAY)), '13:40:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 26 DAY)), '13:40:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 151, MD5('sim-pel-40'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-40')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-40')), '133000000901', 'credit_card', 'rejected', 'cc_rejected_other_reason', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 0 DAY)), '06:00:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 0 DAY)), '06:00:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 67, MD5('sim-pel-18'), 'mercadopago', 'automatico', NULL, NULL, '132000000901', 'debvisa', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 2 DAY)), '10:16:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 2 DAY)), '10:16:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 152, MD5('sim-pel-41'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-41')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-41')), '133000001201', 'debit_card', 'rejected', 'cc_rejected_high_risk', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 3 DAY)), '06:00:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 3 DAY)), '06:00:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 90, MD5('sim-pel-27'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-27')), 'PRUEBA-SIM-27', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 4 DAY)), '13:37:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 4 DAY)), '13:37:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 155, MD5('sim-pel-44'), 'mercadopago', 'caja', CONCAT('1148225609-', MD5('sim-pref-44')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-44')), '133000001901', 'debit_card', 'rejected', 'cc_rejected_insufficient_amount', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 5 DAY)), '06:00:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 5 DAY)), '06:00:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 133, MD5('sim-pel-36'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-36')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-36')), '132000001901', 'debit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 5 DAY)), '11:26:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 5 DAY)), '11:26:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 150, MD5('sim-pel-39'), 'prueba', 'caja', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-39')), 'PRUEBA-SIM-39', 'debit_card', 'rejected', 'cc_rejected_card_disabled', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), '06:00:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), '06:00:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 154, MD5('sim-pel-43'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-43')), 'PRUEBA-SIM-43', 'credit_card', 'rejected', 'cc_rejected_other_reason', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), '06:00:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), '06:00:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 43, MD5('sim-pel-11'), 'prueba', 'automatico', NULL, NULL, 'PRUEBA-A5', 'master', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 9 DAY)), '15:48:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 9 DAY)), '15:48:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 180, MD5('sim-pel-49'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-49')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-49')), '135000000049', 'ticket', 'cancelled', 'expired', 'https://www.mercadopago.com.mx/payments/135000000049/ticket?caller_id=1148225609&hash=simulado', NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '12:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '12:00:00') + INTERVAL 45 SECOND, NOW() - INTERVAL 3 DAY),
  (@pag0 + 176, MD5('sim-pel-45'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-45')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-45')), '135000000045', 'ticket', 'pending', 'pending_waiting_payment', 'https://www.mercadopago.com.mx/payments/135000000045/ticket?caller_id=1148225609&hash=simulado', NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:30:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:30:00') + INTERVAL 45 SECOND, NOW() + INTERVAL 2 DAY),
  (@pag0 + 177, MD5('sim-pel-46'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-46')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-46')), '135000000046', 'bank_transfer', 'pending', 'pending_waiting_transfer', 'https://www.mercadopago.com.mx/payments/135000000046/ticket?caller_id=1148225609&hash=simulado', NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '16:05:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '16:05:00') + INTERVAL 45 SECOND, NOW() + INTERVAL 1 DAY),
  (@pag0 + 181, MD5('sim-pel-50'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-50')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-50')), '135000000050', 'credit_card', 'refunded', 'refunded', NULL, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '14:10:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '14:10:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 182, MD5('sim-pel-51'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-51')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-51')), '135000000051', 'ticket', 'pending', 'pending_waiting_payment', 'https://www.mercadopago.com.mx/payments/135000000051/ticket?caller_id=1148225609&hash=simulado', JSON_OBJECT(CAST(@det0 + 326 AS CHAR), @sol0 + 14), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '11:40:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '11:40:00') + INTERVAL 45 SECOND, NOW() + INTERVAL 2 DAY),
  (@pag0 + 20, MD5('sim-pel-6'), 'mercadopago', 'automatico', NULL, NULL, '132000000201', 'visa', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 29 DAY)), '12:27:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 29 DAY)), '12:27:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 178, MD5('sim-pel-47'), 'prueba', 'app', NULL, CONCAT('/app/pago-prueba/', MD5('sim-pel-47')), 'PRUEBA-SIM-47', 'credit_card', 'in_process', 'pending_contingency', NULL, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '09:15:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '09:15:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 179, MD5('sim-pel-48'), 'mercadopago', 'caja', CONCAT('1148225609-', MD5('sim-pref-48')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-48')), NULL, NULL, NULL, NULL, NULL, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '08:50:00'), NULL, NULL),
  (@pag0 + 68, MD5('sim-pel-19'), 'mercadopago', 'automatico', NULL, NULL, '132000000900', 'debvisa', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 1 DAY)), '09:03:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 1 DAY)), '09:03:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 91, MD5('sim-pel-28'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-28')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-28')), '132000001200', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 3 DAY)), '12:24:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 3 DAY)), '12:24:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 153, MD5('sim-pel-42'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-42')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-42')), '133000001600', 'credit_card', 'rejected', 'cc_rejected_3ds_challenge', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 7 DAY)), '06:00:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 7 DAY)), '06:00:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 44, MD5('sim-pel-12'), 'prueba', 'automatico', NULL, NULL, 'PRUEBA-A4', 'master', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 8 DAY)), '14:35:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 8 DAY)), '14:35:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 134, MD5('sim-pel-37'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-37')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-37')), '132000001900', 'credit_card', 'approved', 'accredited', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 8 DAY)), '10:13:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 8 DAY)), '10:13:00') + INTERVAL 45 SECOND, NULL),
  (@pag0 + 149, MD5('sim-pel-38'), 'mercadopago', 'app', CONCAT('1148225609-', MD5('sim-pref-38')), CONCAT('https://www.mercadopago.com.mx/checkout/v1/redirect?pref_id=1148225609-', MD5('sim-pref-38')), '133000000200', 'credit_card', 'rejected', 'cc_rejected_insufficient_amount', NULL, NULL, TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 26 DAY)), '06:00:00'), TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 26 DAY)), '06:00:00') + INTERVAL 45 SECOND, NULL);
INSERT INTO cobros_automaticos (responsable_id, origen, estado, referencia, preapproval_id, url_autorizar, payer_email, monto, dia_cobro, proximo_cobro, medio, creado, creado_por, actualizado, cancelado, motivo_cancelacion) VALUES
  (@res0 + 2, 'mercadopago', 'activo', MD5('sim-cobro-auto-0'), MD5('sim-preapproval-0'), NULL, 'alondra.lopez.pagos@example.com', 1600.00, 27, IF(DAYOFMONTH(@hoy) <= 27, DATE_ADD(@mes0, INTERVAL 26 DAY), DATE_ADD(DATE_ADD(@mes0, INTERVAL 1 MONTH), INTERVAL 26 DAY)), 'visa', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 95 DAY), '10:00:00'), @usr0 + 6, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 93 DAY), '10:30:00'), NULL, NULL),
  (@res0 + 5, 'prueba', 'activo', MD5('sim-cobro-auto-1'), NULL, NULL, 'santiago.cruz.pagos@example.com', 850.00, 8, IF(DAYOFMONTH(@hoy) <= 8, DATE_ADD(@mes0, INTERVAL 7 DAY), DATE_ADD(DATE_ADD(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), 'master', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 70 DAY), '10:00:00'), @usr0 + 6, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 68 DAY), '10:30:00'), NULL, NULL),
  (@res0 + 9, 'mercadopago', 'pausado', MD5('sim-cobro-auto-2'), MD5('sim-preapproval-2'), NULL, 'daniel.ramos.pagos@example.com', 2230.00, 1, IF(DAYOFMONTH(@hoy) <= 1, DATE_ADD(@mes0, INTERVAL 0 DAY), DATE_ADD(DATE_ADD(@mes0, INTERVAL 1 MONTH), INTERVAL 0 DAY)), 'debvisa', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 130 DAY), '10:00:00'), @usr0 + 7, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 128 DAY), '10:30:00'), NULL, NULL),
  (@res0 + 12, 'mercadopago', 'cancelado', MD5('sim-cobro-auto-3'), MD5('sim-preapproval-3'), NULL, 'andrea.gutierrez.pagos@example.com', 850.00, 4, NULL, 'visa', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '10:00:00'), @usr0 + 7, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 30 DAY), '17:20:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 30 DAY), '17:20:00'), 'Cambió de tarjeta: pidió cancelar en recepción'),
  (@res0, 'mercadopago', 'pendiente', MD5('sim-cobro-auto-4'), MD5('sim-preapproval-4'), CONCAT('https://www.mercadopago.com.mx/subscriptions/checkout?preapproval_id=', MD5('sim-preapproval-4')), 'luis.vazquez.pagos@example.com', 2295.00, 23, IF(DAYOFMONTH(@hoy) <= 23, DATE_ADD(@mes0, INTERVAL 22 DAY), DATE_ADD(DATE_ADD(@mes0, INTERVAL 1 MONTH), INTERVAL 22 DAY)), NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), @usr0 + 6, NULL, NULL, NULL),
  (@res0 + 1, 'prueba', 'pendiente', MD5('sim-cobro-auto-5'), NULL, CONCAT('/app/cobro-automatico/prueba/', MD5('sim-cobro-auto-5')), 'mateo.garcia.pagos@example.com', 1700.00, 26, IF(DAYOFMONTH(@hoy) <= 26, DATE_ADD(@mes0, INTERVAL 25 DAY), DATE_ADD(DATE_ADD(@mes0, INTERVAL 1 MONTH), INTERVAL 25 DAY)), NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:00:00'), @usr0 + 6, NULL, NULL, NULL),
  (@res0 + 16, 'mercadopago', 'activo', MD5('sim-cobro-auto-6'), MD5('sim-preapproval-6'), NULL, 'camila.castillo.pagos@example.com', 1700.00, 8, IF(DAYOFMONTH(@hoy) <= 8, DATE_ADD(@mes0, INTERVAL 7 DAY), DATE_ADD(DATE_ADD(@mes0, INTERVAL 1 MONTH), INTERVAL 7 DAY)), 'amex', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 60 DAY), '10:00:00'), @usr0 + 8, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 58 DAY), '10:30:00'), NULL, NULL);
SET @ca0 = LAST_INSERT_ID();
INSERT INTO cobros_automaticos_cobros (cobro_automatico_id, mp_cobro_id, mp_pago_id, estado, monto, detalle, fecha, pago_id) VALUES
  (@ca0, '140000000001', '132000000201', 'aprobado', 1600.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 29 DAY)), '12:27:00'), @pag0 + 20),
  (@ca0, '140000000002', '132000000202', 'aprobado', 1600.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 26 DAY)), '13:40:00'), @pag0 + 19),
  (@ca0, '140000000003', '132000000203', 'aprobado', 1600.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 27 DAY)), '14:53:00'), @pag0 + 18),
  (@ca0 + 1, 'PRUEBA-C004', 'PRUEBA-A4', 'aprobado', 850.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 8 DAY)), '14:35:00'), @pag0 + 44),
  (@ca0 + 1, 'PRUEBA-C005', 'PRUEBA-A5', 'aprobado', 850.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 9 DAY)), '15:48:00'), @pag0 + 43),
  (@ca0 + 2, '140000000006', '132000000900', 'aprobado', 1530.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 0 MONTH), INTERVAL 1 DAY)), '09:03:00'), @pag0 + 68),
  (@ca0 + 2, '140000000007', '132000000901', 'aprobado', 1530.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 1 MONTH), INTERVAL 2 DAY)), '10:16:00'), @pag0 + 67),
  (@ca0 + 6, '140000000008', '132000001602', 'aprobado', 1700.00, 'accredited', TIMESTAMP(LEAST(CURDATE(), DATE_ADD(DATE_SUB(@mes0, INTERVAL 2 MONTH), INTERVAL 9 DAY)), '09:18:00'), @pag0 + 116),
  (@ca0, '140000000009', '141000000009', 'rechazado', 1600.00, 'cc_rejected_insufficient_amount', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 38 DAY), '10:05:00'), NULL),
  (@ca0 + 2, '140000000010', '141000000010', 'rechazado', 2230.00, 'cc_rejected_insufficient_amount', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '10:05:00'), NULL),
  (@ca0 + 2, '140000000011', '141000000011', 'rechazado', 2230.00, 'cc_rejected_other_reason', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '10:05:00'), NULL),
  (@ca0 + 3, '140000000012', '141000000012', 'rechazado', 850.00, 'cc_rejected_card_disabled', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '10:05:00'), NULL),
  (@ca0 + 6, '140000000013', '141000000013', 'pendiente', 1700.00, 'in_process', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:05:00'), NULL),
  (@ca0 + 6, '140000000014', '141000000014', 'sin_aplicar', 120.00, 'Se cobró pero no alcanzó para ninguna mensualidad: revisar en caja', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 15 DAY), '10:05:00'), NULL);
INSERT INTO excepciones_examen (solicitud_id, tipo, decision, motivo, decidido_por, fecha) VALUES
  (@sol0 + 18, 'fuera_de_plazo', 'autorizada', 'Se avisó por teléfono; las cintas aún se pueden pedir', @u_admin, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:15:00')),
  (@sol0 + 19, 'fuera_de_plazo', 'rechazada', 'Las cintas ya se pidieron al proveedor', @u_admin, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:20:00')),
  (@sol0 + 9, 'presentar_sin_pago', 'autorizada', 'Pagará el examen en la siguiente mensualidad', @u_admin, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '12:00:00')),
  (@sol0 + 14, 'presentar_sin_pago', 'rechazada', 'Debe cubrir el derecho de examen antes del examen', @u_admin, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '12:30:00')),
  (@sol0 + 2, 'fuera_de_plazo', 'autorizada', 'Entrega tardía por enfermedad con justificante', @u_admin, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 55 DAY), '10:00:00')),
  (@sol0 + 8, 'presentar_sin_pago', 'autorizada', 'Convenio de pago acordado con el responsable', @usr0 + 4, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 77 DAY), '09:00:00'));
INSERT INTO cancelaciones_examen (solicitud_id, motivo, detalle, cancelado_por, fecha, saldo_favor_id) VALUES
  (@sol0 + 3, 'no_se_presento', 'No acudió a la fecha del examen; no avisó', @usr0 + 6, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '12:00:00'), @sf0),
  (@sol0 + 15, 'a_peticion', 'El responsable pidió cambiar de fecha', @usr0 + 6, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '13:00:00'), @sf0 + 1),
  (@sol0 + 16, 'no_pago', NULL, @usr0 + 6, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '11:00:00'), NULL),
  (@sol0 + 24, 'otro', 'Examen cancelado por falta de sinodales', @usr0 + 5, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 10 DAY), '16:00:00'), NULL);
INSERT INTO examen_evaluaciones (solicitud_id, tipo, numero, fecha, calificacion, resultado, instructor_id) VALUES
  (@sol0, 'parcial', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 52 DAY), '10:30:00'), 88.50, 'aprobado', @i_laura),
  (@sol0, 'parcial', 2, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 50 DAY), '10:30:00'), 91.00, 'aprobado', @i_laura),
  (@sol0, 'parcial', 3, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '10:30:00'), 85.50, 'aprobado', @i_laura),
  (@sol0, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '10:30:00'), 92.00, 'aprobado', @i_laura),
  (@sol0, 'tesina', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 49 DAY), '10:30:00'), 95.00, 'aprobado', @i_laura),
  (@sol0, 'validacion', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '10:30:00'), 100.00, 'aprobado', @i_laura),
  (@sol0 + 1, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '10:30:00'), 86.00, 'aprobado', @i_laura),
  (@sol0 + 2, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '10:30:00'), 54.50, 'reprobado', @i_laura),
  (@sol0 + 4, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '10:30:00'), 90.00, 'aprobado', @ins0),
  (@sol0 + 5, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '10:30:00'), 84.50, 'aprobado', @ins0),
  (@sol0 + 6, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '10:30:00'), 58.00, 'reprobado', @ins0),
  (@sol0 + 7, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 70 DAY), '10:30:00'), 87.00, 'aprobado', @ins0 + 2),
  (@sol0 + 8, 'practico', 1, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 70 DAY), '10:30:00'), 49.00, 'reprobado', @ins0 + 2),
  (@sol0 + 9, 'parcial', 1, NULL, NULL, 'pendiente', @i_laura),
  (@sol0 + 12, 'practico', 1, NULL, NULL, 'pendiente', @i_laura),
  (@sol0 + 21, 'practico', 1, NULL, NULL, 'pendiente', @ins0);
INSERT INTO alumno_grados (alumno_id, grado_id, fecha_obtencion, origen, solicitud_examen_id, evaluado_por) VALUES
  (@alu0, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 10), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 1, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 2, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 3, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 4, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 26 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 5, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 4), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 6, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 7), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 22 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 7, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 8, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 1), DATE_ADD(DATE_SUB(@mes0, INTERVAL 10 MONTH), INTERVAL 16 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 9, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 7), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 10, (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 3), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 11, (SELECT id FROM grados WHERE disciplina_id = @d_jj AND orden = 4), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 13 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 12, (SELECT id FROM grados WHERE disciplina_id = @d_jj AND orden = 3), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 14 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 13, (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 1), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 14, (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 3), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 18 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 15, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 4), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 16, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 17, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 0 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 18, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 4 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 19, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 20, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 1), DATE_ADD(DATE_SUB(@mes0, INTERVAL 9 MONTH), INTERVAL 16 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 21, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 1), DATE_ADD(DATE_SUB(@mes0, INTERVAL 11 MONTH), INTERVAL 24 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 22, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 23, (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 1), DATE_ADD(DATE_SUB(@mes0, INTERVAL 3 MONTH), INTERVAL 4 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 24, (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 15 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 25, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 6), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 5 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 26, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 27, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 7 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 28, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 4), DATE_ADD(DATE_SUB(@mes0, INTERVAL 8 MONTH), INTERVAL 3 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 29, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 3), DATE_ADD(DATE_SUB(@mes0, INTERVAL 7 MONTH), INTERVAL 5 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 30, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 10 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 31, (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 5), DATE_SUB(@hoy, INTERVAL 33 DAY), 'migracion', NULL, NULL),
  (@alu0 + 32, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), DATE_SUB(@hoy, INTERVAL 33 DAY), 'migracion', NULL, NULL),
  (@alu0 + 33, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 2), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 34, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 3), DATE_SUB(@hoy, INTERVAL 41 DAY), 'migracion', NULL, NULL),
  (@alu0 + 35, (SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 2), DATE_SUB(@hoy, INTERVAL 41 DAY), 'migracion', NULL, NULL),
  (@alu0 + 36, (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 6), DATE_ADD(DATE_SUB(@mes0, INTERVAL 4 MONTH), INTERVAL 11 DAY), 'ubicacion', NULL, @ins0 + 2),
  (@alu0 + 37, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 1), DATE_SUB(@hoy, INTERVAL 2 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 38, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 7), DATE_SUB(@hoy, INTERVAL 5 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 39, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 2), DATE_SUB(@hoy, INTERVAL 9 DAY), 'ubicacion', NULL, @ins0),
  (@alu0 + 2, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 1), DATE_ADD(DATE_SUB(@mes0, INTERVAL 6 MONTH), INTERVAL 25 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0 + 12, (SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 1), DATE_ADD(DATE_SUB(@mes0, INTERVAL 5 MONTH), INTERVAL 14 DAY), 'ubicacion', NULL, @i_laura),
  (@alu0, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 11), DATE_SUB(@hoy, INTERVAL 48 DAY), 'examen', @sol0, NULL),
  (@alu0 + 1, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 4), DATE_SUB(@hoy, INTERVAL 48 DAY), 'examen', @sol0 + 1, NULL),
  (@alu0 + 15, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), DATE_SUB(@hoy, INTERVAL 33 DAY), 'examen', @sol0 + 4, NULL),
  (@alu0 + 16, (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 7), DATE_SUB(@hoy, INTERVAL 33 DAY), 'examen', @sol0 + 5, NULL),
  (@alu0 + 29, (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 4), DATE_SUB(@hoy, INTERVAL 70 DAY), 'examen', @sol0 + 7, NULL);

-- ======================================================================
-- 16. ASISTENCIAS (ultimas 10 semanas) Y ACCESOS RECHAZADOS
-- ======================================================================
SET @u_rec_cent = @usr0 + 6;
SET @u_rec_nort = @usr0 + 7;
SET @u_rec_poni = @usr0 + 8;
SET @u_rec_sure = @usr0 + 9;
-- Asistencias de los alumnos simulados: una por semana y clase inscrita, ~80 por ciento de asistencia, con algunos retardos,
-- registros manuales y la lista validada por el instructor en las semanas anteriores.
INSERT INTO asistencias (alumno_id, horario_id, sucursal_id, fecha_hora, metodo, registrado_por, validada_instructor)
SELECT t.alumno_id, t.horario_id, t.sucursal_id,
       TIMESTAMP(t.fecha, t.hora_inicio) + INTERVAL (MOD(t.alumno_id * 7 + t.horario_id * 3 + t.n * 5, 41) - 8) MINUTE,
       IF(MOD(t.alumno_id + t.n, 6) = 0, 'manual', 'qr'),
       IF(MOD(t.alumno_id + t.n, 6) = 0,
          CASE t.sucursal_id WHEN @s_cent THEN @u_rec_cent WHEN @s_nort THEN @u_rec_nort WHEN @s_poni THEN @u_rec_poni ELSE @u_rec_sure END, NULL),
       IF(t.fecha < DATE_SUB(@hoy, INTERVAL 7 DAY) OR MOD(t.alumno_id + t.n, 3) = 0, 1, 0)
FROM (
  SELECT i.alumno_id, i.horario_id, h.sucursal_id, h.hora_inicio, i.fecha_inicio, i.fecha_fin, a.estado, w.n,
         DATE_SUB(@hoy, INTERVAL (MOD(WEEKDAY(@hoy) - (h.dia_semana - 1) + 7, 7) + 7 * w.n) DAY) AS fecha
  FROM inscripciones i
  JOIN horarios h ON h.id = i.horario_id
  JOIN alumnos a ON a.id = i.alumno_id
  JOIN (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6
        UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) w
  WHERE i.alumno_id BETWEEN @alu0 AND @alu0 + 39
) t
WHERE t.fecha >= t.fecha_inicio AND (t.fecha_fin IS NULL OR t.fecha <= t.fecha_fin)
  AND TIMESTAMP(t.fecha, t.hora_inicio) <= NOW()
  AND (t.estado = 'activo' OR t.fecha <= DATE_SUB(@hoy, INTERVAL 5 WEEK))
  AND MOD(t.alumno_id * 5 + t.horario_id + t.n * 3, 5) <> 0;
INSERT INTO asistencias (alumno_id, horario_id, sucursal_id, fecha_hora, metodo, registrado_por, validada_instructor) VALUES
  (@alu0, @hor0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL (MOD(WEEKDAY(@hoy) - 0 + 7, 7) + 7) DAY), '18:05:00'), 'qr', NULL, 1),
  (@alu0 + 1, @hor0 + 8, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL (MOD(WEEKDAY(@hoy) - 2 + 7, 7) + 14) DAY), '18:12:00'), 'qr', NULL, 1),
  (@alu0 + 2, @hor0 + 12, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL (MOD(WEEKDAY(@hoy) - 1 + 7, 7) + 7) DAY), '17:20:00'), 'manual', @usr0 + 8, 0);
INSERT INTO accesos_rechazados (alumno_id, horario_id, sucursal_id, fecha_hora, motivo) VALUES
  (@alu0 + 21, @hor0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '18:07:00'), 'no_inscrito'),
  (@alu0 + 8, @hor0, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '17:31:00'), 'adeudo'),
  (@alu0 + 18, @hor0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '18:02:00'), 'adeudo'),
  (@alu0 + 13, @hor0 + 4, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '17:15:00'), 'alumno_baja'),
  (@alu0, @hor0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '18:20:00'), 'visita_rechazada'),
  (@alu0 + 1, @hor0 + 13, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '17:10:00'), 'visita_rechazada'),
  (@alu0, @hor0 + 1, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 11 DAY), '19:05:00'), 'no_inscrito'),
  (@alu0 + 17, @hor0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 15 DAY), '18:40:00'), 'alumno_baja');

-- ======================================================================
-- 17. INSIGNIAS, ACCESORIOS Y AVATARES
-- ======================================================================
INSERT IGNORE INTO insignias (grado_id, nombre, imagen) VALUES
  ((SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 3), 'Cinta amarilla', 'insignias/tkd_03.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5), 'Cinta verde', 'insignias/tkd_05.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 7), 'Cinta azul', 'insignias/tkd_07.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 9), 'Cinta roja', 'insignias/tkd_09.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 10), 'Roja avanzada', 'insignias/tkd_10.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 11), 'Primer dan', 'insignias/tkd_11.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 12), 'Segundo dan', 'insignias/tkd_12.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 2), 'Cinta amarilla Karate', 'insignias/kar_02.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 4), 'Cinta verde Karate', 'insignias/kar_04.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 6), 'Cinta morada Karate', 'insignias/kar_06.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 8), 'Dan Karate', 'insignias/kar_08.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_jj AND orden = 2), 'Cinta azul Jiu-Jitsu', 'insignias/jj_02.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_jj AND orden = 3), 'Cinta morada Jiu-Jitsu', 'insignias/jj_03.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_jud AND orden = 2), 'Cinta amarilla Judo', 'insignias/jud_02.svg'),
  ((SELECT id FROM grados WHERE disciplina_id = @d_box AND orden = 2), 'Boxeador amateur', 'insignias/box_02.svg');
INSERT INTO accesorios (nombre, tipo, imagen, grado_id) VALUES
  ('Banda de entrenamiento', 'cabeza', 'accesorios/banda.svg', NULL),
  ('Casco guerrero', 'cabeza', 'accesorios/casco.svg', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 5)),
  ('Dobok clásico', 'torso', 'accesorios/dobok.svg', NULL),
  ('Dobok negro bordado', 'torso', 'accesorios/dobok_negro.svg', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 11)),
  ('Pantalón de entrenamiento', 'piernas', 'accesorios/pantalon.svg', NULL),
  ('Pantalón de competencia', 'piernas', 'accesorios/pantalon_comp.svg', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 9)),
  ('Calcetas del dojo', 'pies', 'accesorios/calcetas.svg', NULL),
  ('Botas de combate', 'pies', 'accesorios/botas.svg', (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 4)),
  ('Guantes de entrenamiento', 'mano', 'accesorios/guantes.svg', NULL),
  ('Guantes dorados', 'mano', 'accesorios/guantes_oro.svg', (SELECT id FROM grados WHERE disciplina_id = @d_tkd AND orden = 7)),
  ('Fondo dojo tradicional', 'fondo', 'accesorios/fondo_dojo.svg', NULL),
  ('Fondo montaña nevada', 'fondo', 'accesorios/fondo_montana.svg', (SELECT id FROM grados WHERE disciplina_id = @d_kar AND orden = 6));
SET @acc0 = LAST_INSERT_ID();
INSERT INTO avatar_equipo (alumno_id, accesorio_id) VALUES
  (@alu0, @acc0),
  (@alu0, @acc0 + 1),
  (@alu0, @acc0 + 2),
  (@alu0, @acc0 + 4),
  (@alu0, @acc0 + 5),
  (@alu0, @acc0 + 6),
  (@alu0, @acc0 + 9),
  (@alu0 + 1, @acc0 + 2),
  (@alu0 + 1, @acc0 + 4),
  (@alu0 + 1, @acc0 + 6),
  (@alu0 + 1, @acc0 + 8),
  (@alu0 + 2, @acc0 + 1),
  (@alu0 + 2, @acc0 + 4),
  (@alu0 + 2, @acc0 + 6),
  (@alu0 + 2, @acc0 + 8),
  (@alu0 + 2, @acc0 + 10),
  (@alu0 + 3, @acc0),
  (@alu0 + 3, @acc0 + 6),
  (@alu0 + 3, @acc0 + 8),
  (@alu0 + 3, @acc0 + 10),
  (@alu0 + 4, @acc0),
  (@alu0 + 4, @acc0 + 1),
  (@alu0 + 4, @acc0 + 2),
  (@alu0 + 4, @acc0 + 8),
  (@alu0 + 4, @acc0 + 10),
  (@alu0 + 5, @acc0),
  (@alu0 + 5, @acc0 + 10),
  (@alu0 + 6, @acc0),
  (@alu0 + 6, @acc0 + 1),
  (@alu0 + 6, @acc0 + 2),
  (@alu0 + 6, @acc0 + 9),
  (@alu0 + 7, @acc0 + 2),
  (@alu0 + 7, @acc0 + 4),
  (@alu0 + 7, @acc0 + 6),
  (@alu0 + 7, @acc0 + 8),
  (@alu0 + 8, @acc0 + 4),
  (@alu0 + 8, @acc0 + 6),
  (@alu0 + 8, @acc0 + 8),
  (@alu0 + 8, @acc0 + 10),
  (@alu0 + 9, @acc0),
  (@alu0 + 9, @acc0 + 6),
  (@alu0 + 9, @acc0 + 8),
  (@alu0 + 9, @acc0 + 10),
  (@alu0 + 10, @acc0),
  (@alu0 + 10, @acc0 + 8),
  (@alu0 + 10, @acc0 + 10),
  (@alu0 + 11, @acc0),
  (@alu0 + 11, @acc0 + 2),
  (@alu0 + 11, @acc0 + 10),
  (@alu0 + 12, @acc0),
  (@alu0 + 12, @acc0 + 2),
  (@alu0 + 13, @acc0 + 2),
  (@alu0 + 13, @acc0 + 4),
  (@alu0 + 13, @acc0 + 6),
  (@alu0 + 14, @acc0 + 4),
  (@alu0 + 14, @acc0 + 6),
  (@alu0 + 15, @acc0 + 6),
  (@alu0 + 15, @acc0 + 8),
  (@alu0 + 16, @acc0),
  (@alu0 + 16, @acc0 + 1),
  (@alu0 + 16, @acc0 + 2),
  (@alu0 + 16, @acc0 + 8),
  (@alu0 + 16, @acc0 + 10),
  (@alu0 + 17, @acc0),
  (@alu0 + 17, @acc0 + 2),
  (@alu0 + 17, @acc0 + 4),
  (@alu0 + 17, @acc0 + 10),
  (@alu0 + 18, @acc0),
  (@alu0 + 18, @acc0 + 2),
  (@alu0 + 18, @acc0 + 4),
  (@alu0 + 19, @acc0 + 1),
  (@alu0 + 19, @acc0 + 2),
  (@alu0 + 19, @acc0 + 4),
  (@alu0 + 19, @acc0 + 6),
  (@alu0 + 19, @acc0 + 8),
  (@alu0 + 20, @acc0 + 4),
  (@alu0 + 20, @acc0 + 6),
  (@alu0 + 20, @acc0 + 8),
  (@alu0 + 21, @acc0 + 6),
  (@alu0 + 21, @acc0 + 8),
  (@alu0 + 22, @acc0 + 8),
  (@alu0 + 22, @acc0 + 10),
  (@alu0 + 23, @acc0),
  (@alu0 + 23, @acc0 + 10),
  (@alu0 + 24, @acc0),
  (@alu0 + 24, @acc0 + 2),
  (@alu0 + 24, @acc0 + 4),
  (@alu0 + 24, @acc0 + 6),
  (@alu0 + 25, @acc0 + 2),
  (@alu0 + 25, @acc0 + 4),
  (@alu0 + 25, @acc0 + 6),
  (@alu0 + 25, @acc0 + 8);
INSERT INTO avatar_apariencia (alumno_id, piel, peinado, color_pelo, vello, complexion, actualizado) VALUES
  (@alu0, '4', 'largo', 'negro', 'ninguno', 'delgada', NOW() - INTERVAL 74584 MINUTE),
  (@alu0 + 1, '1', 'corto', 'negro', 'ninguno', 'media', NOW() - INTERVAL 32145 MINUTE),
  (@alu0 + 2, '5', 'despeinado', 'azul', 'ninguno', 'media', NOW() - INTERVAL 51109 MINUTE),
  (@alu0 + 3, '5', 'rizado', 'pelirrojo', 'ninguno', 'media', NOW() - INTERVAL 59601 MINUTE),
  (@alu0 + 4, '1', 'coleta', 'pelirrojo', 'ninguno', 'media', NOW() - INTERVAL 45285 MINUTE),
  (@alu0 + 5, '5', 'chongo', 'negro', 'ninguno', 'media', NOW() - INTERVAL 81948 MINUTE),
  (@alu0 + 6, '4', 'largo', 'negro', 'bigote', 'media', NOW() - INTERVAL 53380 MINUTE),
  (@alu0 + 7, '4', 'rapado', 'rubio', 'ninguno', 'robusta', NOW() - INTERVAL 40503 MINUTE),
  (@alu0 + 8, '4', 'corto', 'canoso', 'bigote', 'robusta', NOW() - INTERVAL 1753 MINUTE),
  (@alu0 + 9, '2', 'rapado', 'negro', 'bigote', 'media', NOW() - INTERVAL 83409 MINUTE),
  (@alu0 + 10, '6', 'rizado', 'negro', 'ninguno', 'robusta', NOW() - INTERVAL 33756 MINUTE),
  (@alu0 + 11, '6', 'coleta', 'rubio', 'ninguno', 'robusta', NOW() - INTERVAL 32321 MINUTE),
  (@alu0 + 12, '4', 'chongo', 'canoso', 'ninguno', 'delgada', NOW() - INTERVAL 59336 MINUTE),
  (@alu0 + 13, '2', 'largo', 'castaño', 'ninguno', 'media', NOW() - INTERVAL 40361 MINUTE),
  (@alu0 + 14, '6', 'rapado', 'pelirrojo', 'ninguno', 'media', NOW() - INTERVAL 56950 MINUTE),
  (@alu0 + 15, '3', 'corto', 'azul', 'ninguno', 'media', NOW() - INTERVAL 67223 MINUTE),
  (@alu0 + 16, '3', 'despeinado', 'negro', 'ninguno', 'robusta', NOW() - INTERVAL 2389 MINUTE),
  (@alu0 + 17, '4', 'rizado', 'rubio', 'ninguno', 'robusta', NOW() - INTERVAL 20192 MINUTE),
  (@alu0 + 18, '6', 'despeinado', 'azul', 'ninguno', 'robusta', NOW() - INTERVAL 31571 MINUTE),
  (@alu0 + 19, '1', 'chongo', 'azul', 'ninguno', 'media', NOW() - INTERVAL 36717 MINUTE),
  (@alu0 + 20, '6', 'largo', 'canoso', 'ninguno', 'media', NOW() - INTERVAL 63796 MINUTE),
  (@alu0 + 21, '4', 'rapado', 'rubio', 'ninguno', 'media', NOW() - INTERVAL 67997 MINUTE),
  (@alu0 + 22, '5', 'corto', 'negro', 'ninguno', 'delgada', NOW() - INTERVAL 63875 MINUTE),
  (@alu0 + 23, '6', 'despeinado', 'negro', 'ninguno', 'media', NOW() - INTERVAL 10638 MINUTE),
  (@alu0 + 24, '6', 'rizado', 'negro', 'ninguno', 'delgada', NOW() - INTERVAL 40087 MINUTE),
  (@alu0 + 25, '1', 'coleta', 'castaño', 'ninguno', 'media', NOW() - INTERVAL 34996 MINUTE),
  (@alu0 + 26, '6', 'chongo', 'castaño', 'ninguno', 'media', NOW() - INTERVAL 25714 MINUTE),
  (@alu0 + 27, '5', 'rapado', 'negro', 'ninguno', 'delgada', NOW() - INTERVAL 18812 MINUTE),
  (@alu0 + 28, '5', 'rapado', 'canoso', 'ninguno', 'media', NOW() - INTERVAL 36830 MINUTE),
  (@alu0 + 29, '4', 'corto', 'negro', 'ninguno', 'media', NOW() - INTERVAL 22337 MINUTE);

-- ======================================================================
-- 18b. OPCIONAL - MARCA, PASARELA DE PAGO Y FACTURACION (filas unicas que ya existen: se llenan con ON DUPLICATE KEY UPDATE)
-- ======================================================================
-- OPCIONAL (1/3) Marca blanca: nombre, tema personalizado, fuentes y region.
INSERT INTO marca (id, nombre, lema, tema, color_primario, color_fondo, fuente, fuente_nombre, idioma, moneda, zona_horaria, pais, actualizado, actualizado_por)
VALUES (1, 'Dojo Kaizen', 'Respeto, disciplina y constancia', 'personalizado', '#C0392B', '#1B1F2A', 'poppins', 'oswald', 'es-MX', 'MXN', 'America/Mexico_City', 'MX', NOW(), @u_admin)
ON DUPLICATE KEY UPDATE nombre = VALUES(nombre), lema = VALUES(lema), tema = VALUES(tema), color_primario = VALUES(color_primario), color_fondo = VALUES(color_fondo),
  fuente = VALUES(fuente), fuente_nombre = VALUES(fuente_nombre), idioma = VALUES(idioma), moneda = VALUES(moneda), zona_horaria = VALUES(zona_horaria),
  pais = VALUES(pais), actualizado = VALUES(actualizado), actualizado_por = VALUES(actualizado_por);
-- Logos de la marca (SVG de ejemplo). INSERT IGNORE: no pisa los que ya hayas subido.
INSERT IGNORE INTO marca_imagenes (tipo, mime, datos, actualizado) VALUES
  ('logo', 'image/svg+xml', '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><rect width="256" height="256" rx="48" fill="#FFFFFF"/><circle cx="128" cy="128" r="84" fill="none" stroke="#C0392B" stroke-width="10"/><text x="128" y="160" font-family="Arial, sans-serif" font-size="96" font-weight="700" text-anchor="middle" fill="#C0392B">道</text></svg>', NOW()),
  ('logo_oscuro', 'image/svg+xml', '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><rect width="256" height="256" rx="48" fill="#1B1F2A"/><circle cx="128" cy="128" r="84" fill="none" stroke="#F5F5F5" stroke-width="10"/><text x="128" y="160" font-family="Arial, sans-serif" font-size="96" font-weight="700" text-anchor="middle" fill="#F5F5F5">道</text></svg>', NOW()),
  ('icono', 'image/svg+xml', '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><rect width="256" height="256" rx="48" fill="#C0392B"/><circle cx="128" cy="128" r="84" fill="none" stroke="#FFFFFF" stroke-width="10"/><text x="128" y="160" font-family="Arial, sans-serif" font-size="96" font-weight="700" text-anchor="middle" fill="#FFFFFF">K</text></svg>', NOW());
-- OPCIONAL (2/3) Mercado Pago en modo PRUEBA con credenciales FICTICIAS (el cobro se simula dentro del sistema).
-- Los valores "cifrados" son texto de relleno: el sistema los marcara como ilegibles hasta que captures tus llaves reales.
INSERT INTO pasarela_config (id, proveedor, modo, public_key, access_token_cifrado, webhook_secret_cifrado, url_publica, actualizado, actualizado_por)
VALUES (1, 'mercadopago', 'prueba', 'TEST-00000000-0000-0000-0000-simulacion00', 'U0lNVUxBQ0lPTi1OTy1FUy1VTkEtTExBVkUtUkVBTC0wMDAwMDAwMDAwMDA=',
        'U0lNVUxBQ0lPTi1XRUJIT09LLVNFQ1JFVE8tMDAwMDAwMDAwMDAwMDAwMA==', 'https://dojo-simulado.example.com', NOW(), @u_admin)
ON DUPLICATE KEY UPDATE proveedor = VALUES(proveedor), modo = VALUES(modo), public_key = VALUES(public_key), access_token_cifrado = VALUES(access_token_cifrado),
  webhook_secret_cifrado = VALUES(webhook_secret_cifrado), url_publica = VALUES(url_publica), actualizado = VALUES(actualizado), actualizado_por = VALUES(actualizado_por);
-- OPCIONAL (3/3) Facturacion en modo PRUEBA (CFDI simulados en el sistema; no se timbra nada). Usuario/contrasena de Facturama ficticios.
INSERT INTO facturacion_config (id, modo, usuario, password_cifrado, serie, iva, clave_sat, permitir_app, plazo_dias, actualizado, actualizado_por)
VALUES (1, 'prueba', 'sim_facturama', 'U0lNVUxBQ0lPTi1QQVNTV09SRC1GQUNUVVJBTUEtMDAwMDAwMDAwMDAwMDA=', 'F', 'incluido', '01010101', 1, 30, NOW(), @u_admin)
ON DUPLICATE KEY UPDATE modo = VALUES(modo), usuario = VALUES(usuario), password_cifrado = VALUES(password_cifrado), serie = VALUES(serie), iva = VALUES(iva),
  clave_sat = VALUES(clave_sat), permitir_app = VALUES(permitir_app), plazo_dias = VALUES(plazo_dias), actualizado = VALUES(actualizado), actualizado_por = VALUES(actualizado_por);
INSERT IGNORE INTO sistema_estado (clave, valor, actualizado) VALUES
  ('avisos_revision', NULL, NOW() - INTERVAL 20 MINUTE),
  ('sim_carga', 'Datos de simulacion cargados con 001_datos_simulados.sql (borrar esta fila no afecta al sistema).', NOW());

-- ======================================================================
-- 18. NOTIFICACIONES
-- ======================================================================
INSERT INTO plantillas_notificacion (evento, canal, asunto, cuerpo, titulo, activa) VALUES
  ('aviso_cobro', 'email', 'Tu mensualidad vence pronto', 'Hola {responsable}, la mensualidad de {alumno} vence el {fecha}. Puedes pagar en la sucursal o en línea.', NULL, 1),
  ('aviso_cobro', 'whatsapp', NULL, 'Hola {responsable}, te recordamos que la mensualidad de {alumno} vence el {fecha}. Dojo OS', NULL, 1),
  ('pago_vencido', 'sms', NULL, 'Dojo OS: la mensualidad de {alumno} está vencida. Pasa a recepción para ponerte al corriente.', NULL, 0),
  ('recibo_pago', 'email', 'Recibo de pago {folio}', 'Gracias por tu pago. Adjuntamos el recibo {folio} por ${monto}.', NULL, 1),
  ('pago_rechazado', 'app', NULL, 'No pudimos procesar tu pago: {motivo}. Puedes reintentarlo desde la app.', 'No pudimos procesar tu pago', 1),
  ('examen_autorizado', 'email', 'Examen autorizado', '{alumno} fue autorizado para el examen del {fecha}. El derecho de examen se cobra en caja.', NULL, 1),
  ('elegible_examen', 'whatsapp', NULL, '{alumno} cumple los criterios para solicitar el examen de grado. Habla con su instructor.', NULL, 1),
  ('bienvenida', 'email', 'Bienvenido a Dojo OS', 'Bienvenido {alumno}. Tu matrícula es {matricula}. Respeto, disciplina y constancia.', NULL, 1),
  ('recordatorio_clase', 'app', NULL, 'Mañana tienes clase a las {hora}. ¡Te esperamos!', 'Mañana tienes clase', 0);
SET @pln0 = LAST_INSERT_ID();
INSERT INTO notificaciones (clave, persona_id, sucursal_id, plantilla_id, titulo, telefono, mensaje, fecha_programada, fecha_envio, estado, motivo, referencia_tabla, referencia_id, leida, enviada_por) VALUES
  (NULL, @p_al + 6, @s_cent, @pln0, NULL, NULL, 'Hola Luis, la mensualidad de Luis Vázquez vence el día 23. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 6, NULL, NULL),
  (NULL, @p_al + 7, @s_cent, @pln0 + 1, NULL, '5586356081', 'Hola Mateo, la mensualidad de Mateo García vence el día 26. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 7, NULL, @usr0 + 6),
  (NULL, @p_re, @s_cent, @pln0 + 2, NULL, '5634005763', 'Dojo OS: la mensualidad de Ana López está vencida. Pasa a recepción para ponerte al corriente.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 3, NULL, NULL),
  (NULL, @p_re + 1, @s_cent, @pln0 + 3, NULL, NULL, 'Gracias por tu pago. Adjuntamos tu recibo.', TIMESTAMP(DATE_ADD(@hoy, INTERVAL 2 DAY), '09:00:00'), NULL, 'programada', NULL, 'pagos', @pag0 + 29, NULL, NULL),
  (NULL, @p_al + 8, @s_cent, @pln0 + 7, NULL, NULL, 'Bienvenido Luis Reyes. Respeto, disciplina y constancia.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 8, NULL, NULL),
  (NULL, @p_al + 9, @s_cent, @pln0 + 6, NULL, '5623669004', 'Santiago Cruz cumple los criterios para solicitar el examen de grado. Habla con su instructor.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 15 DAY), '09:00:00'), NULL, 'fallida', NULL, 'alumnos', @alu0 + 9, NULL, NULL),
  (NULL, @p_al + 10, @s_cent, @pln0, NULL, NULL, 'Hola Diana, la mensualidad de Diana Flores vence el día 16. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 18 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 18 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 10, NULL, NULL),
  (NULL, @p_al + 11, @s_cent, @pln0 + 1, NULL, '3356089459', 'Hola Fernanda, la mensualidad de Fernanda López vence el día 14. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 21 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 21 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 11, NULL, @usr0 + 6),
  (NULL, @p_al + 12, @s_cent, @pln0 + 2, NULL, '5626681574', 'Dojo OS: la mensualidad de Andrea Ramírez está vencida. Pasa a recepción para ponerte al corriente.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 24 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 24 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 12, NULL, NULL),
  (NULL, @p_al + 15, @s_nort, @pln0 + 3, NULL, NULL, 'Gracias por tu pago. Adjuntamos tu recibo.', TIMESTAMP(DATE_ADD(@hoy, INTERVAL 2 DAY), '09:00:00'), NULL, 'programada', NULL, 'pagos', @pag0 + 68, NULL, NULL),
  (NULL, @p_re + 2, @s_nort, @pln0 + 7, NULL, NULL, 'Bienvenido Natalia Rodríguez. Respeto, disciplina y constancia.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 30 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 30 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 18, NULL, NULL),
  (NULL, @p_re + 3, @s_nort, @pln0 + 8, 'Mañana tienes clase', NULL, 'Mañana tienes clase. ¡Te esperamos!', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '09:00:00'), NULL, 'fallida', NULL, NULL, NULL, NULL, NULL),
  (NULL, @p_re + 4, @s_nort, @pln0, NULL, NULL, 'Hola Andrea, la mensualidad de Iker Gutiérrez vence el día 4. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 36 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 36 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 22, NULL, NULL),
  (NULL, @p_al + 21, @s_nort, @pln0 + 1, NULL, '5691734105', 'Hola Renata, la mensualidad de Renata Peña vence el día 25. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 39 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 39 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 21, NULL, @usr0 + 7),
  (NULL, @p_al + 23, @s_nort, @pln0 + 2, NULL, '5647151506', 'Dojo OS: la mensualidad de Andrea Gutiérrez está vencida. Pasa a recepción para ponerte al corriente.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 23, NULL, NULL),
  (NULL, @p_al + 24, @s_nort, @pln0 + 3, NULL, NULL, 'Gracias por tu pago. Adjuntamos tu recibo.', TIMESTAMP(DATE_ADD(@hoy, INTERVAL 2 DAY), '09:00:00'), NULL, 'programada', NULL, 'pagos', @pag0 + 112, NULL, NULL),
  (NULL, @p_re + 5, @s_poni, @pln0 + 7, NULL, NULL, 'Bienvenido Daniela Castillo. Respeto, disciplina y constancia.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 26, NULL, NULL),
  (NULL, @p_re + 6, @s_poni, @pln0 + 6, NULL, '5531692509', 'María Ortiz cumple los criterios para solicitar el examen de grado. Habla con su instructor.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 11 DAY), '09:00:00'), NULL, 'fallida', NULL, 'alumnos', @alu0 + 28, NULL, NULL),
  (NULL, @p_re + 7, @s_poni, @pln0, NULL, NULL, 'Hola Fernanda, la mensualidad de Diego Núñez vence el día 11. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 14 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 14 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 30, NULL, NULL),
  (NULL, @p_al + 25, @s_poni, @pln0 + 1, NULL, '8134211989', 'Hola Diana, la mensualidad de Diana Guerrero vence el día 6. Puedes pagar en la sucursal.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 17 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 17 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 25, NULL, @usr0 + 8),
  (NULL, @p_al + 29, @s_poni, @pln0 + 2, NULL, '5589571342', 'Dojo OS: la mensualidad de Gabriela Ramírez está vencida. Pasa a recepción para ponerte al corriente.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 20 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 20 DAY), '09:00:05'), 'enviada', NULL, 'alumnos', @alu0 + 29, NULL, NULL),
  (NULL, @p_re + 8, @s_sure, @pln0 + 3, NULL, NULL, 'Gracias por tu pago. Adjuntamos tu recibo.', TIMESTAMP(DATE_ADD(@hoy, INTERVAL 2 DAY), '09:00:00'), NULL, 'programada', NULL, 'pagos', @pag0 + 146, NULL, NULL),
  (NULL, @p_al + 6, @s_cent, @pln0 + 5, NULL, NULL, 'Jimena fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 9, NULL, NULL),
  (NULL, @p_re, @s_cent, @pln0 + 5, NULL, NULL, 'Héctor fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 10, NULL, NULL),
  (NULL, @p_re + 1, @s_cent, @pln0 + 5, NULL, NULL, 'José fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 11, NULL, NULL),
  (NULL, @p_al + 6, @s_cent, @pln0 + 5, NULL, NULL, 'Luis fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 12, NULL, NULL),
  (NULL, @p_al + 7, @s_cent, @pln0 + 5, NULL, NULL, 'Ana fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 14, NULL, NULL),
  (NULL, @p_al + 8, @s_cent, @pln0 + 5, NULL, NULL, 'Luis fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 18, NULL, NULL),
  (NULL, @p_re + 3, @s_nort, @pln0 + 5, NULL, NULL, 'Gabriela fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 20, NULL, NULL),
  (NULL, @p_al + 15, @s_nort, @pln0 + 5, NULL, NULL, 'Daniel fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 21, NULL, NULL),
  (NULL, @p_al + 24, @s_nort, @pln0 + 5, NULL, NULL, 'Gabriela fue autorizado para el examen. El derecho de examen se cobra en caja.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:00:04'), 'enviada', NULL, 'solicitudes_examen', @sol0 + 23, NULL, NULL),
  (NULL, @p_al + 15, @s_nort, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 151, NULL, NULL),
  (NULL, @p_re + 4, @s_nort, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 152, NULL, NULL),
  (NULL, @p_al + 25, @s_poni, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 155, NULL, NULL),
  (NULL, @p_al + 9, @s_cent, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 150, NULL, NULL),
  (NULL, @p_re + 5, @s_poni, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 154, NULL, NULL),
  (NULL, @p_re, @s_cent, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 180, NULL, NULL),
  (NULL, @p_re + 5, @s_poni, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 153, NULL, NULL),
  (NULL, @p_re, @s_cent, @pln0 + 4, 'No pudimos procesar tu pago', NULL, 'No pudimos procesar tu pago. Puedes reintentarlo desde la app.', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '08:00:02'), 'enviada', NULL, 'pagos', @pag0 + 149, NULL, NULL),
  (CONCAT('pv:', @res0 + 2, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:wa'), @p_re, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'whatsapp'), NULL, '5634005763', 'Hola Alondra, te recordamos que la mensualidad de Ana (diciembre 2026) por $1,700.00 vence el 27 de diciembre. Puedes pagar en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'responsables_pago', @res0 + 2, NULL, @usr0 + 6),
  (CONCAT('vc:', @res0 + 4, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), ':wa'), @p_al + 8, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'whatsapp'), NULL, '5595961234', 'Hola Luis. La mensualidad de Luis (noviembre 2026) venció el 17 de noviembre; lo vencido suma $1,700.00. Mientras esté vencida no podrá pasar a clase. Puedes pagar en recepción o desde la app. - Dojo Kaizen', NOW() - INTERVAL 25 MINUTE, NULL, 'programada', NULL, 'responsables_pago', @res0 + 4, NULL, NULL),
  (CONCAT('vc:', @res0 + 6, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), ':wa'), @p_al + 10, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'whatsapp'), NULL, '5541594442', 'Hola Diana. La mensualidad de Diana (noviembre 2026) venció el 16 de noviembre; lo vencido suma $850.00. Mientras esté vencida no podrá pasar a clase. Puedes pagar en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:05:00'), 'omitida', 'vencido', 'responsables_pago', @res0 + 6, NULL, NULL),
  (CONCAT('pv:', @res0 + 8, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:wa'), @p_al + 12, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'whatsapp'), NULL, '5626681574', 'Hola Andrea, te recordamos que la mensualidad de Andrea (diciembre 2026) por $850.00 vence el 15 de diciembre. Puedes pagar en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'responsables_pago', @res0 + 8, NULL, @usr0 + 6),
  (CONCAT('vc:', @res0 + 10, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 2 MONTH), '%Y-%m'), ':wa'), @p_re + 2, @s_nort, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'whatsapp'), NULL, '5531471175', 'Hola María. La mensualidad de Natalia (octubre 2026) venció el 5 de octubre; lo vencido suma $2,550.00. Mientras esté vencida no podrá pasar a clase. Puedes pagar en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '09:00:00') + INTERVAL 4 SECOND, 'omitida', 'recepcion', 'responsables_pago', @res0 + 10, NULL, NULL),
  (CONCAT('pv:', @res0 + 14, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:wa'), @p_al + 23, @s_nort, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'whatsapp'), NULL, '5647151506', 'Hola Andrea, te recordamos que la mensualidad de Andrea (diciembre 2026) por $850.00 vence el 5 de diciembre. Puedes pagar en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00') + INTERVAL 4 SECOND, 'omitida', 'ya_no_aplica', 'responsables_pago', @res0 + 14, NULL, NULL),
  (CONCAT('vc:', @res0 + 18, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), ':wa'), @p_re + 7, @s_poni, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'whatsapp'), NULL, '8101324451', 'Hola Fernanda. La mensualidad de Diego (noviembre 2026) venció el 11 de noviembre; lo vencido suma $850.00. Mientras esté vencida no podrá pasar a clase. Puedes pagar en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'responsables_pago', @res0 + 18, NULL, @usr0 + 8),
  (CONCAT('pv:', @res0 + 20, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:wa'), @p_al + 29, @s_poni, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'whatsapp'), NULL, '5589571342', 'Hola Gabriela, te recordamos que la mensualidad de Gabriela (diciembre 2026) por $850.00 vence el 6 de diciembre. Puedes pagar en recepción o desde la app. - Dojo Kaizen', NOW() - INTERVAL 25 MINUTE, NULL, 'programada', NULL, 'responsables_pago', @res0 + 20, NULL, NULL),
  (CONCAT('au:', @alu0, ':', DATE_SUB(@hoy, INTERVAL 15 DAY), ':', @p_al + 6, ':wa'), @p_al + 6, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'ausencia' AND canal = 'whatsapp'), NULL, '5678223104', 'Hola Luis, te extrañamos. Jimena lleva 15 días sin venir a clase. ¿Todo bien? Aquí lo esperamos en Sucursal Centro. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'alumnos', @alu0, NULL, @usr0 + 6),
  (CONCAT('au:', @alu0 + 1, ':', DATE_SUB(@hoy, INTERVAL 16 DAY), ':', @p_al + 6, ':wa'), @p_al + 6, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'ausencia' AND canal = 'whatsapp'), NULL, '5678223104', 'Hola Luis, te extrañamos. Camila lleva 16 días sin venir a clase. ¿Todo bien? Aquí lo esperamos en Sucursal Centro. - Dojo Kaizen', NOW() - INTERVAL 25 MINUTE, NULL, 'programada', NULL, 'alumnos', @alu0 + 1, NULL, NULL),
  (CONCAT('au:', @alu0 + 2, ':', DATE_SUB(@hoy, INTERVAL 17 DAY), ':', @p_al + 7, ':wa'), @p_al + 7, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'ausencia' AND canal = 'whatsapp'), NULL, '5586356081', 'Hola Mateo, te extrañamos. Ana lleva 17 días sin venir a clase. ¿Todo bien? Aquí lo esperamos en Sucursal Centro. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'alumnos', @alu0 + 2, NULL, @usr0 + 6),
  (CONCAT('au:', @alu0 + 5, ':', DATE_SUB(@hoy, INTERVAL 18 DAY), ':', @p_re + 1, ':wa'), @p_re + 1, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'ausencia' AND canal = 'whatsapp'), NULL, '5509600582', 'Hola Diana, te extrañamos. José lleva 18 días sin venir a clase. ¿Todo bien? Aquí lo esperamos en Sucursal Centro. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '09:00:00') + INTERVAL 4 SECOND, 'omitida', 'recepcion', 'alumnos', @alu0 + 5, NULL, NULL),
  (CONCAT('ex:', @sol0 + 9, ':', @p_al + 6, ':wa'), @p_al + 6, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'examen_autorizado' AND canal = 'whatsapp'), NULL, '5678223104', '¡Felicidades! El instructor autorizó a Jimena para su examen a su siguiente grado el el día del examen. Costo: $450.00; puedes pagarlo en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'solicitudes_examen', @sol0 + 9, NULL, @usr0 + 6),
  (CONCAT('ex:', @sol0 + 12, ':', @p_al + 6, ':wa'), @p_al + 6, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'examen_autorizado' AND canal = 'whatsapp'), NULL, '5678223104', '¡Felicidades! El instructor autorizó a Luis para su examen a su siguiente grado el el día del examen. Costo: $450.00; puedes pagarlo en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'solicitudes_examen', @sol0 + 12, NULL, @usr0 + 6),
  (CONCAT('ex:', @sol0 + 14, ':', @p_al + 7, ':wa'), @p_al + 7, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'examen_autorizado' AND canal = 'whatsapp'), NULL, '5586356081', '¡Felicidades! El instructor autorizó a Ana para su examen a su siguiente grado el el día del examen. Costo: $450.00; puedes pagarlo en recepción o desde la app. - Dojo Kaizen', NOW() - INTERVAL 25 MINUTE, NULL, 'programada', NULL, 'solicitudes_examen', @sol0 + 14, NULL, NULL),
  (CONCAT('ex:', @sol0 + 21, ':', @p_al + 15, ':wa'), @p_al + 15, @s_nort, (SELECT id FROM plantillas_notificacion WHERE evento = 'examen_autorizado' AND canal = 'whatsapp'), NULL, '3351707916', '¡Felicidades! El instructor autorizó a Daniel para su examen a su siguiente grado el el día del examen. Costo: $450.00; puedes pagarlo en recepción o desde la app. - Dojo Kaizen', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '09:00:00') + INTERVAL 4 SECOND, 'omitida', 'ya_no_aplica', 'solicitudes_examen', @sol0 + 21, NULL, NULL),
  (CONCAT('pv:', @res0 + 2, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:app'), @p_re, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'app'), 'Tu mensualidad vence pronto', NULL, 'La mensualidad de Ana (noviembre 2026) por $850.00 vence el 27 de noviembre. Puedes pagarla desde aquí.
[/app/pagar]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'responsables_pago', @res0 + 2, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '09:00:00') + INTERVAL 20 MINUTE, NULL),
  (CONCAT('vc:', @res0 + 2, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), ':app'), @p_re, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'app'), 'Tienes un pago vencido', NULL, 'La mensualidad de Ana (noviembre 2026) venció el 27 de noviembre. Lo vencido suma $850.00. Mientras esté vencida, la tableta no deja pasar a clase.
[/app/pagar]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'responsables_pago', @res0 + 2, NULL, NULL),
  (CONCAT('au:', @alu0 + 3, ':', DATE_SUB(@hoy, INTERVAL 21 DAY), ':', @p_re, ':app'), @p_re, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'ausencia' AND canal = 'app'), 'Te extrañamos', NULL, 'Ana lleva 16 días sin venir a clase. ¡Aquí te esperamos!
[/app/]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'alumnos', @alu0 + 3, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '09:00:00') + INTERVAL 20 MINUTE, NULL),
  (CONCAT('pv:', @res0 + 3, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:app'), @p_re + 1, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'app'), 'Tu mensualidad vence pronto', NULL, 'La mensualidad de José (octubre 2026) por $850.00 vence el 19 de octubre. Puedes pagarla desde aquí.
[/app/pagar]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 20 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 20 DAY), '09:00:00') + INTERVAL 4 SECOND, 'omitida', 'ya_no_aplica', 'responsables_pago', @res0 + 3, NULL, NULL),
  (CONCAT('vc:', @res0 + 3, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), ':app'), @p_re + 1, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'app'), 'Tienes un pago vencido', NULL, 'La mensualidad de José (octubre 2026) venció el 19 de octubre. Lo vencido suma $850.00. Mientras esté vencida, la tableta no deja pasar a clase.
[/app/pagar]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'responsables_pago', @res0 + 3, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '09:00:00') + INTERVAL 20 MINUTE, NULL),
  (CONCAT('vc:', @res0 + 10, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), ':app'), @p_re + 2, @s_nort, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'app'), 'Tienes un pago vencido', NULL, 'La mensualidad de Natalia (noviembre 2026) venció el 5 de noviembre. Lo vencido suma $850.00. Mientras esté vencida, la tableta no deja pasar a clase.
[/app/pagar]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '09:00:00') + INTERVAL 4 SECOND, 'fallida', NULL, 'responsables_pago', @res0 + 10, NULL, NULL),
  (CONCAT('pv:', @res0 + 10, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:app'), @p_re + 2, @s_nort, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'app'), 'Tu mensualidad vence pronto', NULL, 'La mensualidad de Natalia (septiembre 2026) por $850.00 vence el 5 de septiembre. Puedes pagarla desde aquí.
[/app/pagar]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 15 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 15 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'responsables_pago', @res0 + 10, NULL, NULL),
  (CONCAT('vc:', @res0 + 11, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 1 MONTH), '%Y-%m'), ':app'), @p_re + 3, @s_nort, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_vencido' AND canal = 'app'), 'Tienes un pago vencido', NULL, 'La mensualidad de Gabriela (noviembre 2026) venció el 17 de noviembre. Lo vencido suma $850.00. Mientras esté vencida, la tableta no deja pasar a clase.
[/app/pagar]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '09:00:00') + INTERVAL 4 SECOND, 'omitida', 'sin_celular', 'responsables_pago', @res0 + 11, NULL, NULL),
  (CONCAT('pv:', @res0 + 11, ':', DATE_FORMAT(DATE_SUB(@mes0, INTERVAL 0 MONTH), '%Y-%m'), ':3:app'), @p_re + 3, @s_nort, (SELECT id FROM plantillas_notificacion WHERE evento = 'pago_por_vencer' AND canal = 'app'), 'Tu mensualidad vence pronto', NULL, 'La mensualidad de Gabriela (noviembre 2026) por $850.00 vence el 17 de noviembre. Puedes pagarla desde aquí.
[/app/pagar]', NOW() - INTERVAL 25 MINUTE, NULL, 'programada', NULL, 'responsables_pago', @res0 + 11, NULL, NULL),
  (CONCAT('ex:', @alu0 + 8, ':', DATE_SUB(@hoy, INTERVAL 8 DAY), ':', @p_al + 8, ':a:app'), @p_al + 8, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'examen_autorizado' AND canal = 'app'), '¡Examen autorizado!', NULL, 'El instructor autorizó a Luis para su examen a su siguiente grado el el día del examen. Costo: $450.00.
[/app/]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 5 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 5 DAY), '09:00:00') + INTERVAL 4 SECOND, 'omitida', 'sin_celular', 'alumnos', @alu0 + 8, NULL, NULL),
  (CONCAT('au:', @alu0 + 8, ':', DATE_SUB(@hoy, INTERVAL 3 DAY), ':', @p_al + 8, ':a:app'), @p_al + 8, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'ausencia' AND canal = 'app'), 'Te extrañamos', NULL, 'Luis lleva 14 días sin venir a clase. ¡Aquí te esperamos!
[/app/]', NOW() - INTERVAL 25 MINUTE, NULL, 'programada', NULL, 'alumnos', @alu0 + 8, NULL, NULL),
  (CONCAT('ex:', @alu0 + 10, ':', DATE_SUB(@hoy, INTERVAL 6 DAY), ':', @p_al + 10, ':a:app'), @p_al + 10, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'examen_autorizado' AND canal = 'app'), '¡Examen autorizado!', NULL, 'El instructor autorizó a Diana para su examen a su siguiente grado el el día del examen. Costo: $450.00.
[/app/]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00') + INTERVAL 4 SECOND, 'enviada', NULL, 'alumnos', @alu0 + 10, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '09:00:00') + INTERVAL 20 MINUTE, NULL),
  (CONCAT('au:', @alu0 + 10, ':', DATE_SUB(@hoy, INTERVAL 4 DAY), ':', @p_al + 10, ':a:app'), @p_al + 10, @s_cent, (SELECT id FROM plantillas_notificacion WHERE evento = 'ausencia' AND canal = 'app'), 'Te extrañamos', NULL, 'Diana lleva 21 días sin venir a clase. ¡Aquí te esperamos!
[/app/]', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00'), TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '09:00:00') + INTERVAL 4 SECOND, 'fallida', NULL, 'alumnos', @alu0 + 10, NULL, NULL);

-- ======================================================================
-- 19. BITACORA DE AUDITORIA
-- ======================================================================

-- ======================================================================
-- 20. IMPORTACIONES Y EXPORTACIONES
-- ======================================================================
INSERT INTO importaciones (usuario_id, tipo, entidad, formato, archivo, fecha, filas_ok, filas_error, estado) VALUES
  (@u_admin, 'importacion', 'alumnos', 'csv', 'alumnos_poniente_nov.csv', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 25 DAY), '10:00:00'), 2, 0, 'completada'),
  (@usr0 + 5, 'importacion', 'alumnos', 'xlsx', 'alumnos_sur_dic.xlsx', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '10:00:00'), 2, 3, 'con_errores'),
  (@u_admin, 'importacion', 'alumnos', 'csv', 'alumnos_oriente.csv', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 70 DAY), '09:00:00'), 6, 0, 'revertida'),
  (@u_laura, 'importacion', 'alumnos', 'csv', 'alumnos_norte_prueba.csv', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '08:30:00'), 0, 0, 'procesando'),
  (@u_admin, 'exportacion', 'alumnos', 'csv', 'export_alumnos.csv', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 5 DAY), '17:00:00'), 40, 0, 'completada'),
  (@u_admin, 'exportacion', 'base_completa', 'json', 'respaldo_dojo.json', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '23:30:00'), 1200, 0, 'completada'),
  (@u_admin, 'exportacion', 'horarios', 'xlsx', 'horarios_2026.xlsx', TIMESTAMP(DATE_SUB(@hoy, INTERVAL 15 DAY), '12:00:00'), 25, 0, 'completada'),
  (@u_admin, 'datos_prueba', 'base_completa', 'sql', 'carga_simulada.sql', NOW(), 2253, 0, 'completada');
SET @imp0 = LAST_INSERT_ID();
INSERT INTO bitacora (usuario_id, sucursal_id, fecha_hora, accion, tabla, registro_id, campo, valor_anterior, valor_nuevo, ip) VALUES
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 210 DAY), '10:00:00'), 'alta', 'alumnos', @alu0, 'matricula', NULL, 'SIM-001', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 210 DAY), '10:01:00'), 'alta', 'alumnos', @alu0 + 1, 'matricula', NULL, 'SIM-002', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 180 DAY), '10:02:00'), 'alta', 'alumnos', @alu0 + 2, 'matricula', NULL, 'SIM-003', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 180 DAY), '10:03:00'), 'alta', 'alumnos', @alu0 + 3, 'matricula', NULL, 'SIM-004', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 180 DAY), '10:04:00'), 'alta', 'alumnos', @alu0 + 4, 'matricula', NULL, 'SIM-005', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 240 DAY), '10:05:00'), 'alta', 'alumnos', @alu0 + 5, 'matricula', NULL, 'SIM-006', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 210 DAY), '10:06:00'), 'alta', 'alumnos', @alu0 + 6, 'matricula', NULL, 'SIM-007', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 180 DAY), '10:07:00'), 'alta', 'alumnos', @alu0 + 7, 'matricula', NULL, 'SIM-008', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 300 DAY), '10:08:00'), 'alta', 'alumnos', @alu0 + 8, 'matricula', NULL, 'SIM-009', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '10:09:00'), 'alta', 'alumnos', @alu0 + 9, 'matricula', NULL, 'SIM-010', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '10:10:00'), 'alta', 'alumnos', @alu0 + 10, 'matricula', NULL, 'SIM-011', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 180 DAY), '10:11:00'), 'alta', 'alumnos', @alu0 + 11, 'matricula', NULL, 'SIM-012', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '10:12:00'), 'alta', 'alumnos', @alu0 + 12, 'matricula', NULL, 'SIM-013', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 240 DAY), '10:13:00'), 'alta', 'alumnos', @alu0 + 13, 'matricula', NULL, 'SIM-014', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 35 DAY), '12:00:00'), 'cambio', 'alumnos', @alu0 + 13, 'estado', 'activo', 'baja', '10.0.0.8'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 35 DAY), '12:00:00'), 'cambio', 'alumnos', @alu0 + 17, 'estado', 'activo', 'baja', '10.0.0.8'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 35 DAY), '12:00:00'), 'cambio', 'alumnos', @alu0 + 28, 'estado', 'activo', 'baja', '10.0.0.8'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 28 DAY), '13:30:00'), 'cambio', 'alumnos', @alu0 + 14, 'estado', 'activo', 'suspendido', '10.0.0.8'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 28 DAY), '13:30:00'), 'cambio', 'alumnos', @alu0 + 20, 'estado', 'activo', 'suspendido', '10.0.0.8'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 28 DAY), '13:30:00'), 'cambio', 'alumnos', @alu0 + 26, 'estado', 'activo', 'suspendido', '10.0.0.8'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 300 DAY), '09:00:00'), 'cambio', 'precios', (SELECT id FROM precios WHERE concepto_id = @c_mens AND sucursal_id IS NULL AND vigente_hasta = '2026-01-01' ORDER BY id LIMIT 1), 'monto', '780.00', '850.00', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 300 DAY), '09:01:00'), 'alta', 'precios', (SELECT id FROM precios WHERE concepto_id = @c_mens AND sucursal_id IS NULL AND vigente_hasta = '2026-01-01' ORDER BY id LIMIT 1), 'concepto_id', NULL, 'mensualidad', '187.190.10.4'),
  (@u_admin, @s_sure, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '11:00:00'), 'alta', 'sucursales', @s_sure, 'nombre', NULL, 'Sucursal Sur', '187.190.10.4'),
  (@u_admin, @s_orie, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '11:30:00'), 'cambio', 'sucursales', @s_orie, 'activa', '1', '0', '187.190.10.4'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '10:30:00'), 'cambio', 'parametro_valores', @pv0 + 5, 'valor', '5', '3', '201.141.22.9'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 120 DAY), '09:00:00'), 'cambio', 'parametro_valores', @pv0, 'valor', '30', '15', '10.0.0.8'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 45 DAY), '16:00:00'), 'alta', 'disciplinas', @d_jud, 'nombre', NULL, 'Judo', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 45 DAY), '16:05:00'), 'baja', 'disciplinas', @d_mt, NULL, NULL, NULL, '187.190.10.4'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '08:30:00'), 'alta', 'horarios', @hor0, 'dia_semana', NULL, '2', '10.0.0.8'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '08:30:00'), 'alta', 'horarios', @hor0 + 2, 'dia_semana', NULL, '4', '10.0.0.8'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '08:30:00'), 'alta', 'horarios', @hor0 + 7, 'dia_semana', NULL, '1', '10.0.0.8'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '08:30:00'), 'alta', 'horarios', @hor0 + 12, 'dia_semana', NULL, '2', '10.0.0.8'),
  (@usr0 + 5, @s_sure, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '08:30:00'), 'alta', 'horarios', @hor0 + 16, 'dia_semana', NULL, '1', '10.0.0.8'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '08:30:00'), 'alta', 'horarios', @hor0 + 10, 'dia_semana', NULL, '4', '10.0.0.8'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 60 DAY), '08:40:00'), 'cambio', 'horarios', @hor0 + 10, 'activo', '1', '0', '10.0.0.8'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 305 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 92, 'metodo', NULL, 'transferencia', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 281 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 30, 'metodo', NULL, 'efectivo', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 272 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 93, 'metodo', NULL, 'transferencia', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 253 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 73, 'metodo', NULL, 'efectivo', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 252 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 31, 'metodo', NULL, 'efectivo', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 243 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 94, 'metodo', NULL, 'transferencia', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 236 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 83, 'metodo', NULL, 'pasarela', '192.168.1.15'),
  (@usr0 + 8, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 235 DAY), '12:00:00'), 'alta', 'pagos', @pag0 + 117, 'metodo', NULL, 'efectivo', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '13:00:00'), 'cambio', 'pagos', @pag0 + 181, 'estado', 'aprobado', 'reembolsado (cobro duplicado)', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '13:00:00'), 'cambio', 'pagos', @pag0 + 157, 'estado', 'aprobado', 'reembolsado (cobro duplicado)', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 1, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 2, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 3, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 4, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 5, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 6, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@usr0 + 5, @s_sure, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 7, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 90 DAY), '15:00:00'), 'alta', 'examenes', @exa0 + 8, 'fecha', NULL, 'programado', '192.168.1.15'),
  (@usr0 + 5, @s_sure, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 10 DAY), '16:00:00'), 'cambio', 'examenes', @exa0 + 7, 'estado', 'programado', 'cancelado', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 48 DAY), '14:00:00'), 'cambio', 'examenes', @exa0, 'estado', 'programado', 'realizado', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '14:00:00'), 'cambio', 'examenes', @exa0 + 1, 'estado', 'programado', 'realizado', '192.168.1.15'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 70 DAY), '14:00:00'), 'cambio', 'examenes', @exa0 + 2, 'estado', 'programado', 'realizado', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0, 'estado', 'por_autorizar', 'aprobada', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 1, 'estado', 'por_autorizar', 'aprobada', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 2, 'estado', 'por_autorizar', 'reprobada', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 3, 'estado', 'por_autorizar', 'cancelada', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 4, 'estado', 'por_autorizar', 'aprobada', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 5, 'estado', 'por_autorizar', 'aprobada', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 6, 'estado', 'por_autorizar', 'reprobada', '192.168.1.15'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 7, 'estado', 'por_autorizar', 'aprobada', '192.168.1.15'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 8, 'estado', 'por_autorizar', 'reprobada', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:30:00'), 'cambio', 'solicitudes_examen', @sol0 + 9, 'estado', 'por_autorizar', 'autorizada', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '10:15:00'), 'alta', 'excepciones_examen', @sol0 + 18, 'tipo', NULL, 'fuera_de_plazo', '192.168.1.15'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 25 DAY), '10:00:00'), 'alta', 'importaciones', @imp0, 'archivo', NULL, 'alumnos_poniente_nov.csv', '187.190.10.4'),
  (@usr0 + 5, @s_sure, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '10:00:00'), 'cambio', 'importaciones', @imp0 + 1, 'estado', 'procesando', 'con_errores', '192.168.1.15'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 100 DAY), '08:00:00'), 'cambio', 'usuarios', @usr0 + 9, 'activo', '1', '0', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 0 DAY), '08:00:00'), 'alta', 'roles', (SELECT id FROM roles WHERE nombre = 'sim_auditor'), 'nombre', NULL, 'sim_auditor', '187.190.10.4'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:43:00'), 'alta', 'activaciones', @usr0 + 16, 'acceso_app', NULL, 'codigo de activacion generado (72 h)', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:44:00'), 'alta', 'activaciones', @usr0 + 17, 'acceso_app', NULL, 'codigo de activacion generado (72 h)', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:45:00'), 'alta', 'activaciones', @usr0 + 20, 'acceso_app', NULL, 'codigo de activacion generado (72 h)', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 1 DAY), '10:46:00'), 'alta', 'activaciones', @usr0 + 21, 'acceso_app', NULL, 'codigo de activacion generado (72 h)', '192.168.1.15'),
  (@u_admin, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '09:00:30'), 'alta', 'dispositivos', @disp0, 'nombre', NULL, 'Entrada Centro', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 120 DAY), '09:00:30'), 'alta', 'dispositivos', @disp0 + 1, 'nombre', NULL, 'Entrada Norte', '192.168.1.15'),
  (@usr0 + 4, @s_poni, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 75 DAY), '09:00:30'), 'alta', 'dispositivos', @disp0 + 2, 'nombre', NULL, 'Recepción Poniente', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 200 DAY), '09:00:30'), 'alta', 'dispositivos', @disp0 + 3, 'nombre', NULL, 'Gimnasio Norte (retirada)', '192.168.1.15'),
  (@u_laura, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 30 DAY), '17:00:00'), 'cambio', 'dispositivos', @disp0 + 3, 'activo', '1', '0', '10.0.0.8'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '10:00:00'), 'cambio', 'marca', 1, 'tema', 'oceano', 'personalizado', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '10:02:00'), 'cambio', 'marca', 1, 'nombre', 'Dojo OS', 'Dojo Kaizen', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 35 DAY), '11:00:00'), 'cambio', 'pasarela_config', 1, 'modo', 'apagado', 'prueba', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 35 DAY), '11:01:00'), 'cambio', 'pasarela_config', 1, 'access_token', '(sin token)', '(nuevo …0000)', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 33 DAY), '09:30:00'), 'cambio', 'facturacion_config', 1, 'modo', 'apagado', 'prueba', '187.190.10.4'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 150 DAY), '10:00:00'), 'alta', 'emisores_fiscales', @emi0, 'razon_social', NULL, 'DOJO KAIZEN ARTES MARCIALES SA DE CV', '187.190.10.4'),
  (@u_admin, @s_sure, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 100 DAY), '10:00:00'), 'alta', 'emisores_fiscales', @emi0 + 1, 'razon_social', NULL, 'GERARDO LOZANO PINEDA', '187.190.10.4'),
  (@u_admin, @s_orie, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 60 DAY), '10:00:00'), 'alta', 'emisores_fiscales', @emi0 + 2, 'razon_social', NULL, 'ORIENTE DEPORTES SC', '187.190.10.4'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 60 DAY), '12:00:00'), 'alta', 'cobros_automaticos', @ca0, 'estado', NULL, 'pendiente', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 55 DAY), '12:00:00'), 'alta', 'cobros_automaticos', @ca0 + 1, 'estado', NULL, 'pendiente', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 50 DAY), '12:00:00'), 'alta', 'cobros_automaticos', @ca0 + 2, 'estado', NULL, 'pendiente', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 45 DAY), '12:00:00'), 'alta', 'cobros_automaticos', @ca0 + 3, 'estado', NULL, 'pendiente', '192.168.1.15'),
  (@usr0 + 6, @s_cent, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 40 DAY), '12:00:00'), 'alta', 'cobros_automaticos', @ca0 + 4, 'estado', NULL, 'pendiente', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 30 DAY), '17:20:00'), 'cambio', 'cobros_automaticos', @ca0 + 3, 'estado', 'activo', 'cancelado', '192.168.1.15'),
  (@usr0 + 7, @s_nort, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '10:06:00'), 'cambio', 'cobros_automaticos', @ca0 + 2, 'estado', 'activo', 'pausado', '10.0.0.8'),
  (@usr0 + 16, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 3 DAY), '18:21:00'), 'alta', 'facturas', @fac0, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@usr0 + 6, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 4 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 1, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 2 DAY), '10:31:00'), 'cambio', 'facturas', @fac0 + 1, 'estado', 'timbrada', 'cancelada', '10.0.0.8'),
  (@usr0 + 17, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 5 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 2, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@usr0 + 7, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 3, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@usr0 + 19, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 7 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 4, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@usr0 + 7, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 5, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@u_laura, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 6 DAY), '10:31:00'), 'cambio', 'facturas', @fac0 + 5, 'estado', 'timbrada', 'cancelada', '10.0.0.8'),
  (@usr0 + 7, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 9 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 6, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@usr0 + 6, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 10 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 7, 'estado', NULL, 'timbrada', '192.168.1.20'),
  (@u_admin, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 8 DAY), '10:31:00'), 'cambio', 'facturas', @fac0 + 7, 'estado', 'timbrada', 'cancelando', '10.0.0.8'),
  (@usr0 + 6, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 11 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 8, 'estado', NULL, 'pendiente', '192.168.1.20'),
  (@usr0 + 6, NULL, TIMESTAMP(DATE_SUB(@hoy, INTERVAL 12 DAY), '18:21:00'), 'alta', 'facturas', @fac0 + 9, 'estado', NULL, 'error', '192.168.1.20');
INSERT INTO importacion_registros (importacion_id, tabla, registro_id) VALUES
  (@imp0, 'alumnos', @alu0 + 31),
  (@imp0, 'responsables_pago', @res0 + 22),
  (@imp0, 'alumnos', @alu0 + 32),
  (@imp0, 'responsables_pago', @res0 + 23),
  (@imp0 + 1, 'alumnos', @alu0 + 34),
  (@imp0 + 1, 'responsables_pago', @res0 + 24),
  (@imp0 + 1, 'alumnos', @alu0 + 35),
  (@imp0 + 1, 'responsables_pago', @res0 + 25);

-- ======================================================================
-- 21. FOLIOS (para que el panel siga numerando sin chocar)
-- ======================================================================
INSERT INTO folios (sucursal_id, tipo, anio, ultimo) VALUES
  (@s_cent, 'matricula', @anio, @m_cent + 17),
  (@s_cent, 'recibo', @anio, @r_cent + 75),
  (@s_nort, 'matricula', @anio, @m_nort + 11),
  (@s_nort, 'recibo', @anio, @r_nort + 57),
  (@s_poni, 'matricula', @anio, @m_poni + 7),
  (@s_poni, 'recibo', @anio, @r_poni + 31),
  (@s_sure, 'matricula', @anio, @m_sure + 5),
  (@s_sure, 'recibo', @anio, @r_sure + 6)
AS nuevo ON DUPLICATE KEY UPDATE ultimo = nuevo.ultimo;
INSERT IGNORE INTO folios (sucursal_id, tipo, anio, ultimo) VALUES
  (@s_orie, 'matricula', @anio, 0),
  (@s_orie, 'recibo', @anio, 0),
  (@s_cent, 'matricula', @anio - 1, 87),
  (@s_cent, 'recibo', @anio - 1, 412);

COMMIT;

-- Resumen de lo cargado (los totales incluyen lo que ya tuvieras en la base)
SELECT 'Carga simulada completa' AS resultado,
       (SELECT COUNT(*) FROM alumnos) AS alumnos, (SELECT COUNT(*) FROM responsables_pago) AS responsables,
       (SELECT COUNT(*) FROM horarios) AS horarios, (SELECT COUNT(*) FROM inscripciones) AS inscripciones,
       (SELECT COUNT(*) FROM asistencias) AS asistencias, (SELECT COUNT(*) FROM pagos) AS pagos,
       (SELECT COUNT(*) FROM examenes) AS examenes, (SELECT COUNT(*) FROM solicitudes_examen) AS solicitudes_examen,
       (SELECT COUNT(*) FROM pagos_en_linea) AS pagos_en_linea, (SELECT COUNT(*) FROM cobros_automaticos) AS cobros_automaticos,
       (SELECT COUNT(*) FROM facturas) AS facturas, (SELECT COUNT(*) FROM notificaciones) AS notificaciones,
       (SELECT COUNT(*) FROM dispositivos) AS dispositivos, (SELECT COUNT(*) FROM bitacora) AS bitacora;

-- Accesos a la app pendientes de activar (usuario = matricula o telefono; codigo de la simulacion: 482913)
SELECT u.email AS cuenta, COALESCE(al.matricula, (SELECT c.valor FROM contactos c WHERE c.persona_id = u.persona_id AND c.tipo IN ('telefono', 'whatsapp')
                                                  ORDER BY c.principal DESC, c.id LIMIT 1)) AS usuario_en_la_app,
       '482913' AS codigo, a.expira AS vence, a.intentos,
       CASE WHEN a.intentos >= 5 THEN 'bloqueado (5 intentos)' WHEN a.expira > NOW() THEN 'vigente' ELSE 'vencido' END AS estado
FROM activaciones a JOIN usuarios u ON u.id = a.usuario_id LEFT JOIN alumnos al ON al.persona_id = u.persona_id
WHERE a.usada IS NULL AND u.email LIKE '%@sim.dojoos.mx'
ORDER BY a.id;
