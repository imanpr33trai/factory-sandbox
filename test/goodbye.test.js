const test = require("node:test");
const assert = require("node:assert");
const { goodbye } = require("../src/goodbye.js");

test("goodbye uses default name", () => {
  assert.equal(goodbye(), "Bye, world!");
});

test("goodbye uses custom name", () => {
  assert.equal(goodbye("Ada"), "Bye, Ada!");
});
