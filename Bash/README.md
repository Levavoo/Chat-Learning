---
type: navigation
kind: language
status: draft
tags: [bash, scripting]
---

# Bash for reading CI scripts

Bash is one shell and has its own scripting language. Start by finding the command or test that owns an option. In `while IFS= read -r line`, that command is `read`.

Use Bash in WSL Ubuntu. Run the examples from the root of this checkout. The Git history exercise needs two commits. The worked examples were checked locally with Bash and jq 1.7. Practice variations are for you to try.

## Reading order

- [00 · Shell, Bash, terminal and WSL](00-shell-and-bash.md)
- [01 · Where does $commits get its value?](01-variables-and-functions.md)
- [02 · Read  -z "$commits"  aloud](02-tests-and-status.md)
- [03 · How while IFS= read -r line works](03-while-ifs-read.md)
- [04 · Filter release commits and count the remaining lines](04-pipes-grep-and-counts.md)
- [05 · From two Git versions to a change list](05-git-inputs.md)
- [06 · Running, sourcing and exporting](06-running-shell-scripts.md)
- [07 · Why separate .sh and .bats files?](07-bash-and-bats.md)

## Quick lookup

| Syntax | Read it as |
|---|---|
| `"$name"` | Use the value as one argument. |
| `$(...)` | Capture the command’s printed output. |
| `[[ -z "$x" ]]` / `[[ -n "$x" ]]` | Is the string empty / nonempty? |
| `IFS= read -r line` | Read a line preserving edge spaces and backslashes. |
| `IFS=$'\t' read -r a b` | Split on tabs into two variables. |
| `< file` / `<<< "$x"` | Read from a file / feed text plus a newline. |
| `grep -vE` | Exclude lines matching an extended regular expression. |
| `wc -l` / `wc -w` | Count newlines / words. |
| `git branch -r` | List remote-tracking branches. |
| `jq -r` | Print string contents without JSON quoting. |

Use `help read` for a Bash builtin, `help test` for common test operators and `grep --help` for grep.

[[Home]] · [[Jq/README|jq guide]] · [Bash manual](https://www.gnu.org/software/bash/manual/bash.html)
