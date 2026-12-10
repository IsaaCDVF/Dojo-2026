-- Dojo OS · semillas · facturación (se puede correr más de una vez)
USE dojo;
SET NAMES utf8mb4;
INSERT INTO permisos (clave, modulo, descripcion, nivel_minimo)
  SELECT 'facturacion.configurar', 'facturacion', 'Configurar la facturación: PAC, RFC que factura y sello digital', 5 FROM DUAL
  WHERE NOT EXISTS (SELECT 1 FROM permisos WHERE clave = 'facturacion.configurar');
INSERT INTO permisos (clave, modulo, descripcion, nivel_minimo)
  SELECT 'facturas.cancelar', 'facturacion', 'Cancelar facturas ante el SAT', 4 FROM DUAL
  WHERE NOT EXISTS (SELECT 1 FROM permisos WHERE clave = 'facturas.cancelar');
INSERT IGNORE INTO rol_permisos (rol_id, permiso_id)
  SELECT r.id, p.id FROM roles r JOIN permisos p ON p.clave = 'facturacion.configurar' WHERE r.nombre = 'super_admin';
INSERT IGNORE INTO rol_permisos (rol_id, permiso_id)
  SELECT r.id, p.id FROM roles r JOIN permisos p ON p.clave = 'facturas.cancelar' WHERE r.nombre IN ('super_admin', 'admin_sucursal');
-- Lo que ya traía el diseño (por si una base vieja no lo tiene)
INSERT IGNORE INTO rol_permisos (rol_id, permiso_id)
  SELECT r.id, p.id FROM roles r JOIN permisos p ON p.clave IN ('facturas.emitir', 'facturas.ver') WHERE r.nombre IN ('super_admin', 'admin_sucursal', 'recepcion');
-- Productos se miden por pieza; lo demás es servicio (E48 por omisión)
UPDATE conceptos SET unidad_sat = 'H87' WHERE tipo = 'producto' AND unidad_sat IS NULL;
