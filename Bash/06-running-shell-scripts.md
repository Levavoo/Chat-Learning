---
type: learnpaper
kind: concept
technology: Bash
chapter: "06"
level: beginner
status: draft
tags: [bash, shell, wsl]
---

# Who interprets my script, and where do its variables go?

I can run the same file several ways. The key concepts are **which interpreter reads it** and **whether it runs in my current shell**. They explain why my helper function can disappear or my exported value can survive.

## A file ending in .sh

| Invocation from Bash | Who reads the file? | What stays in my shell? |
|---|---|---|
| `./example.sh` | For an executable script with a valid shebang, Linux starts the named interpreter. | Changes to the child’s own variables stay in that child. |
| `bash example.sh` | A new Bash process, even if the shebang names another interpreter. | The parent keeps its own variables. |
| `sh example.sh` | The selected sh implementation. Bash-only syntax may fail. | The parent keeps its own variables. |
| `source ./example.sh` or `. ./example.sh` | My current Bash reads and executes the lines. | Functions, assignments and directory changes can remain. |

The extension is a naming convention. `#!/usr/bin/env bash` asks `env` to find Bash through `PATH` on direct execution. Explicitly invoking `sh` bypasses that choice. Sourcing also executes top-level commands, so I check the file before loading it.

## Experiment 1 · A variable crosses a process boundary

Run the whole block in Bash. The parentheses isolate this exercise from the rest of the session.

```bash
(
    unset DEMO_STAGE
    DEMO_STAGE=qa
    printf 'Parent: %s\n' "$DEMO_STAGE"
    bash -c 'printf "Before export: %s\n" "${DEMO_STAGE:-missing}"'
    export DEMO_STAGE
    bash -c 'printf "After export: %s\n" "$DEMO_STAGE"; DEMO_STAGE=prod'
    printf 'Parent again: %s\n' "$DEMO_STAGE"
)
```

```text
Parent: qa
Before export: missing
After export: qa
Parent again: qa
```

`bash -c` runs the next argument as Bash code. Single quotes leave the dollar expressions for that new Bash to expand. `export` includes the variable in the environment of subsequently launched programs. A child gets a copy. Changing it to `prod` cannot change the parent’s value.

This explains the [15 December token experiment](../My_Workspace/15.12.md). A variable in one terminal may be absent from another. Exporting it does not change existing processes or future unrelated sessions.

## Experiment 2 · Keep a function after loading a file

In an empty practice directory, save the following as `example.sh`.

```bash
#!/usr/bin/env bash
print_stage() {
    printf 'Stage: %s\n' "$1"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    print_stage "direct"
fi
```

Then run the following in Bash.

```bash
bash example.sh
source ./example.sh
print_stage qa
```

The output is `Stage: direct` followed by `Stage: qa`. Sourcing the file prints nothing here. `BASH_SOURCE[0]` identifies the file containing this code. In a normal direct run it matches `$0`, the script name. When sourced from an interactive Bash, `$0` refers to the shell. The condition skips the direct call but still defines `print_stage`.

## Which syntax needs Bash?

| Task | Portable sh form | Bash feature |
|---|---|---|
| Test for empty text | `[ -z "$value" ]` | `[[ -z "$value" ]]` |
| Load another file | `. ./example.sh` | `source ./example.sh` |
| Store a set of keys | No standard associative array | `declare -A seen=()` in Bash 4+ |

The promotion helper uses an associative array, `${to_env^^}` and here-strings. Run the interpreter checks [from lesson 00](00-shell-and-bash.md) inside the actual job environment too. A working WSL setup tells me about my laptop. The runner image provides its own tools.

## Practice

Change `qa` to `dev` in the last function call. Only the second output line should change. Run `bash -n example.sh` to check syntax without executing the file. The two experiments above were checked locally with Bash.

- [ ] I can explain why exporting a variable affects a new child process.
- [ ] I can explain why sourcing the helper makes its function available.
- [ ] I can choose a suitable interpreter for a script that uses associative arrays.

## Related notes and sources

[Bash guide](README.md) · [Daily workflow](../My_Workspace/Workflow.md) · [GNU Bash manual](https://www.gnu.org/software/bash/manual/bash.html) · [POSIX shell language](https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html)
