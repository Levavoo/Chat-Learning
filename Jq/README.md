---
type: navigation
kind: tool
status: draft
tags: [jq, scripting]
---

# jq for reading CI scripts

jq is a command-line tool with a language for working with JSON. Start with the shape of the input, then follow what each filter produces.

Use Bash in WSL Ubuntu. Run the examples from the root of this checkout. Check `jq --version` first. The [compare response](examples/compare.json) and [MR lookups](examples/links.json) are fictional offline examples. The worked examples were checked locally with Bash and jq 1.7. Practice variations are for you to try.

## Reading order

- [01 · Read a JSON response one step at a time](01-json-and-filters.md)
- [02 · Why jq -r and read -r do different things](02-raw-output-and-pipes.md)
- [03 · Which merge requests belong in the list?](03-select-and-deduplicate.md)
- [04 · Pass Bash values into jq and build JSON](04-arguments-and-payloads.md)
- [05 · Practice reading one commit at a time](05-practice-commit-loop.md)

## Quick lookup

| Syntax | Read it as |
|---|---|
| `.` / `.key` | Current value / named field. |
| `.[0]` / `.[]` | First array item / each value separately. |
| `[filter]` | Collect results in one array. |
| `-r` / `-c` | Raw string output / compact JSON. |
| `-n` / `-e` | Start without reading input / set status from the result. |
| `--arg` / `--argjson` | Pass text / pass a parsed JSON value. |
| `length` / `select(...)` | Measure the current value / keep matching inputs. |
| `unique_by(.iid)` | Sort and keep one record per MR number in a single project. |
| `\(.title)` | Insert a field inside a jq string. |

Use `jq --help` for command options and the manual for filters such as `select`.

[[Home]] · [[Bash/README|Bash guide]] · [jq manual](https://jqlang.org/manual/)
