const test = require("node:test");
const assert = require("node:assert");
const { farewell } = require("../src/farewell.js");

test("farewell uses default name", () => {
  assert.equal(farewell(), "Goodbye, world!");
});

test("farewell uses custom name", () => {
  assert.equal(farewell("Ada"), "Goodbye, Ada!");
});
