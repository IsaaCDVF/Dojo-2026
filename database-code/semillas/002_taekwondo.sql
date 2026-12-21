-- Dojo OS · catálogo de Taekwondo: la disciplina y sus 13 grados (de 10 kup a 3 dan)
-- Va en producción: de estos grados dependen las insignias y los accesorios del avatar de la app (003_app.sql).
-- Las demás disciplinas y sus grados los da de alta el administrador en el panel.
USE dojo;
SET NAMES utf8mb4;

INSERT INTO disciplinas (nombre) VALUES ('Taekwondo');
INSERT INTO grados (disciplina_id, nombre, orden, color_cinta) VALUES
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'10 kup',1,'Blanca'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'9 kup',2,'Blanca avanzada'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'8 kup',3,'Amarilla'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'7 kup',4,'Amarilla avanzada'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'6 kup',5,'Verde'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'5 kup',6,'Verde avanzada'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'4 kup',7,'Azul'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'3 kup',8,'Azul avanzada'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'2 kup',9,'Roja'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'1 kup',10,'Roja avanzada'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'1 dan',11,'Negra'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'2 dan',12,'Negra'),
  ((SELECT id FROM disciplinas WHERE nombre='Taekwondo'),'3 dan',13,'Negra');
