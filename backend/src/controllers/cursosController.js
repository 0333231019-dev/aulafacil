const pool = require('../config/db');

const ESTADOS_CURSO = ['borrador', 'publicado', 'cerrado', 'archivado'];

// GET /api/cursos
const getCursos = async (req, res) => {
  try {
    const result = await pool.query(`
      SELECT
        c.*,
        u.nombres AS docente_nombres,
        u.apellidos AS docente_apellidos,
        COUNT(m.id)::int AS matriculados
      FROM cursos c
      JOIN usuarios u ON u.id = c.docente_id
      LEFT JOIN matriculas m ON m.curso_id = c.id AND m.estado IN ('pendiente', 'activa', 'completada')
      GROUP BY c.id, u.nombres, u.apellidos
      ORDER BY c.id DESC
    `);
    res.json(result.rows);
  } catch (error) {
    console.error('Error al obtener cursos:', error);
    res.status(500).json({ error: 'Error interno al consultar los cursos' });
  }
};

// GET /api/cursos/:id
const getCursoById = async (req, res) => {
  const { id } = req.params;
  try {
    const result = await pool.query(
      `SELECT
         c.*,
         u.nombres AS docente_nombres,
         u.apellidos AS docente_apellidos
       FROM cursos c
       JOIN usuarios u ON u.id = c.docente_id
       WHERE c.id = $1`,
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }
    res.json(result.rows[0]);
  } catch (error) {
    console.error('Error al obtener curso:', error);
    res.status(500).json({ error: 'Error interno al consultar el curso' });
  }
};

// POST /api/cursos
const createCurso = async (req, res) => {
  const {
    docente_id,
    codigo,
    titulo,
    descripcion,
    estado,
    cupo_maximo,
    fecha_inicio,
    fecha_fin,
  } = req.body;

  if (!docente_id || !codigo || !titulo) {
    return res.status(400).json({
      error: 'docente_id, codigo y titulo son obligatorios',
    });
  }

  if (estado && !ESTADOS_CURSO.includes(estado)) {
    return res.status(400).json({
      error: `Estado inválido. Valores permitidos: ${ESTADOS_CURSO.join(', ')}`,
    });
  }

  try {
    const result = await pool.query(
      `INSERT INTO cursos (
         docente_id, codigo, titulo, descripcion, estado, cupo_maximo, fecha_inicio, fecha_fin
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING *`,
      [
        docente_id,
        codigo.trim(),
        titulo.trim(),
        descripcion ?? null,
        estado ?? 'borrador',
        cupo_maximo ?? 30,
        fecha_inicio ?? null,
        fecha_fin ?? null,
      ]
    );
    res.status(201).json(result.rows[0]);
  } catch (error) {
    console.error('Error al crear curso:', error);
    if (error.code === '23505') {
      return res.status(409).json({ error: 'Ya existe un curso con ese código' });
    }
    if (error.code === '23503') {
      return res.status(400).json({ error: 'El docente_id indicado no existe' });
    }
    if (error.code === '23514' || error.code === '22P02') {
      return res.status(400).json({ error: 'Datos inválidos (revisa cupo_maximo, fechas o estado)' });
    }
    res.status(500).json({ error: 'Error interno al crear el curso' });
  }
};

// PUT /api/cursos/:id
const updateCurso = async (req, res) => {
  const { id } = req.params;
  const {
    docente_id,
    codigo,
    titulo,
    descripcion,
    estado,
    cupo_maximo,
    fecha_inicio,
    fecha_fin,
  } = req.body;

  if (estado && !ESTADOS_CURSO.includes(estado)) {
    return res.status(400).json({
      error: `Estado inválido. Valores permitidos: ${ESTADOS_CURSO.join(', ')}`,
    });
  }

  try {
    const result = await pool.query(
      `UPDATE cursos
       SET docente_id   = COALESCE($1, docente_id),
           codigo       = COALESCE($2, codigo),
           titulo       = COALESCE($3, titulo),
           descripcion  = COALESCE($4, descripcion),
           estado       = COALESCE($5, estado),
           cupo_maximo  = COALESCE($6, cupo_maximo),
           fecha_inicio = COALESCE($7, fecha_inicio),
           fecha_fin    = COALESCE($8, fecha_fin)
       WHERE id = $9
       RETURNING *`,
      [
        docente_id ?? null,
        codigo ? codigo.trim() : null,
        titulo ? titulo.trim() : null,
        descripcion ?? null,
        estado ?? null,
        cupo_maximo ?? null,
        fecha_inicio ?? null,
        fecha_fin ?? null,
        id,
      ]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }
    res.json(result.rows[0]);
  } catch (error) {
    console.error('Error al actualizar curso:', error);
    if (error.code === '23505') {
      return res.status(409).json({ error: 'Ya existe otro curso con ese código' });
    }
    if (error.code === '23503') {
      return res.status(400).json({ error: 'El docente_id indicado no existe' });
    }
    if (error.code === '23514' || error.code === '22P02') {
      return res.status(400).json({ error: 'Datos inválidos (revisa cupo_maximo, fechas o estado)' });
    }
    res.status(500).json({ error: 'Error interno al actualizar el curso' });
  }
};

// DELETE /api/cursos/:id
const deleteCurso = async (req, res) => {
  const { id } = req.params;
  try {
    const result = await pool.query(
      'DELETE FROM cursos WHERE id = $1 RETURNING *',
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }
    res.json({ mensaje: 'Curso eliminado correctamente', curso: result.rows[0] });
  } catch (error) {
    console.error('Error al eliminar curso:', error);
    res.status(500).json({ error: 'Error interno al eliminar el curso' });
  }
};

module.exports = {
  getCursos,
  getCursoById,
  createCurso,
  updateCurso,
  deleteCurso,
};
