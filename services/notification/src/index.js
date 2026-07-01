const express = require('express');
const app = express();
app.use(express.json());
const PORT = process.env.PORT || 3003;

app.get('/health', (req, res) => res.json({ status: 'ok', service: 'notification-service', ts: Date.now() }));
app.get('/ready', (req, res) => res.json({ status: 'ready' }));
app.post('/notify', (req, res) => {
  const { userId, type, message } = req.body;
  if (!userId || !type || !message) return res.status(400).json({ error: 'userId, type, message required' });
  console.log(JSON.stringify({ level: 'info', event: 'notification_sent', userId, type, message, ts: new Date() }));
  res.json({ sent: true, userId, type, ts: new Date() });
});
app.listen(PORT, () => console.log(`notification-service on ${PORT}`));
