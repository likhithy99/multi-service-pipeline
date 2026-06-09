import { useState, useEffect, useCallback } from 'react';
import './App.css';

const API = '/api/todos';

export default function App() {
  const [todos, setTodos] = useState([]);
  const [input, setInput] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  const fetchTodos = useCallback(async () => {
    try {
      const res = await fetch(API);
      if (!res.ok) throw new Error('Failed to fetch todos');
      setTodos(await res.json());
      setError(null);
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { fetchTodos(); }, [fetchTodos]);

  async function addTodo(e) {
    e.preventDefault();
    const title = input.trim();
    if (!title) return;
    try {
      const res = await fetch(API, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ title }),
      });
      if (!res.ok) throw new Error('Failed to add todo');
      setInput('');
      fetchTodos();
    } catch (e) {
      setError(e.message);
    }
  }

  async function toggleTodo(todo) {
    try {
      const res = await fetch(`${API}/${todo._id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ title: todo.title, completed: !todo.completed }),
      });
      if (!res.ok) throw new Error('Failed to update todo');
      fetchTodos();
    } catch (e) {
      setError(e.message);
    }
  }

  async function deleteTodo(id) {
    try {
      const res = await fetch(`${API}/${id}`, { method: 'DELETE' });
      if (!res.ok) throw new Error('Failed to delete todo');
      fetchTodos();
    } catch (e) {
      setError(e.message);
    }
  }

  const remaining = todos.filter((t) => !t.completed).length;

  return (
    <div className="container">
      <header>
        <h1>Todos</h1>
        {!loading && (
          <span className="counter">{remaining} remaining</span>
        )}
      </header>

      <form onSubmit={addTodo} className="add-form">
        <input
          value={input}
          onChange={(e) => setInput(e.target.value)}
          placeholder="What needs to be done?"
          aria-label="New todo"
        />
        <button type="submit" disabled={!input.trim()}>Add</button>
      </form>

      {error && <p className="error">{error}</p>}

      {loading ? (
        <p className="loading">Loading…</p>
      ) : todos.length === 0 ? (
        <p className="empty">No todos yet. Add one above.</p>
      ) : (
        <ul className="todo-list">
          {todos.map((todo) => (
            <li key={todo._id} className={todo.completed ? 'done' : ''}>
              <button
                className="check-btn"
                onClick={() => toggleTodo(todo)}
                aria-label={todo.completed ? 'Mark incomplete' : 'Mark complete'}
              >
                {todo.completed ? '✓' : '○'}
              </button>
              <span className="title">{todo.title}</span>
              <button
                className="delete-btn"
                onClick={() => deleteTodo(todo._id)}
                aria-label="Delete todo"
              >
                ✕
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
