-- Dojo OS · 020 · Factura global al público en general (CFDI 4.0 con InformacionGlobal)
-- Junta en una sola factura del mes los pagos que nadie facturó a su nombre (receptor XAXX010101000).
USE dojo;
SET NAMES utf8mb4;

ALTER TABLE facturas
  MODIFY pago_id          INT NULL COMMENT 'NULL en la factura global (sus pagos van en factura_global_pagos)',
  MODIFY perfil_fiscal_id INT NULL COMMENT 'NULL en la factura global',
  ADD COLUMN tipo    ENUM('nominativa','global') NOT NULL DEFAULT 'nominativa' COMMENT 'nominativa = a nombre de alguien; global = público en general',
  ADD COLUMN periodo CHAR(7) NULL COMMENT 'Factura global: mes AAAA-MM que ampara',
  ADD INDEX idx_facturas_global (tipo, emisor_id, periodo);

CREATE TABLE factura_global_pagos (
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

ALTER TABLE facturacion_config
  ADD COLUMN global_automatica TINYINT(1) NOT NULL DEFAULT 1 COMMENT 'La factura global del mes se hace sola el día 1 (el SAT da 24 horas después del cierre)';
