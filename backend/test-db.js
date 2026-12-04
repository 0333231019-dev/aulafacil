cat << 'EOF' > test-db.js
const pool = require('./src/config/db');

pool.query('SELECT NOW()')
  .then(r => {
    console.log('Conectado a Supabase:', r.rows[0]);
    process.exit(0);
  })
  .catch(e => {
    console.error('Error:', e);
    process.exit(1);
  });
EOF
node test-db.js
