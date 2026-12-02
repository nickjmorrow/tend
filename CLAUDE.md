# Tend

See `README.md` for the layout and how to build. This repo is public: sample changes, tests and docs use invented data only, never real rules, memory or names. Plans and specs (`docs/superpowers/`) stay out of git.

- Before calling a change done, run `scripts/check` (format, lint, the UI test suite). `scripts/check --fast` is format and lint only; `swiftformat .` fixes formatting. Lint and format rules: `.swiftlint.yml`, `.swiftformat`. CI runs the same script once per push to `main` (`.github/workflows/ci.yml`); keep CI to that one job.
