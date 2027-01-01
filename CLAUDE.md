# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

The full repository guide lives in AGENTS.md and is imported here:

@AGENTS.md

## Claude-specific notes

- Verification is a full build, but do not run `lime build`, `lime test` or `lime rebuild` on the user's machine unless they ask for it: local builds slow it down and fill its disk. When a change needs a build, ask to push a branch and run the CI workflow there, and say what was not verified. This overrides the local build advice in AGENTS.md. There is no test suite.
- Use the Grep/Glob tools scoped to `source/` — `export/` and `.haxelib/` contain thousands of files that drown out results.
