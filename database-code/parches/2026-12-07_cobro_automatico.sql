-- Parche para una base que YA existe: cobro automático con tarjeta (migración 018). OBLIGATORIO. Se puede correr más de una vez.
-- Uso: docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" dojo' < database-code/parches/2026-12-07_cobro_automatico.sql
USE dojo;
SET NAMES utf8mb4;
CREATE TABLE IF NOT EXISTS cobros_automaticos (
  id                  INT AUTO_INCREMENT PRIMARY KEY,
  responsable_id      INT NOT NULL,
  origen              ENUM('prueba','mercadopago') NOT NULL,
  estado              ENUM('pendiente','activo','pausado','cancelado') NOT NULL DEFAULT 'pendiente'
                      COMMENT 'pendiente = falta que autorice su tarjeta en Mercado Pago',
  referencia          CHAR(32) NOT NULL UNIQUE COMMENT 'external_reference de la suscripción',
  preapproval_id      VARCHAR(60) NULL UNIQUE COMMENT 'Id de la suscripción en Mercado Pago',
  url_autorizar       VARCHAR(600) NULL COMMENT 'Dónde autoriza su tarjeta (init_point)',
  payer_email         VARCHAR(150) NULL COMMENT 'Correo de su cuenta de Mercado Pago',
  monto               DECIMAL(10,2) NOT NULL COMMENT 'Lo que se cobra cada mes (suma de las mensualidades de sus alumnos activos)',
  dia_cobro           TINYINT NOT NULL,
  proximo_cobro       DATE NULL,
  medio               VARCHAR(40) NULL COMMENT 'visa, master, debvisa…',
  creado              DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  creado_por          INT NULL,
  actualizado         DATETIME NULL,
  cancelado           DATETIME NULL,
  motivo_cancelacion  VARCHAR(120) NULL,
  INDEX idx_cobro_auto_resp (responsable_id, estado),
  FOREIGN KEY (responsable_id) REFERENCES responsables_pago(id),
  FOREIGN KEY (creado_por) REFERENCES usuarios(id)
) ENGINE=InnoDB COMMENT='Cobro automático mensual con tarjeta de cada responsable';

CREATE TABLE IF NOT EXISTS cobros_automaticos_cobros (
  id                    INT AUTO_INCREMENT PRIMARY KEY,
  cobro_automatico_id   INT NOT NULL,
  mp_cobro_id           VARCHAR(60) NULL UNIQUE COMMENT 'Id de la cuota (authorized_payment) en Mercado Pago',
  mp_pago_id            VARCHAR(40) NULL,
  estado                ENUM('aprobado','rechazado','pendiente','sin_aplicar') NOT NULL
                        COMMENT 'sin_aplicar = se cobró pero no alcanzó para ninguna mensualidad (revisar en caja)',
  monto                 DECIMAL(10,2) NOT NULL,
  detalle               VARCHAR(160) NULL,
  fecha                 DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  pago_id               INT NULL UNIQUE,
  FOREIGN KEY (cobro_automatico_id) REFERENCES cobros_automaticos(id),
  FOREIGN KEY (pago_id) REFERENCES pagos(id)
) ENGINE=InnoDB COMMENT='Cada intento de cobro mensual (aprobado o rechazado)';

ALTER TABLE pagos_en_linea
  MODIFY canal ENUM('app','caja','automatico') NOT NULL DEFAULT 'app' COMMENT 'app = desde la app; caja = QR en recepción; automatico = cobro mensual con tarjeta';
