const test = require("node:test");
const assert = require("node:assert");
const { createSession, getSession, clearSession } = require("../../src/auth/session.js");

test("createSession returns a session with an id and data", () => {
  const session = createSession({ user: "Ada" });
  assert.ok(session.id);
  assert.deepEqual(session.data, { user: "Ada" });
  assert.ok(Number.isFinite(session.createdAt));
});

test("getSession returns the created session by id", () => {
  const session = createSession({ user: "Ada" });
  assert.deepEqual(getSession(session.id), session);
});

test("getSession returns undefined for an unknown id", () => {
  assert.equal(getSession("nope"), undefined);
});

test("clearSession removes the session", () => {
  const session = createSession({ user: "Ada" });
  clearSession(session.id);
  assert.equal(getSession(session.id), undefined);
});
