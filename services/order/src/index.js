const express = require('express');
const app = express();
app.use(express.json());
const PORT = process.env.PORT || 3002;
const orders = new Map();

app.get('/health', (req, res) => res.json({ status: 'ok', service: 'order-service', ts: Date.now() }));
app.get('/ready', (req, res) => res.json({ status: 'ready' }));
app.post('/orders', (req, res) => {
  const { userId, items } = req.body;
  if (!userId || !items?.length) return res.status(400).json({ error: 'userId and items required' });
  const order = { id: `ord_${Date.now()}`, userId, items, status: 'placed', total: items.reduce((s, i) => s + i.price * i.qty, 0), createdAt: new Date() };
  orders.set(order.id, order);
  res.status(201).json(order);
});
app.get('/orders/:id', (req, res) => {
  const o = orders.get(req.params.id);
  if (!o) return res.status(404).json({ error: 'not found' });
  res.json(o);
});
app.patch('/orders/:id/status', (req, res) => {
  const o = orders.get(req.params.id);
  if (!o) return res.status(404).json({ error: 'not found' });
  o.status = req.body.status;
  res.json(o);
});
app.listen(PORT, () => console.log(`order-service on ${PORT}`));
