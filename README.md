# Invium

**Invium** is a NASM-inspired programming language designed to address the shortcomings of NASM by providing a cleaner, simpler syntax while retaining full low-level control over hardware.

> **Status:** Early prototype / Work in Progress (WIP). Expect rough edges, breaking changes, and incomplete features.

## Goals
- Simplify the boilerplate and syntax quirks of traditional NASM assembly.
- Keep full, direct control over hardware, registers, and memory.
- Provide a straightforward toolchain written in assembly itself.

## Project Structure
- `main.asm` — compiler entry point
- `lexer/` — lexical analyzer (`lexer.asm`)
- `token/` — token definitions (`token.asm`)
- `parser/` — parser (`parser.asm`)
- `codegen/` — code generator (`emit.asm`)
- `errors/` — error handling (`errors.asm`)
- `platform/` — Windows / PE platform layer (`windows.asm`, `imports.inc`, `pe_compiler.inc`)
- `common/` — shared data and macros (`data.inc`, `macros.inc`)
- `tests/` — test cases and build scripts (`boot.invm`, `Makefile`)

## Building & Running
See `tests/Makefile` for the current build workflow and test setup.

## License
MIT