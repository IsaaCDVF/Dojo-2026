-- Parche para una base que YA existe: factura global (migración 020). OBLIGATORIO, después del de facturación. Se puede correr más de una vez.
-- Uso: docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" dojo' < database-code/parches/2026-12-08_factura_global.sql
USE dojo;
SET NAMES utf8mb4;

ALTER TABLE facturas
  MODIFY pago_id          INT NULL COMMENT 'NULL en la factura global (sus pagos van en factura_global_pagos)',
  MODIFY perfil_fiscal_id INT NULL COMMENT 'NULL en la factura global';

SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'tipo');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN tipo ENUM(''nominativa'',''global'') NOT NULL DEFAULT ''nominativa'' COMMENT ''nominativa = a nombre de alguien; global = público en general''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND COLUMN_NAME = 'periodo');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD COLUMN periodo CHAR(7) NULL COMMENT ''Factura global: mes AAAA-MM que ampara''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturas' AND INDEX_NAME = 'idx_facturas_global');
SET @sql := IF(@falta, 'ALTER TABLE facturas ADD INDEX idx_facturas_global (tipo, emisor_id, periodo)', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;

CREATE TABLE IF NOT EXISTS factura_global_pagos (
  factura_id  INT NOT NULL,
  pago_id     INT NOT NULL,
  subtotal    DECIMAL(10,2) NOT NULL,
  iva         DECIMAL(10,2) NOT NULL,
  total       DECIMAL(10,2) NOT NULL,
  forma_pago  CHAR(2) NOT NULL,
  PRIMARY KEY (factura_id, pago_id),
  INDEX idx_fgp_pago (pago_id),
  CONSTRAINT fk_fgp_factura FOREIGN KEY (factura_id) REFERENCES facturas(id),
  CONSTRAINT fk_fgp_pago FOREIGN KEY (pago_id) REFERENCES pagos(id)
) ENGINE=InnoDB COMMENT='Qué pagos (tickets) ampara cada factura global';

SET @falta := (SELECT COUNT(*) = 0 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = 'dojo' AND TABLE_NAME = 'facturacion_config' AND COLUMN_NAME = 'global_automatica');
SET @sql := IF(@falta, 'ALTER TABLE facturacion_config ADD COLUMN global_automatica TINYINT(1) NOT NULL DEFAULT 1 COMMENT ''La factura global del mes se hace sola el día 1 (el SAT da 24 horas después del cierre)''', 'SELECT 1');
PREPARE p FROM @sql; EXECUTE p; DEALLOCATE PREPARE p;
