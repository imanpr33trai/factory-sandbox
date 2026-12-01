// In-memory authentication session stub.
//
// Out of scope: real auth, cookies, tokens, or any database/storage integration.
const sessions = new Map();

function createSession(data = {}) {
  const id = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
  const session = { id, createdAt: Date.now(), data };
  sessions.set(id, session);
  return session;
}

function getSession(id) {
  return sessions.get(id);
}

function clearSession(id) {
  sessions.delete(id);
}

module.exports = { createSession, getSession, clearSession };
