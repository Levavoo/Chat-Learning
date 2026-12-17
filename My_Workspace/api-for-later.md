---
type: reference
kind: command
tags: [bash, curl, promotion-changelog]
---

# A GitLab GET request for later

I saved this Bash function as a command reference for the API integration. This early draft takes a relative endpoint. The [15 December tests](15.12.md) used a later helper taking a full URL. Local reads succeeded, while permissions for the CI token still need confirmation.

```bash
# Retrieve JSON from GitLab. Authentication is supplied by the environment.
api_get() {
    local endpoint="$1"
    shift
    : "${CI_API_V4_URL:?CI_API_V4_URL is required}"
    : "${CI_PROJECT_ID:?CI_PROJECT_ID is required}"
    : "${GL_TOKEN:?GL_TOKEN is required}"
    curl --fail --silent --show-error --connect-timeout 10 --max-time 30 \
        --header "PRIVATE-TOKEN: $GL_TOKEN" --get \
        "${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/${endpoint}" "$@"
}
```

## How I read it

1. The first argument supplies the endpoint. `shift` removes it so the remaining arguments can pass through to curl.
2. Each `${name:?message}` checks that the variable exists and is nonempty. This can stop a non-interactive shell before curl runs.
3. `--get` sends data options as query parameters. `"$@"` keeps each remaining argument separate.
4. `--fail` makes most HTTP errors produce a failure status. `--silent --show-error` hides progress but keeps error messages. The time limits are 10 seconds for connection and 30 seconds overall.

The function retrieves text. The caller still needs to check the response and parse JSON. I need to check the existing token’s access with the team before considering another one.

[11 December](11.12.md) · [15 December](15.12.md) · [Original api for later](https://github.com/Levavoo/Chat-Learning/blob/d3383e1b967dac4d1b2468e1b59a347a7f7640c0/My_Workspace/api%20for%20later)
