---
type: learnpaper
kind: concept
technology: Bash
chapter: "00"
level: beginner
status: draft
tags: [bash, shell, wsl]
---

# Is Bash a shell?

**Yes. A shell is a program that interprets commands. Bash is one particular shell.** Other shells include Zsh, Dash and PowerShell. Bash also gives its name to the language you use to write Bash scripts.

## What happens when I type a command?

Imagine I open the VS Code terminal in Ubuntu on WSL and type the following line inside a Git repository.

```bash
git log --oneline -5 | grep fix
```

| Part | Job |
|---|---|
| VS Code terminal | Displays the prompt, accepts my typing and shows the result. |
| WSL and Ubuntu | WSL provides the Linux environment on Windows. Ubuntu is the Linux distribution I am using. |
| Bash | Reads the line, interprets the pipe and starts the commands. |
| Git | Prints up to five recent commits. |
| grep | Prints lines containing `fix`. It may find none. |

```mermaid
flowchart TD
    T["Terminal receives the line"] --> B["Bash interprets it"]
    B -->|starts| G["git log"]
    B -->|starts| F["grep fix"]
    G -->|stdout through pipe| F
    F -->|matching lines| T
```

The terminal can stay open while I run another shell. A CI job can also use Bash without an interactive terminal. The distinction helps me locate an error. When Git rejects a revision I check the Git arguments. When a shell rejects the syntax before Git starts I check the interpreter.

## Which shell is this?

Try these from an interactive Ubuntu shell. The exact paths and versions depend on the machine.

```bash
ps -p "$$" -o comm=
printf 'Bash version: %s\n' "${BASH_VERSION:-not detected}"
printf 'Login shell setting: %s\n' "${SHELL:-unknown}"
readlink -f /bin/sh
```

- `$$` is the shell PID in this interactive example. `ps` asks Linux for that process’s name.
- Bash sets `BASH_VERSION`. Running `bash --version` separately describes the Bash executable I can launch.
- `$SHELL` usually reflects my configured login shell. It can stay the same when I start another interpreter.
- `/bin/sh` is the system’s shell entry point for sh scripts. On Ubuntu it often points to Dash. Check the actual target before assuming it runs Bash.

## Which program owns each word?

```bash
type cd
type git
type -a npm
```

In Bash, `cd` is a builtin. It changes the shell’s own directory. Git is usually an external executable. `type -a npm` lists the available ways Bash can resolve npm, or reports it missing. A Windows path under `/mnt/c/` can explain why a Linux project unexpectedly starts `CMD.EXE`.

## Practice

In WSL, run the first two checks, type `sh` and repeat them. Then type `exit` once to return. If `sh` points to Dash, the second process should report no Bash version. On another system the result can differ.

- [ ] I can explain how the same terminal can host different shells.
- [ ] I can tell which program interprets the pipe and which one searches the text.

Continue with [running a script and sourcing it](06-running-shell-scripts.md).

## Related notes and sources

[Bash guide](README.md) · [Daily workflow](../My_Workspace/Workflow.md) · [GNU Bash manual](https://www.gnu.org/software/bash/manual/bash.html) · [POSIX shell language](https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html)
