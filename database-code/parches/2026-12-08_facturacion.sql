-- Parche para una base que YA existe: facturación electrónica (migración 019 y semilla 006). OBLIGATORIO. Se puede correr más de una vez.
-- Uso: docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" dojo' < database-code/parches/2026-12-08_facturacion.sql
--      docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" dojo' < database-code/semillas/006_facturacion.sql
USE dojo;
SET NAMES utf8mb4;
CREATE TABLE IF NOT EXISTS facturacion_config (
  id                 TINYINT PRIMARY KEY DEFAULT 1,
  modo               ENUM('apagado','prueba','sandbox','real') NOT NULL DEFAULT 'apagado',
  usuario            VARCHAR(80) NULL COMMENT 'Usuario de la API de Facturama',
  password_cifrado   TEXT NULL COMMENT 'Contraseña de la API, cifrada (nunca se muestra)',
  serie              VARCHAR(10) NOT NULL DEFAULT 'F',
  iva                ENUM('incluido','no_objeto') NOT NULL DEFAULT 'incluido'
                     COMMENT 'incluido = los precios ya traen IVA 16 % y se desglosa; no_objeto = no se desglosa impuesto',
  clave_sat          VARCHAR(8) NOT NULL DEFAULT '01010101' COMMENT 'Clave de producto o servicio por omisión (la confirma el contador)',
  permitir_app       TINYINT(1) NOT NULL DEFAULT 1 COMMENT 'Los papás pueden pedir su factura desde la app',
  plazo_dias         SMALLINT NOT NULL DEFAULT 30 COMMENT 'Días después del pago en que todavía se puede facturar',
  actualizado        DATETIME NULL,
  actualizado_por    INT NULL,
  FOREIGN KEY (actualizado_por) REFERENCES usuarios(id)
) ENGINE=InnoDB COMMENT='Configuración de facturación (una sola fila)';
INSERT IGNORE INTO facturacion_config (id) VALUES (1);

CREATE TABLE IF NOT EXISTS emisores_fiscales (
  id                 INT AUTO_INCREMENT PRIMARY KEY,
  sucursal_id        INT NULL COMMENT 'NULL = factura por todas las sucursales que no tengan uno propio',
  rfc                VARCHAR(13) NOT NULL,
  razon_social       VARCHAR(150) NOT NULL COMMENT 'Tal como viene en la constancia de situación fiscal',
  regimen_fiscal     CHAR(3) NOT NULL,
  cp_expedicion      CHAR(5) NOT NULL COMMENT 'Lugar de expedición',
  csd_cargado        TINYINT(1) NOT NULL DEFAULT 0 COMMENT 'Ya se subió su sello digital (CSD) al PAC',
  csd_cargado_en     DATETIME NULL,
  activo             TINYINT(1) NOT NULL DEFAULT 1,
  creado             DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado        DATETIME NULL,
  FOREIGN KEY (sucursal_id) REFERENCES sucursales(id)
) ENGINE=InnoDB COMMENT='Quién factura (RFC del dojo). El CSD vive en el PAC; aquí nunca se guarda la llave privada';

SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'conceptos' AND COLUMN_NAME = 'clave_sat');
SET @sql := IF(@falta, 'ALTER TABLE conceptos ADD COLUMN clave_sat VARCHAR(8) NULL COMMENT ''Clave de producto o servicio del SAT (NULL = la de la configuración)''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'conceptos' AND COLUMN_NAME = 'unidad_sat');
SET @sql := IF(@falta, 'ALTER TABLE conceptos ADD COLUMN unidad_sat VARCHAR(3) NULL COMMENT ''Clave de unidad del SAT (NULL = E48 servicio; H87 pieza para productos)''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'perfiles_fiscales' AND COLUMN_NAME = 'email');
SET @sql := IF(@falta, 'ALTER TABLE perfiles_fiscales ADD COLUMN email VARCHAR(150) NULL COMMENT ''A dónde se manda la factura''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'perfiles_fiscales' AND COLUMN_NAME = 'actualizado');
SET @sql := IF(@falta, 'ALTER TABLE perfiles_fiscales ADD COLUMN actualizado DATETIME NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;

-- pago_id deja de ser único (para poder refacturar un pago cuya factura se canceló)
SET @x := (SELECT COUNT(*) = 0 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND INDEX_NAME = 'idx_facturas_pago');
SET @sql := IF(@x, 'ALTER TABLE facturas ADD INDEX idx_facturas_pago (pago_id)', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @x := (SELECT COUNT(*) > 0 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND INDEX_NAME = 'pago_id');
SET @sql := IF(@x, 'ALTER TABLE facturas DROP INDEX pago_id', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
ALTER TABLE facturas MODIFY estado ENUM('pendiente','timbrada','cancelada','cancelando','error') NOT NULL COMMENT 'cancelando = el SAT espera que el receptor acepte la cancelación';

SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'emisor_id');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN emisor_id INT NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'origen');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN origen ENUM(''prueba'',''sandbox'',''real'') NOT NULL DEFAULT ''prueba''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'serie');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN serie VARCHAR(10) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'folio');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN folio INT NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'rfc_receptor');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN rfc_receptor VARCHAR(13) NULL COMMENT ''Copia de los datos con que se timbró''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'nombre_receptor');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN nombre_receptor VARCHAR(150) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'regimen_receptor');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN regimen_receptor CHAR(3) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'cp_receptor');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN cp_receptor CHAR(5) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'uso_cfdi');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN uso_cfdi VARCHAR(5) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'email_receptor');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN email_receptor VARCHAR(150) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'forma_pago');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN forma_pago CHAR(2) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'subtotal');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN subtotal DECIMAL(10,2) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'iva');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN iva DECIMAL(10,2) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'total');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN total DECIMAL(10,2) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'pac_id');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN pac_id VARCHAR(60) NULL COMMENT ''Id del comprobante en Facturama''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'xml');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN xml MEDIUMTEXT NULL COMMENT ''XML timbrado''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'error_detalle');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN error_detalle VARCHAR(400) NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'solicitada_en');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN solicitada_en ENUM(''caja'',''app'') NOT NULL DEFAULT ''caja''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'creado');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN creado DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'creado_por');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN creado_por INT NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'cancelada');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN cancelada DATETIME NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'cancelada_por');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN cancelada_por INT NULL', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'motivo_cancelacion');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN motivo_cancelacion CHAR(2) NULL COMMENT ''02 = errores sin relación; 03 = no se llevó a cabo''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @x := (SELECT COUNT(*) = 0 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND INDEX_NAME = 'idx_facturas_fecha');
SET @sql := IF(@x, 'ALTER TABLE facturas ADD INDEX idx_facturas_fecha (creado)', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @x := (SELECT COUNT(*) = 0 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND INDEX_NAME = 'uq_facturas_serie_folio');
SET @sql := IF(@x, 'ALTER TABLE facturas ADD UNIQUE INDEX uq_facturas_serie_folio (emisor_id, serie, folio)', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @x := (SELECT COUNT(*) = 0 FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'emisor_id' AND REFERENCED_TABLE_NAME IS NOT NULL);
SET @sql := IF(@x, 'ALTER TABLE facturas ADD CONSTRAINT fk_facturas_emisor FOREIGN KEY (emisor_id) REFERENCES emisores_fiscales(id)', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @x := (SELECT COUNT(*) = 0 FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'creado_por' AND REFERENCED_TABLE_NAME IS NOT NULL);
SET @sql := IF(@x, 'ALTER TABLE facturas ADD CONSTRAINT fk_facturas_creado_por FOREIGN KEY (creado_por) REFERENCES usuarios(id)', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @x := (SELECT COUNT(*) = 0 FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'cancelada_por' AND REFERENCED_TABLE_NAME IS NOT NULL);
SET @sql := IF(@x, 'ALTER TABLE facturas ADD CONSTRAINT fk_facturas_cancelada_por FOREIGN KEY (cancelada_por) REFERENCES usuarios(id)', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
