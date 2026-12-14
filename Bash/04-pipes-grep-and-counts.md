---
type: learnpaper
kind: concept
technology: Bash
chapter: "04"
level: beginner
status: draft
tags: [bash, scripting]
---

# Filter release commits and count the remaining lines

A **pipeline** connects commands. Bash sends the standard output of the command on the left into the standard input of the next. Each command interprets its own options.

```bash
commits=$'a1 chore(version): 1.2.0\nb2 fix: keep spaces\nc3 chore(deploy): QA'
printf '%s\n' "$commits" | grep -vE '^[0-9a-f]+ chore\((version|deploy)\):'
```

Only `b2 fix: keep spaces` remains. Read the pattern from left to right.

| Piece | Meaning |
|---|---|
| `-v` | Keep lines that do **not** match. |
| `-E` | Use extended regular expressions, enabling grouping, alternatives and `+`. |
| `^` | Match the beginning of the line. |
| `[0-9a-f]+ ` | Match one or more lowercase hexadecimal characters followed by one space. |
| `chore\(` | Match the word and a literal opening parenthesis. |
| `(version\|deploy)` | Choose either word. These unescaped parentheses group alternatives. |
| `\):` | Match a literal closing parenthesis followed by a colon. |

This recognizes a message convention. It cannot prove who authored a commit. If the lines contain only subjects, remove the hash and space from the pattern.

## Count the right thing

```bash
printf '%s\n' 'b2 fix: keep spaces' | wc -l
printf '%s\n' 'b2 fix: keep spaces' | wc -w
```

Expect `1` newline and `4` words. Printing an empty string with a newline still counts as one line. For JSON, count the array before turning it into text.

## What if every line was filtered out?

GNU grep returns `0` for a selected line, `1` for no selected lines and `2` for an error. A blanket `|| true` hides both cases. In a script that treats no matches as normal, handle status 1 explicitly.

```bash
if kept=$(printf '%s\n' 'a1 chore(version): 1.2' | grep -vE '^[0-9a-f]+ chore\(version\):'); then
    printf '%s\n' "$kept"
else
    status=$?
    if [[ "$status" -eq 1 ]]; then
        printf 'No feature commits\n'
    else
        printf 'Filter failed (%s)\n' "$status" >&2
    fi
fi
```

By default the last command determines the pipeline status. `set -o pipefail` makes the rightmost failing command determine it if any fail. This matters when `wc` succeeds despite an earlier failure. `set -e` can stop a script on unhandled failures, with exceptions including tests used by `if`.

## Try it

Add `d4 chore(docs): update guide` to the input. It should survive. Remove `-v` to see exactly what the pattern matched.

- [ ] I can explain why an empty result and a failed command need different handling.

## Related notes and sources

[[Bash/README|Bash guide]] · [[Jq/README|jq guide]] · [Bash manual](https://www.gnu.org/software/bash/manual/bash.html) · [GNU grep](https://www.gnu.org/software/grep/manual/grep.html) · [wc](https://www.gnu.org/software/coreutils/manual/html_node/wc-invocation.html)
