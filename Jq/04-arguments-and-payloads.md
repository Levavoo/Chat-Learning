---
type: learnpaper
kind: tool
technology: jq
chapter: "04"
level: beginner
status: draft
tags: [jq, scripting]
---

# Pass Bash values into jq and build JSON

`jq` is a **tool** you can use in both directions. It can extract fields from a response or build the JSON body of a request. This example only prints the body.

```bash
title='Fix "quoted" paths'
description=$'Changes:\n- keep spaces'
jq -n --arg title "$title" --arg body "$description" --argjson draft false \
    '{title: $title, description: $body, draft: $draft}'
```

```json
{
  "title": "Fix \"quoted\" paths",
  "description": "Changes:\n- keep spaces",
  "draft": false
}
```

- `-n` starts the filter once with null input. No file or pipe is needed.
- `--arg body "$description"` passes the Bash variable as a string named `$body` inside jq. Single quotes around the filter leave that name for jq to resolve.
- `--argjson draft false` parses a JSON value, producing a Boolean. `--arg draft false` would give the string `"false"`.
- `{title: $title}` constructs an object with a field named `title`. jq takes care of escaping quotation marks, newlines and backslashes.

## Use a JSON result in an if statement

```bash
if jq -e '.commits | length > 0' Jq/examples/compare.json > /dev/null; then
    printf 'Found commits\n'
fi
```

`-e` makes the status depend on the last result. A final `false` or `null` gives 1, any other result gives 0, and no valid result gives 4. Errors can also produce nonzero statuses. `> /dev/null` discards standard output so only the message appears. The number `0` counts as true in jq, so test `length > 0` explicitly.

## Try it

Run `jq -n --arg n 3 '$n | type'` and repeat with `--argjson`. Expect `"string"` and then `"number"`.

- [ ] I can tell which language expands each dollar sign in the payload command.

## Related notes and sources

[[Jq/README|Jq guide]] · [[Bash/README|Bash guide]] · [jq manual](https://jqlang.org/manual/)
