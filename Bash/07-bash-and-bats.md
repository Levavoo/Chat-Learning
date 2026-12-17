---
type: learnpaper
kind: concept
technology: Bash
chapter: "07"
level: beginner
status: draft
tags: [bash, bats, testing]
---

# Why do I have both a .sh file and a .bats file?

My changelog needs to turn `v3.70.0` into the Git tag `3.70.0`. Where should I put the rule, and where should I record what I expect?

| File | Question it answers | In my project |
|---|---|---|
| `.sh` | How do I perform the work? | `promotion-changelog.sh` contains the version conversion and report functions. |
| `.bats` | How do I know the work is correct? | `promotion-changelog.bats` supplies inputs, runs functions and checks the results. |

This design concept is called **separation of concerns**. I can change how a function works while keeping the same test for its required behaviour. It is the same idea as `service.py` and `test_service.py` with pytest.

## Who calls what?

```mermaid
flowchart TD
    P["Promotion script"] -->|calls| F["Version function in .sh"]
    B["Bats runner"] --> T["Test in .bats"]
    T -->|calls the same function| F
    F -->|during promotion| C["Use tag in the comparison"]
    F -->|during the test| R["Capture status and output"]
    R --> Q{"Do both match?"}
    Q -->|Yes| Pass["Pass"]
    Q -->|No| Fail["Fail"]
```

Bats stands for **Bash Automated Testing System**. Its runner understands test syntax such as `@test`. A `.sh` file can also contain tests. The extensions describe the conventions used here. The runner and the code determine what actually happens.

## Try it locally with two small files

Use a separate practice folder with Bash and Bats installed. These examples use no GitLab calls. The Bash function was checked locally. The Bats example is illustrative.

### 1. Save the implementation as `versions.sh`

```bash
etl_version_to_tag() {
    local version="$1"
    printf '%s\n' "${version#v}"
}
```

`${version#v}` removes a single leading `v` if present. Sourcing this file defines the function. I can call it directly in Bash.

```bash
source ./versions.sh
etl_version_to_tag "v3.70.0"
```

It prints `3.70.0`. So far I am the one looking at the answer and deciding whether it is correct.

### 2. Save the expectations beside it as `versions.bats`

```bash
setup() {
    source "$BATS_TEST_DIRNAME/versions.sh"
}

@test "remove the leading v from an ETL version" {
    run etl_version_to_tag "v3.70.0"
    [ "$status" -eq 0 ]
    [ "$output" = "3.70.0" ]
}

@test "keep a tag that already has no prefix" {
    run etl_version_to_tag "3.70.0"
    [ "$status" -eq 0 ]
    [ "$output" = "3.70.0" ]
}
```

### 3. Run the tests from the practice folder

```bash
bats versions.bats
```

I expect both tests to pass. Here is how to read the first one.

| Syntax | What happens |
|---|---|
| `setup()` | Bats calls this before each test. Two tests mean two setup calls. |
| `source` | Loads the real function into the test shell. I only maintain one implementation. |
| `$BATS_TEST_DIRNAME` | Points to the folder containing the test. In this example both files live together. |
| `@test "…"` | Names a behaviour I want to check. |
| `run` | Executes the function in a subshell and captures its result. |
| `[ "$status" -eq 0 ]` | Compares numbers. Did the function report success? |
| `[ "$output" = "3.70.0" ]` | Compares strings. Did it produce the expected tag? By default Bats captures stdout and stderr together. |

Use `bats versions.bats` to run the test file. Running `bash versions.bats` directly bypasses the Bats runner that handles `@test`.

## Why check the output if the status is already zero?

In the practice copy, change the function’s print line to `printf '%s\n' "$version"` and run the tests again.

| Input | Expected | Actual after the change | Status | Test |
|---|---|---|---|---|
| `v3.70.0` | `3.70.0` | `v3.70.0` | 0 | Fails |
| `3.70.0` | `3.70.0` | `3.70.0` | 0 | Passes |

The print command succeeds in both cases. The first test catches a previously working behaviour that broke. This is **regression testing**. Restore the original line and run Bats again.

## How this applies to the promotion script

I can test the version helper without starting a promotion because the file defines functions and guards its main entry point. **Sourcing executes top-level code.** Before sourcing a different script I check what it does outside the function definitions.

- A unit test can call `etl_version_to_tag` with one string.
- A report test can supply a temporary Git repository and replace curl with a stub that returns sample JSON.
- An integration test can check the final description in a captured MR request. For an offline test, remote writes such as Git pushes and API calls must be isolated too.

A `.bats` extension alone provides no network isolation. I check the test setup to see which dependencies are replaced.

## Self-check

- [ ] Can I explain why the test loads the same function the application uses?
- [ ] Can I predict which assertion fails if the function prints the wrong tag?
- [ ] Can I explain why passing these tests leaves the CI token’s permissions unverified?

[Previous · Running and sourcing scripts](06-running-shell-scripts.md) · [Bash index](README.md) · [16 December · Offline tests](../My_Workspace/16.12.md) · [17 December · Integration](../My_Workspace/17.12.md)

## Sources

- [Bats documentation · Writing tests](https://bats-core.readthedocs.io/en/stable/writing-tests.html)
- [GNU Bash · Shell parameter expansion](https://www.gnu.org/software/bash/manual/html_node/Shell-Parameter-Expansion.html)
