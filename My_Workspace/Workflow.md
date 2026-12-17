nix develop
export CHROME_BIN=/usr/bin/google-chrome
source .venv/bin/activate

after starting make sure Token is declared 
read -rsp "GitLab token: " GL_TOKEN
paste token
[[ -n "$GL_TOKEN" ]] && echo "Token is set"
answer : Token is set 

CI_API_V4_URL="https://gitlab.kilab-platform.de/api/v4"
CI_PROJECT_ID="renate%2Fdigibro-monorepo"

############ not needed anymore set CHANGELOG_MODE to "api"

source .gitlab/ci/scripts/release/promotion-changelog.sh
fixture_dir=".gitlab/ci/scripts/tests/release/fixtures/promotion-changelog"
export GL_TOKEN CI_API_V4_URL CI_PROJECT_ID

git add -A -- . ':!.gitignore'
git commit -m "feat(ci): integrate GitLab API into promotion changelog generator"
test failed ? 
git add 
git commit --amend --no-edit
git push

IF IN VIM :
esc
:wq #write quit 

How to see own changes on my branch : 
git log origin/main..HEAD --oneline

git log origin/main..HEAD \
    --pretty=format:'%h | %ad | %an | %s' \
    --date=short

Command	Meaning
i	Enter INSERT mode
Esc	Return to NORMAL mode
:w	Save
:q	Quit
:wq	Save and quit
:q!	Quit without saving edits
:cq	Exit with an error, preventing Git from completing the commit

HOW TO MR