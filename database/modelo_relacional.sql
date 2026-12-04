-- =====================================================================
-- MODELO RELACIONAL: usuarios, roles, cursos, matrículas, archivos
-- Motor: PostgreSQL 13+
-- Contenido: 1) Esquema (migración inicial)  2) Seeds iniciales
-- Uso:  psql -U postgres -d tu_base -f modelo_relacional.sql
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 1. Tipos enumerados
-- ---------------------------------------------------------------------
CREATE TYPE estado_curso     AS ENUM ('borrador', 'publicado', 'cerrado', 'archivado');
CREATE TYPE estado_matricula AS ENUM ('pendiente', 'activa', 'completada', 'cancelada');
CREATE TYPE tipo_archivo     AS ENUM ('material', 'tarea', 'entrega', 'avatar', 'otro');

-- ---------------------------------------------------------------------
-- 2. Función/trigger para actualizar updated_at
-- ---------------------------------------------------------------------
CREATE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ---------------------------------------------------------------------
-- 3. Tablas
-- ---------------------------------------------------------------------

-- 3.1 ROLES
CREATE TABLE roles (
  id           SMALLSERIAL PRIMARY KEY,
  nombre       VARCHAR(30)  NOT NULL UNIQUE,
  descripcion  VARCHAR(200),
  created_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- 3.2 USUARIOS
CREATE TABLE usuarios (
  id             BIGSERIAL PRIMARY KEY,
  rol_id         SMALLINT     NOT NULL REFERENCES roles(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  nombres        VARCHAR(100) NOT NULL,
  apellidos      VARCHAR(100) NOT NULL,
  email          VARCHAR(150) NOT NULL UNIQUE,
  password_hash  VARCHAR(255) NOT NULL,
  telefono       VARCHAR(20),
  activo         BOOLEAN      NOT NULL DEFAULT TRUE,
  ultimo_login   TIMESTAMPTZ,
  created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
  updated_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_usuarios_email CHECK (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$')
);
CREATE INDEX idx_usuarios_rol ON usuarios(rol_id);
CREATE TRIGGER trg_usuarios_updated BEFORE UPDATE ON usuarios
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 3.3 CURSOS
CREATE TABLE cursos (
  id            BIGSERIAL PRIMARY KEY,
  docente_id    BIGINT        NOT NULL REFERENCES usuarios(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  codigo        VARCHAR(20)   NOT NULL UNIQUE,
  titulo        VARCHAR(150)  NOT NULL,
  descripcion   TEXT,
  estado        estado_curso  NOT NULL DEFAULT 'borrador',
  cupo_maximo   INTEGER       NOT NULL DEFAULT 30,
  fecha_inicio  DATE,
  fecha_fin     DATE,
  created_at    TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_cursos_cupo   CHECK (cupo_maximo > 0),
  CONSTRAINT chk_cursos_fechas CHECK (fecha_fin IS NULL OR fecha_inicio IS NULL OR fecha_fin >= fecha_inicio)
);
CREATE INDEX idx_cursos_docente ON cursos(docente_id);
CREATE INDEX idx_cursos_estado  ON cursos(estado);
CREATE TRIGGER trg_cursos_updated BEFORE UPDATE ON cursos
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 3.4 MATRÍCULAS (relación N:M usuarios-estudiantes <-> cursos)
CREATE TABLE matriculas (
  id               BIGSERIAL PRIMARY KEY,
  curso_id         BIGINT           NOT NULL REFERENCES cursos(id)   ON UPDATE CASCADE ON DELETE CASCADE,
  estudiante_id    BIGINT           NOT NULL REFERENCES usuarios(id) ON UPDATE CASCADE ON DELETE CASCADE,
  estado           estado_matricula NOT NULL DEFAULT 'activa',
  nota_final       NUMERIC(4,2),
  fecha_matricula  TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
  created_at       TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_matricula_curso_estudiante UNIQUE (curso_id, estudiante_id),
  CONSTRAINT chk_matriculas_nota CHECK (nota_final IS NULL OR (nota_final >= 0 AND nota_final <= 20))
);
CREATE INDEX idx_matriculas_estudiante ON matriculas(estudiante_id);
CREATE INDEX idx_matriculas_curso      ON matriculas(curso_id);
CREATE TRIGGER trg_matriculas_updated BEFORE UPDATE ON matriculas
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 3.5 ARCHIVOS (asociados a un curso y/o a una matrícula; subidos por un usuario)
CREATE TABLE archivos (
  id                 BIGSERIAL PRIMARY KEY,
  subido_por         BIGINT        NOT NULL REFERENCES usuarios(id)   ON UPDATE CASCADE ON DELETE RESTRICT,
  curso_id           BIGINT                 REFERENCES cursos(id)     ON UPDATE CASCADE ON DELETE CASCADE,
  matricula_id       BIGINT                 REFERENCES matriculas(id) ON UPDATE CASCADE ON DELETE CASCADE,
  tipo               tipo_archivo  NOT NULL DEFAULT 'material',
  nombre_original    VARCHAR(255)  NOT NULL,
  nombre_almacenado  VARCHAR(255)  NOT NULL UNIQUE,
  mime_type          VARCHAR(100)  NOT NULL,
  tamano_bytes       BIGINT        NOT NULL,
  ruta               VARCHAR(500)  NOT NULL,
  created_at         TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_archivos_tamano  CHECK (tamano_bytes >= 0),
  CONSTRAINT chk_archivos_destino CHECK (curso_id IS NOT NULL OR matricula_id IS NOT NULL OR tipo = 'avatar')
);
CREATE INDEX idx_archivos_curso     ON archivos(curso_id);
CREATE INDEX idx_archivos_matricula ON archivos(matricula_id);
CREATE INDEX idx_archivos_subido    ON archivos(subido_por);

-- ---------------------------------------------------------------------
-- 4. SEEDS INICIALES
-- NOTA: los password_hash son marcadores de posición. Reemplazar por
--       hashes reales (bcrypt/argon2) generados desde el backend.
-- ---------------------------------------------------------------------

INSERT INTO roles (nombre, descripcion) VALUES
  ('admin',      'Administrador del sistema con acceso total'),
  ('docente',    'Crea y gestiona cursos y materiales'),
  ('estudiante', 'Se matricula en cursos y entrega tareas');

INSERT INTO usuarios (rol_id, nombres, apellidos, email, password_hash, telefono) VALUES
  ((SELECT id FROM roles WHERE nombre = 'admin'),      'Admin',   'Sistema',  'admin@plataforma.edu',        '$2b$10$REEMPLAZAR_HASH_ADMIN',   '900000001'),
  ((SELECT id FROM roles WHERE nombre = 'docente'),    'Carlos',  'Ramírez',  'carlos.ramirez@plataforma.edu','$2b$10$REEMPLAZAR_HASH_DOC1',   '900000002'),
  ((SELECT id FROM roles WHERE nombre = 'docente'),    'Lucía',   'Mendoza',  'lucia.mendoza@plataforma.edu', '$2b$10$REEMPLAZAR_HASH_DOC2',   '900000003'),
  ((SELECT id FROM roles WHERE nombre = 'estudiante'), 'Ana',     'Torres',   'ana.torres@correo.com',        '$2b$10$REEMPLAZAR_HASH_EST1',   '900000004'),
  ((SELECT id FROM roles WHERE nombre = 'estudiante'), 'Luis',    'Quispe',   'luis.quispe@correo.com',       '$2b$10$REEMPLAZAR_HASH_EST2',   '900000005'),
  ((SELECT id FROM roles WHERE nombre = 'estudiante'), 'María',   'Flores',   'maria.flores@correo.com',      '$2b$10$REEMPLAZAR_HASH_EST3',   '900000006');

INSERT INTO cursos (docente_id, codigo, titulo, descripcion, estado, cupo_maximo, fecha_inicio, fecha_fin) VALUES
  ((SELECT id FROM usuarios WHERE email = 'carlos.ramirez@plataforma.edu'), 'BD-101',  'Bases de Datos Relacionales', 'Modelado, SQL y normalización.',        'publicado', 30, '2026-03-01', '2026-07-15'),
  ((SELECT id FROM usuarios WHERE email = 'carlos.ramirez@plataforma.edu'), 'WEB-201', 'Desarrollo Web Backend',      'APIs REST con Node.js y ORM.',          'publicado', 25, '2026-03-01', '2026-07-15'),
  ((SELECT id FROM usuarios WHERE email = 'lucia.mendoza@plataforma.edu'),  'ALG-110', 'Algoritmos y Estructuras',    'Fundamentos de programación.',          'borrador',  40, '2026-08-01', '2026-12-15');

INSERT INTO matriculas (curso_id, estudiante_id, estado, nota_final) VALUES
  ((SELECT id FROM cursos WHERE codigo = 'BD-101'),  (SELECT id FROM usuarios WHERE email = 'ana.torres@correo.com'),   'activa',     NULL),
  ((SELECT id FROM cursos WHERE codigo = 'BD-101'),  (SELECT id FROM usuarios WHERE email = 'luis.quispe@correo.com'),  'completada', 16.50),
  ((SELECT id FROM cursos WHERE codigo = 'WEB-201'), (SELECT id FROM usuarios WHERE email = 'ana.torres@correo.com'),   'activa',     NULL),
  ((SELECT id FROM cursos WHERE codigo = 'WEB-201'), (SELECT id FROM usuarios WHERE email = 'maria.flores@correo.com'), 'pendiente',  NULL);

INSERT INTO archivos (subido_por, curso_id, matricula_id, tipo, nombre_original, nombre_almacenado, mime_type, tamano_bytes, ruta) VALUES
  ((SELECT id FROM usuarios WHERE email = 'carlos.ramirez@plataforma.edu'),
   (SELECT id FROM cursos WHERE codigo = 'BD-101'), NULL,
   'material', 'Silabo_BD101.pdf', 'a1b2c3d4-silabo-bd101.pdf', 'application/pdf', 245760, '/uploads/cursos/BD-101/a1b2c3d4-silabo-bd101.pdf'),
  ((SELECT id FROM usuarios WHERE email = 'carlos.ramirez@plataforma.edu'),
   (SELECT id FROM cursos WHERE codigo = 'WEB-201'), NULL,
   'material', 'Intro_API_REST.pptx', 'e5f6a7b8-intro-api-rest.pptx',
   'application/vnd.openxmlformats-officedocument.presentationml.presentation', 1048576, '/uploads/cursos/WEB-201/e5f6a7b8-intro-api-rest.pptx'),
  ((SELECT id FROM usuarios WHERE email = 'ana.torres@correo.com'),
   (SELECT id FROM cursos WHERE codigo = 'BD-101'),
   (SELECT m.id FROM matriculas m JOIN cursos c ON c.id = m.curso_id JOIN usuarios u ON u.id = m.estudiante_id
     WHERE c.codigo = 'BD-101' AND u.email = 'ana.torres@correo.com'),
   'entrega', 'Tarea1_Ana.pdf', 'c9d0e1f2-tarea1-ana.pdf', 'application/pdf', 102400, '/uploads/entregas/c9d0e1f2-tarea1-ana.pdf');

COMMIT;

-- ---------------------------------------------------------------------
-- 5. Consultas de verificación (opcional)
-- ---------------------------------------------------------------------
-- SELECT u.nombres, u.apellidos, r.nombre AS rol FROM usuarios u JOIN roles r ON r.id = u.rol_id;
-- SELECT c.codigo, c.titulo, COUNT(m.id) AS matriculados
--   FROM cursos c LEFT JOIN matriculas m ON m.curso_id = c.id GROUP BY c.id;
