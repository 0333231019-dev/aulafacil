const pool = require('../config/db');

const ESTADOS_MATRICULA = ['pendiente', 'activa', 'completada', 'cancelada'];

// GET /api/matriculas
const getMatriculas = async (req, res) => {
  try {
    const result = await pool.query(`
      SELECT
        m.*,
        c.codigo AS curso_codigo,
        c.titulo AS curso_titulo,
        u.nombres AS estudiante_nombres,
        u.apellidos AS estudiante_apellidos,
        u.email AS estudiante_email
      FROM matriculas m
      JOIN cursos c ON c.id = m.curso_id
      JOIN usuarios u ON u.id = m.estudiante_id
      ORDER BY m.id DESC
    `);
    res.json(result.rows);
  } catch (error) {
    console.error('Error al obtener matrículas:', error);
    res.status(500).json({ error: 'Error interno al consultar las matrículas' });
  }
};

// GET /api/matriculas/:id
const getMatriculaById = async (req, res) => {
  const { id } = req.params;
  try {
    const result = await pool.query(
      `SELECT
         m.*,
         c.codigo AS curso_codigo,
         c.titulo AS curso_titulo,
         u.nombres AS estudiante_nombres,
         u.apellidos AS estudiante_apellidos,
         u.email AS estudiante_email
       FROM matriculas m
       JOIN cursos c ON c.id = m.curso_id
       JOIN usuarios u ON u.id = m.estudiante_id
       WHERE m.id = $1`,
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Matrícula no encontrada' });
    }
    res.json(result.rows[0]);
  } catch (error) {
    console.error('Error al obtener matrícula:', error);
    res.status(500).json({ error: 'Error interno al consultar la matrícula' });
  }
};

// POST /api/matriculas
const createMatricula = async (req, res) => {
  const { curso_id, estudiante_id, estado, nota_final } = req.body;

  if (!curso_id || !estudiante_id) {
    return res.status(400).json({
      error: 'curso_id y estudiante_id son obligatorios',
    });
  }

  if (estado && !ESTADOS_MATRICULA.includes(estado)) {
    return res.status(400).json({
      error: `Estado inválido. Valores permitidos: ${ESTADOS_MATRICULA.join(', ')}`,
    });
  }

  try {
    // Validar cupo máximo del curso antes de matricular
    const cursoRes = await pool.query(
      `SELECT
         c.id,
         c.cupo_maximo,
         COUNT(m.id)::int AS ocupados
       FROM cursos c
       LEFT JOIN matriculas m
         ON m.curso_id = c.id AND m.estado IN ('pendiente', 'activa', 'completada')
       WHERE c.id = $1
       GROUP BY c.id, c.cupo_maximo`,
      [curso_id]
    );

    if (cursoRes.rows.length === 0) {
      return res.status(400).json({ error: 'El curso_id indicado no existe' });
    }

    const { cupo_maximo, ocupados } = cursoRes.rows[0];
    const estadoFinal = estado ?? 'activa';

    if (estadoFinal !== 'cancelada' && ocupados >= cupo_maximo) {
      return res.status(409).json({ error: 'El curso ya alcanzó su cupo máximo' });
    }

    const result = await pool.query(
      `INSERT INTO matriculas (curso_id, estudiante_id, estado, nota_final)
       VALUES ($1, $2, $3, $4)
       RETURNING *`,
      [curso_id, estudiante_id, estadoFinal, nota_final ?? null]
    );

    res.status(201).json(result.rows[0]);
  } catch (error) {
    console.error('Error al crear matrícula:', error);
    if (error.code === '23505') {
      return res.status(409).json({
        error: 'El estudiante ya está matriculado en este curso',
      });
    }
    if (error.code === '23503') {
      return res.status(400).json({
        error: 'El curso_id o estudiante_id indicado no existe',
      });
    }
    if (error.code === '23514' || error.code === '22P02') {
      return res.status(400).json({
        error: 'Datos inválidos (revisa nota_final entre 0 y 20 o estado)',
      });
    }
    res.status(500).json({ error: 'Error interno al registrar la matrícula' });
  }
};

// PUT /api/matriculas/:id
const updateMatricula = async (req, res) => {
  const { id } = req.params;
  const { estado, nota_final } = req.body;

  if (estado && !ESTADOS_MATRICULA.includes(estado)) {
    return res.status(400).json({
      error: `Estado inválido. Valores permitidos: ${ESTADOS_MATRICULA.join(', ')}`,
    });
  }

  try {
    const result = await pool.query(
      `UPDATE matriculas
       SET estado     = COALESCE($1, estado),
           nota_final = COALESCE($2, nota_final)
       WHERE id = $3
       RETURNING *`,
      [estado ?? null, nota_final ?? null, id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Matrícula no encontrada' });
    }
    res.json(result.rows[0]);
  } catch (error) {
    console.error('Error al actualizar matrícula:', error);
    if (error.code === '23514' || error.code === '22P02') {
      return res.status(400).json({
        error: 'Datos inválidos (revisa nota_final entre 0 y 20 o estado)',
      });
    }
    res.status(500).json({ error: 'Error interno al actualizar la matrícula' });
  }
};

// DELETE /api/matriculas/:id
const deleteMatricula = async (req, res) => {
  const { id } = req.params;
  try {
    const result = await pool.query(
      'DELETE FROM matriculas WHERE id = $1 RETURNING *',
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Matrícula no encontrada' });
    }
    res.json({ mensaje: 'Matrícula eliminada correctamente', matricula: result.rows[0] });
  } catch (error) {
    console.error('Error al eliminar matrícula:', error);
    res.status(500).json({ error: 'Error interno al eliminar la matrícula' });
  }
};

module.exports = {
  getMatriculas,
  getMatriculaById,
  createMatricula,
  updateMatricula,
  deleteMatricula,
};
