const test = require("node:test");
const assert = require("node:assert");
const { greet } = require("../src/greet.js");

test("greet uses default name", () => {
  assert.equal(greet(), "Hello, world!");
});

test("greet uses custom name", () => {
  assert.equal(greet("Ada"), "Hello, Ada!");
});

test("greet with empty name uses default", () => {
  assert.equal(greet(""), "Hello, world!");
});
