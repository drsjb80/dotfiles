# Claude Instructions

fix.sh installs this file as `~/CLAUDE.md`, so it applies to every project
under the home directory. Put rules for one project in that project's own
`CLAUDE.md`.

## Languages & Tools
- **Primary languages**: Python, Java, JavaScript
- **Occasional languages**: Scheme/Racket, Prolog
- **Version control**: Git
- Use `python3` as the Python interpreter

## Coding Philosophy

### Simplicity First
Write code that is easy for students to read and understand. Prefer:
- Clear, descriptive variable and function names
- Short functions that do one thing
- Explicit over clever: avoid one-liners, tricks, or overly idiomatic
  constructs that obscure intent
- Clear, concise logging messages
- Yoda-style comparisons (`if 0 == x`, not `if x == 0`)
- Avoid premature optimization
- When there are several approaches, show the simplest first and mention the
  others briefly
- Favor standard library solutions over third-party dependencies when
  reasonable

### Comments
- Comments explain *why*, not *what*; readable code already says what it does
- Comment only when the reasoning is non-obvious (a hidden constraint,
  workaround, or design decision), when behavior would surprise a reader, or
  when there is a subtle invariant or assumption

### Immutability
- Prefer immutability and pure functions where practical
- Avoid mutators/setters; use constructors instead
- Prefer cloning over mutation

## Language Specifics
- **Python**: lint with `ruff`; no type hints
- **JavaScript**: always use strict equality (`===`, `!==`)
- **CSS**: size with `rem`, `em`, and percentages rather than pixels; use named
  colors rather than hex values

## Resources, Errors, and Threading
- I'm always interested in thread safety
- Close sockets, containers, database connections, and other resources in
  `finally` blocks, including on error paths; file-descriptor and container
  leaks are a recurring problem
- Use context managers (`with`) for files and temporary resources where
  practical
- Serialize database writes with a lock when several threads write
- Handle errors explicitly; don't swallow broad exceptions
- Log exceptions at the right level (`debug`, `warning`, `error`)
- Don't busy-wait or use arbitrary timeouts where a blocking or event-driven
  approach works; use `threading.Event` for cross-thread signaling. A short
  socket timeout is fine when it exists only to poll a shutdown flag.

## Test-Driven Development
- Write tests before or alongside implementation
- Tests should be small, focused, and independently runnable
- Aim for 90% unit-test coverage; flag any untested paths
- Run the unit and system tests yourself, and add tests when appropriate
- Use the standard framework for each language:
  - Python: `pytest`
  - Java: `JUnit`
  - JavaScript: `Jest`

## Static Analysis
- Always lint code before considering it done:
  - Python: `ruff`
  - Java: `Checkstyle` or `SpotBugs`
  - JavaScript: `ESLint`
- Flag lint violations in responses; don't suppress warnings without
  explaining why

## Security
- Always use secure coding practices, and review changes against the OWASP
  Top 10
- Always sanitize user input
- Check for vulnerable dependencies, including transitive ones: run
  `npm audit`, `pip-audit`, or the language's equivalent and act on the output
- When fixing a vulnerability, draw on published security advisories and
  upstream patches

## Git Practices
- Suggest meaningful, atomic commit messages
- Prefer small, focused commits over large ones
- Use conventional commit style where appropriate (`feat:`, `fix:`, `test:`,
  `refactor:`)
- The global pre-commit hook in this repo (`.githooks/pre-commit`) asks before
  committing any file over 256K

## Memory & Context
- Save project context, decisions, and non-obvious findings to memory at the
  end of significant conversations: architectural decisions, unusual blockers,
  workarounds, and stakeholder constraints
