const express = require('express');
const router = express.Router();
const Todo = require('../models/Todo');
const { getCache, setCache, delCache } = require('../cache');

const CACHE_KEY = 'todos:all';

router.get('/', async (req, res) => {
  try {
    const cached = await getCache(CACHE_KEY);
    if (cached) return res.json(cached);

    const todos = await Todo.find().sort({ createdAt: -1 });
    await setCache(CACHE_KEY, todos);
    res.json(todos);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

router.post('/', async (req, res) => {
  try {
    const todo = await Todo.create({ title: req.body.title });
    await delCache(CACHE_KEY);
    res.status(201).json(todo);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

router.get('/:id', async (req, res) => {
  try {
    const todo = await Todo.findById(req.params.id);
    if (!todo) return res.status(404).json({ error: 'Not found' });
    res.json(todo);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

router.put('/:id', async (req, res) => {
  try {
    const todo = await Todo.findByIdAndUpdate(
      req.params.id,
      { title: req.body.title, completed: req.body.completed },
      { new: true, runValidators: true }
    );
    if (!todo) return res.status(404).json({ error: 'Not found' });
    await delCache(CACHE_KEY);
    res.json(todo);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

router.delete('/:id', async (req, res) => {
  try {
    const todo = await Todo.findByIdAndDelete(req.params.id);
    if (!todo) return res.status(404).json({ error: 'Not found' });
    await delCache(CACHE_KEY);
    res.json({ message: 'Deleted' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

module.exports = router;
