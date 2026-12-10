-- Dojo OS · 019 · Facturación electrónica (CFDI 4.0) con un PAC (Facturama, API Multiemisor)
-- Usa las tablas que ya venían en el diseño (perfiles_fiscales, facturas) y les agrega lo que falta.
-- Modos: apagado | prueba (todo simulado aquí, sin PAC) | sandbox (Facturama de pruebas, sin validez) | real.
USE dojo;
SET NAMES utf8mb4;

CREATE TABLE facturacion_config (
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
INSERT INTO facturacion_config (id) VALUES (1);

CREATE TABLE emisores_fiscales (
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

ALTER TABLE conceptos
  ADD COLUMN clave_sat  VARCHAR(8) NULL COMMENT 'Clave de producto o servicio del SAT (NULL = la de la configuración)',
  ADD COLUMN unidad_sat VARCHAR(3) NULL COMMENT 'Clave de unidad del SAT (NULL = E48 servicio; H87 pieza para productos)';

ALTER TABLE perfiles_fiscales
  ADD COLUMN email       VARCHAR(150) NULL COMMENT 'A dónde se manda la factura',
  ADD COLUMN actualizado DATETIME NULL;

-- Una factura cancelada no debe impedir volver a facturar el mismo pago: pago_id deja de ser único
ALTER TABLE facturas ADD INDEX idx_facturas_pago (pago_id);
ALTER TABLE facturas DROP INDEX pago_id;
ALTER TABLE facturas
  MODIFY estado ENUM('pendiente','timbrada','cancelada','cancelando','error') NOT NULL
         COMMENT 'cancelando = el SAT espera que el receptor acepte la cancelación',
  ADD COLUMN emisor_id          INT NULL,
  ADD COLUMN origen             ENUM('prueba','sandbox','real') NOT NULL DEFAULT 'prueba',
  ADD COLUMN serie              VARCHAR(10) NULL,
  ADD COLUMN folio              INT NULL,
  ADD COLUMN rfc_receptor       VARCHAR(13) NULL COMMENT 'Copia de los datos con que se timbró',
  ADD COLUMN nombre_receptor    VARCHAR(150) NULL,
  ADD COLUMN regimen_receptor   CHAR(3) NULL,
  ADD COLUMN cp_receptor        CHAR(5) NULL,
  ADD COLUMN uso_cfdi           VARCHAR(5) NULL,
  ADD COLUMN email_receptor     VARCHAR(150) NULL,
  ADD COLUMN forma_pago         CHAR(2) NULL,
  ADD COLUMN subtotal           DECIMAL(10,2) NULL,
  ADD COLUMN iva                DECIMAL(10,2) NULL,
  ADD COLUMN total              DECIMAL(10,2) NULL,
  ADD COLUMN pac_id             VARCHAR(60) NULL COMMENT 'Id del comprobante en Facturama',
  ADD COLUMN xml                MEDIUMTEXT NULL COMMENT 'XML timbrado',
  ADD COLUMN error_detalle      VARCHAR(400) NULL,
  ADD COLUMN solicitada_en      ENUM('caja','app') NOT NULL DEFAULT 'caja',
  ADD COLUMN creado             DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ADD COLUMN creado_por         INT NULL,
  ADD COLUMN cancelada          DATETIME NULL,
  ADD COLUMN cancelada_por      INT NULL,
  ADD COLUMN motivo_cancelacion CHAR(2) NULL COMMENT '02 = errores sin relación; 03 = no se llevó a cabo',
  ADD INDEX idx_facturas_fecha (creado),
  ADD UNIQUE INDEX uq_facturas_serie_folio (emisor_id, serie, folio),
  ADD CONSTRAINT fk_facturas_emisor FOREIGN KEY (emisor_id) REFERENCES emisores_fiscales(id),
  ADD CONSTRAINT fk_facturas_creado_por FOREIGN KEY (creado_por) REFERENCES usuarios(id),
  ADD CONSTRAINT fk_facturas_cancelada_por FOREIGN KEY (cancelada_por) REFERENCES usuarios(id);
