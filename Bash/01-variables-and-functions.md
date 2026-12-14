---
type: learnpaper
kind: concept
technology: Bash
chapter: "01"
level: beginner
status: draft
tags: [bash, scripting]
---

# Where does $commits get its value?

Bash is a shell and a programming language. The concept here is **data flow**. A function can print text for another command to use and separately report whether it succeeded.

```bash
format_commit() {
    local sha="$1"
    local title="$2"
    printf '%s %s\n' "$sha" "$title"
}

commits=$(format_commit a1b2 'fix: keep spaces')
printf '<%s>\n' "$commits"
```

You should see `<a1b2 fix: keep spaces>`. Follow the line starting with `commits=` first.

1. `$(...)` runs the command inside and captures its standard output. The first argument becomes `$1`. Single quotes keep the title together as `$2`.
2. `local` keeps each name inside the function’s scope. An assignment has no spaces around `=`.
3. `printf` fills each `%s` with a string. `\n` ends the line. Command substitution removes trailing newlines but keeps internal ones.
4. `"$commits"` expands the variable as one argument. `'$commits'` would print the literal dollar sign and name.

## Two ways to get information back

`return 1` reports a status to the caller. To send a title back, print it. A debug message printed to standard output would also end up in `commits`. Send diagnostics to standard error with `printf 'Reading commits\n' >&2`.

In a script, `"$@"` passes all positional arguments separately. `"$1"` passes only the first. Braces in `"${sha}_summary"` delimit a name when more text follows.

## Try it

Change the title to `'fix: one   two'`. All three spaces should survive. Then replace `"$commits"` in the last line with `'$commits'` and predict the result.

- [ ] I can explain why the function prints a line but the terminal initially shows only the final formatted result.

## Related notes and sources

[[Bash/README|Bash guide]] · [[Jq/README|jq guide]] · [Bash manual](https://www.gnu.org/software/bash/manual/bash.html)
