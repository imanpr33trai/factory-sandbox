function greet(name = "world") {
  return `Hello, ${name || "world"}!`;
}

module.exports = { greet };
