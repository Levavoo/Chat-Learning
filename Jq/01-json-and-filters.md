---
type: learnpaper
kind: tool
technology: jq
chapter: "01"
level: beginner
status: draft
tags: [jq, scripting]
---

# Read a JSON response one step at a time

`jq` is a **command-line tool**. You give it JSON and a small program called a filter. The dot means “the value I am looking at right now”.

From the repository root, use [compare.json](examples/compare.json). A fixture is saved example data that lets you repeat a test offline. The outer braces `{}` hold an object with a field named `commits`. Its value is an array `[]` containing three objects.

```bash
jq '.' Jq/examples/compare.json
jq '.commits' Jq/examples/compare.json
jq '.commits[0]' Jq/examples/compare.json
jq '.commits[] | .title' Jq/examples/compare.json
```

| Filter | Current input | Output |
|---|---|---|
| `.` | Entire response | Same object, formatted for reading |
| `.commits` | Object | One array |
| `.commits[0]` | Object | First commit, counting from zero |
| `.commits[]` | Object | Three separate commit objects |
| `.commits[] \| .title` | Each commit reaches the right side | Three strings |
| `[.commits[].title]` | Object | One array containing three strings |

## Count before or after splitting?

```bash
jq '.commits | length' Jq/examples/compare.json
jq '.commits[] | length' Jq/examples/compare.json
```

The first prints `3` once. The second prints `2` three times because each commit object has two fields. A missing field normally gives `null`. Iterating over `null` with `[]` fails. Use `(.commits // [])[]` only when a missing field is expected. Otherwise it can hide an unexpected response.

## Try it

Try `jq '.commits[-1].id' Jq/examples/compare.json`. Expect `"c3"`. Now remove `.id` to inspect the whole last object.

- [ ] I can explain the difference between one array and a stream of three values.

## Related notes and sources

[[Jq/README|Jq guide]] · [[Bash/README|Bash guide]] · [jq manual](https://jqlang.org/manual/)
