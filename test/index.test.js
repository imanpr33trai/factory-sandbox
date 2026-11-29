const test = require("node:test");
const assert = require("node:assert");
test("version", () => assert.equal(require("../src/index.js").version, "0.0.0"));
