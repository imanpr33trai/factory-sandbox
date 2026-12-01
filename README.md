# factory-sandbox

## Usage

```js
const { greet } = require("./src/greet.js");

// default name
greet(); // "Hello, world!"

// custom name
greet("Ada"); // "Hello, Ada!"
```

## Farewell

```js
const { farewell } = require("./src/farewell.js");

// default name
farewell(); // "Goodbye, world!"

// custom name
farewell("Ada"); // "Goodbye, Ada!"
```

## Goodbye

```js
const { goodbye } = require("./src/goodbye.js");

// default name
goodbye(); // "Bye, world!"

// custom name
goodbye("Ada"); // "Bye, Ada!"
```

## Contributing

### Open an issue
Found a bug or have a feature idea? Open an issue on GitHub. Describe what you observed, what you expected, and how to reproduce it. Screenshots or logs are welcome.

### Open a pull request
1. Fork the repo and create a branch from `main`.
2. Make your changes. Keep them small and focused.
3. Run the checks (see below) and make sure they pass.
4. Open a pull request against `main` and describe what changed and why.

Do not touch `src/`, `test/`, `.factory/`, `.github/`, or workflow files unless the issue explicitly asks for it.

### Commit style
Use [Conventional Commits](https://www.conventionalcommits.org/). Prefix each commit with one of:

- `feat:` — a new feature
- `fix:` — a bug fix
- `docs:` — documentation only
- `test:` — adding or fixing tests
- `chore:` — maintenance or tooling

Example: `feat: add greet function`

### Checks
Run the test suite to confirm nothing broke:

```sh
node --test
```
