const express = require('express');
const cors = require('cors');
require('dotenv').config();

const cursosRoutes = require('./routes/cursosRoutes');
const matriculasRoutes = require('./routes/matriculasRoutes');

const app = express();
app.use(cors());
app.use(express.json());

app.use('/api/cursos', cursosRoutes);
app.use('/api/matriculas', matriculasRoutes);

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Servidor corriendo en http://localhost:${PORT}`);
});
