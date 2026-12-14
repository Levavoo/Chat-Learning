---
type: learnpaper
kind: command
technology: Bash
chapter: "03"
level: beginner
status: draft
tags: [bash, scripting]
---

# How while IFS= read -r line works

`read` is a Bash **builtin command**. It takes one record from standard input and assigns the contents to variables. The surrounding `while` repeats the body for each successful read.

```bash
commits=$'  a1 fix: keep spaces  \nb2 docs: C:\\notes'
count=0
while IFS= read -r line; do
    count=$((count + 1))
    printf '%s <%s>\n' "$count" "$line"
done <<< "$commits"
```

```text
1 <  a1 fix: keep spaces  >
2 <b2 docs: C:\notes>
```

## Start reading at the bottom

| Piece | What Bash does |
|---|---|
| `<<< "$commits"` | Supplies the text to the loop and appends a newline. This is a here-string. |
| `while` | Runs the next command as a test before each iteration. |
| `IFS=` | Sets the Internal Field Separator to an empty value for this read. Leading and trailing spaces survive. |
| `read -r line` | Reads through a newline, removes that delimiter and keeps backslashes literal. `line` is the destination name. |
| `do … done` | Runs the body after each successful read. At the end of the input the next read fails and the loop stops. |
| `$((count + 1))` | Calculates a number. Compare with `$(command)`, which captures output. |

## When you actually want columns

```bash
row=$'M\tdocs/first draft.md'
while IFS=$'\t' read -r status path; do
    printf 'status=<%s> path=<%s>\n' "$status" "$path"
done <<< "$row"
```

`$'\t'` means an actual tab. The first field becomes `M` and the second becomes `docs/first draft.md`. Spaces inside the path stay intact. Consecutive tab separators can collapse because tabs are IFS whitespace. A Git rename can have two paths. This simple two-column reader assumes ordinary rows.

## Three traps

- An empty here-string still supplies one newline. Check `[[ -n "$commits" ]]` first if zero lines should mean zero iterations.
- `producer | while …` usually runs the loop in a Bash subshell. A counter changed there may disappear. `done < <(producer)` feeds a command’s output to a loop in the current shell. The first `<` redirects input and `<(...)` is process substitution. Check the producer separately if its success matters.
- For a file whose last line may lack a newline, use `while IFS= read -r line || [[ -n "$line" ]]; do` with `done < "$file"`. This handles a final partial line.

## Try it

Remove only `-r` in the first loop and watch the backslash disappear. Restore it and remove only `IFS=`. The spaces at the edges of the first line disappear.

- [ ] I can choose between preserving a whole line and splitting a tab-separated row.

## Related notes and sources

[[Bash/README|Bash guide]] · [[Jq/README|jq guide]] · [Bash manual](https://www.gnu.org/software/bash/manual/bash.html)
