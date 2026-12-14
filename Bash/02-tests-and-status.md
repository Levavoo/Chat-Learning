---
type: learnpaper
kind: concept
technology: Bash
chapter: "02"
level: beginner
status: draft
tags: [bash, scripting]
---

# Read [[ -z "$commits" ]] aloud

A **conditional expression** is a concept in Bash. It answers a question by returning a status. Bash treats zero as success and a nonzero status as failure.

```bash
commits=''
if [[ -z "$commits" ]]; then
    printf 'No commits found\n'
else
    printf '%s\n' "$commits"
fi
```

Read the first branch as “If the length of the text in commits is zero, print No commits found.” `[[` opens the test. `]]` closes it. The semicolon ends the test command before `then`. `fi` ends the whole decision.

| Test | Question |
|---|---|
| `[[ -z "$value" ]]` | Is the string empty? |
| `[[ -n "$value" ]]` | Is there at least one character? |
| `[[ "$old" == "$new" ]]` | Are these strings equal? |
| `[[ "$count" -gt 0 ]]` | Is the integer greater than zero? |
| `[[ "$count" -eq 0 ]]` | Does the integer equal zero? |
| `[[ -f "$path" ]]` | Is this a regular file? |
| `[[ ! -d "$path" ]]` | Is this path absent or something other than a directory? |

## See the status yourself

```bash
commits='0'
[[ -z "$commits" ]]
printf 'status=%s\n' "$?"
```

This prints `status=1`. The string `0` contains one character. A space also counts. `$?` refers to the previous command, so inspect it immediately. With `set -u` an unset variable can stop a script. `[[ -z "${commits:-}" ]]` deliberately treats missing and empty alike.

`a && b` runs b after success. `a || b` runs b after failure. With `a && b || c`, c also runs if b fails. Use `if` when you need separate branches.

## Try it

Try `''`, `' '` and `'[]'`. Only the first passes `-z`. For a JSON array, use `jq 'length'` to count its elements.

- [ ] I can explain why an empty JSON array can pass the Bash test for nonempty text.

## Related notes and sources

[[Bash/README|Bash guide]] · [[Jq/README|jq guide]] · [Bash manual](https://www.gnu.org/software/bash/manual/bash.html)
