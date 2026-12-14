---
type: learnpaper
kind: concept
technology: jq
chapter: "02"
level: beginner
status: draft
tags: [jq, scripting]
---

# Why jq -r and read -r do different things

The concept here is **how a command represents text**. Find the command immediately before the option. Each program defines its own meaning for `-r`.

```bash
jq '.commits[0].title' Jq/examples/compare.json
jq -r '.commits[0].title' Jq/examples/compare.json
```

```text
"fix: keep spaces"
fix: keep spaces
```

The first line is a valid JSON string, including quotation marks. `--raw-output` writes the contents of a string directly. Numbers and objects still use JSON formatting. `read -r` instead tells Bash to preserve backslashes while reading.

## Read the two pipes separately

```bash
response=$(cat Jq/examples/compare.json)
printf '%s\n' "$response" | jq -r '.commits[] | "\(.id) \(.title)"'
```

1. Bash captures the file as text. `printf` sends that text through the **outer pipe** to jq.
2. The single quotes protect the jq program from Bash. jq parses the input and emits one object at a time from `.commits[]`.
3. The **inner pipe** gives each object to the string expression. Inside jq’s double quotes, `\(.id)` inserts the current ID. The space is literal, then `\(.title)` inserts the title.
4. `-r` prints the resulting strings. The first is `a1 fix: keep spaces`. This matches the layout of `git log --format='%H %s'` with shorter sample IDs.

## Preserve records that contain newlines

```bash
printf '%s\n' '{"title":"first\nsecond"}' | jq -r '.title'
printf '%s\n' '{"title":"first\nsecond"}' | jq -c '.'
```

Raw text occupies two lines here. Compact JSON stays on one line with an escaped newline. Prefer `-c` when another program must read one complete object per line.

## Try it

Remove only `-r` from the two-pipe example. Predict where the extra quotation marks appear. Then replace `.title` with `.id` inside the string.

- [ ] I can identify which pipe Bash interprets and which pipe jq interprets.

## Related notes and sources

[[Jq/README|Jq guide]] · [[Bash/README|Bash guide]] · [jq manual](https://jqlang.org/manual/) · [[Bash/03-while-ifs-read]]
