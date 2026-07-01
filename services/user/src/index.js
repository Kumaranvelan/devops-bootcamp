const express = require('express');
const app = express();
app.use(express.json());
const PORT = process.env.PORT || 3001;

app.get('/health', (req, res) => res.json({ status: 'ok', service: 'user-service', ts: Date.now() }));
app.get('/ready', (req, res) => res.json({ status: 'ready' }));
app.post('/users/register', (req, res) => {
  const { name, email } = req.body;
  if (!name || !email) return res.status(400).json({ error: 'name and email required' });
  res.status(201).json({ id: `usr_${Date.now()}`, name, email });
});
app.post('/users/login', (req, res) => {
  if (!req.body.email) return res.status(400).json({ error: 'email required' });
  res.json({ token: `jwt_${Buffer.from(req.body.email).toString('base64')}` });
});
app.get('/users/:id', (req, res) => res.json({ id: req.params.id, name: 'Demo User', email: 'demo@example.com' }));
app.listen(PORT, () => console.log(`user-service on ${PORT}`));
