#!/usr/bin/env bash
set -euo pipefail

checker=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/check-commits.sh
temp_repo=$(mktemp -d)
trap 'rm -rf -- "$temp_repo"' EXIT
git init --quiet "$temp_repo"
cd -- "$temp_repo"
git config user.name 'Commit checker tests'
git config user.email 'tests@example.invalid'
git config commit.gpgsign false
git config core.hooksPath /dev/null
git -c core.commentChar=';' commit --quiet --allow-empty -m 'test: initialize fixture'
base=$(git rev-parse HEAD)
branch=ci/6-github-actions

commit() {
	git -c core.commentChar=';' commit --quiet --allow-empty --cleanup=verbatim -m "$1"
}

expect() {
	local expected=$1 label=$2 output status=0
	shift 2
	output=$(bash "$checker" "$@" 2>&1) || status=$?
	if [[ $status != "$expected" ]]; then
		printf 'FAIL %s: expected %s, got %s\n%s\n' "$label" "$expected" "$status" "$output" >&2
		exit 1
	fi
	printf 'ok %s\n' "$label"
}

expect_output() {
	local expected=$1 label=$2 pattern=$3 output status=0
	shift 3
	output=$(bash "$checker" "$@" 2>&1) || status=$?
	if [[ $status != "$expected" || $output != *"$pattern"* ]]; then
		printf 'FAIL %s: expected status %s and output containing %s, got %s\n%s\n' "$label" "$expected" "$pattern" "$status" "$output" >&2
		exit 1
	fi
	printf 'ok %s\n' "$label"
}

for type in feat fix docs test refactor perf build ci chore style revert deps; do
	commit "$type: exercise valid type"$'\n\nRefs #6'
done
for scope in domain contracts platform server cli tests repo; do
	commit "refactor($scope): exercise valid scope"$'\n\nRefs #6'
done
commit $'feat(domain)!: change the contract\n\nExplain the change.\n\nBREAKING CHANGE: clients use the new contract\nRefs #6'
commit $'fix!: change another contract\n\nRefs #6\nBREAKING CHANGE: callers use the new contract'
commit $'docs: describe ci.yml\n\nRefs #6'
commit $'fix: 32-character keys\n\nRefs #6'
commit $'fix: accept crlf messages\r\n\r\nDescribe the change.\r\n\r\nRefs #6\r\nCo-Authored-By: Test <tests@example.invalid>\r\n'
printf -v unicode_padding '%066d' 0
commit "ci: a$unicode_padding"$'\xe2\x80\x94\n\nRefs #6'
valid_head=$(git rev-parse HEAD)
expect 0 'all types, scopes, breaking forms and internal periods' "$base" "$valid_head" "$branch"
LC_ALL=C expect 0 'digit start, CRLF trailers and a 72-character em-dash subject under a byte-counting caller locale' "$base" "$valid_head" "$branch"
expect 0 'range argument' "$base..$valid_head" "$branch"
expect 0 'empty range' "$valid_head" "$valid_head" "$branch"

dependabot_base=$(git rev-parse HEAD)
commit $'deps: bump nodatime from 3.3.5 to 3.3.6\n\nBumps [NodaTime](https://github.com/nodatime/nodatime) from 3.3.5 to 3.3.6.\n\n- [Release notes](https://github.com/nodatime/nodatime/releases)\n- [Commits](https://github.com/nodatime/nodatime/compare/3.3.5...3.3.6)\n\n---\nupdated-dependencies:\n- dependency-name: NodaTime\n  dependency-version: 3.3.6\n  dependency-type: direct:production\n  update-type: version-update:semver-patch\n\nSigned-off-by: dependabot[bot] <support@github.com>'
nodatime_head=$(git rev-parse HEAD)
expect 0 'Dependabot NuGet commit without Refs and with Dependabot body' "$dependabot_base" "$nodatime_head" dependabot/nuget/nodatime-3.3.6
commit 'deps: Bump NodaTime from 3.3.5 to 3.3.6'
bump_nodatime_head=$(git rev-parse HEAD)
expect 0 'capitalized single-package NuGet subject' "$nodatime_head" "$bump_nodatime_head" dependabot/nuget/nodatime-3.3.6
expect_output 1 'capitalized single-package subject fails on an Actions branch' 'subject must have an allowed type' "$nodatime_head" "$bump_nodatime_head" dependabot/github_actions/actions/checkout-7.0.2
expect_output 1 'capitalized single-package subject fails on a regular branch' 'subject must have an allowed type' "$nodatime_head" "$bump_nodatime_head" "$branch"
commit 'deps: bump Microsoft.Extensions.DependencyInjection.Abstractions from 10.0.0 to 10.0.1'
long_package_head=$(git rev-parse HEAD)
expect 0 'long single-package Dependabot subject' "$dependabot_base" "$long_package_head" dependabot/nuget/microsoft.extensions.dependencyinjection.abstractions-10.0.1
expect_output 1 'Dependabot-shaped commit fails on another branch without Refs' 'final paragraph must contain Refs #<issue>' "$dependabot_base" "$nodatime_head" "$branch"
expect_output 1 'long single-package Dependabot subject fails on another branch' 'subject exceeds 72 characters' "$nodatime_head" "$long_package_head" "$branch"
commit 'deps: bump the github-actions-minor-patch group with 3 updates'
short_group_head=$(git rev-parse HEAD)
expect 0 'short grouped Dependabot subject' "$long_package_head" "$short_group_head" dependabot/github_actions/actions/checkout-7.0.2

public_dependabot_message=$(cat <<'DEPENDABOT_COMMIT'
deps: Bump the nuget-deps group with 8 updates

Bumps Microsoft.Extensions.Caching.Memory from 10.0.16 to 11.0.1
Bumps Microsoft.Extensions.DependencyInjection from 10.0.16 to 11.0.1
Bumps Microsoft.Extensions.Http from 10.0.16 to 11.0.1
Bumps Microsoft.Extensions.Logging from 10.0.16 to 11.0.1
Bumps Microsoft.Extensions.Logging.Console from 10.0.16 to 11.0.1
Bumps Microsoft.NET.ILLink.Tasks from 10.0.16 to 11.0.1
Bumps System.Reflection.MetadataLoadContext from 10.0.16 to 11.0.1
Bumps System.Threading.RateLimiting from 10.0.16 to 11.0.1

---
updated-dependencies:
- dependency-name: Microsoft.Extensions.Caching.Memory
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
- dependency-name: Microsoft.Extensions.DependencyInjection
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
- dependency-name: Microsoft.Extensions.Http
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
- dependency-name: Microsoft.Extensions.Logging
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
- dependency-name: Microsoft.Extensions.Logging.Console
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
- dependency-name: Microsoft.NET.ILLink.Tasks
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
- dependency-name: System.Reflection.MetadataLoadContext
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
- dependency-name: System.Threading.RateLimiting
  dependency-version: 11.0.1
  dependency-type: direct:production
  update-type: version-update:semver-major
  dependency-group: nuget-deps
...

Signed-off-by: dependabot[bot] <support@github.com>
DEPENDABOT_COMMIT
)
commit "$public_dependabot_message"
public_dependabot_head=$(git rev-parse HEAD)
expect 0 'public generated NuGet Dependabot message' "$short_group_head" "$public_dependabot_head" dependabot/nuget/refringe-spt-check-mods
expect_output 1 'public generated message fails on a regular branch' 'subject must have an allowed type' "$short_group_head" "$public_dependabot_head" "$branch"

dependabot_bad() {
	local label=$1 message=$2 pattern=$3 branch=${4:-dependabot/nuget/example} previous
	previous=$(git rev-parse HEAD)
	commit "$message"
	expect_output 1 "$label" "$pattern" "$previous" HEAD "$branch"
}

dependabot_bad 'Dependabot requires the deps type' $'ci: bump nodatime from 3.3.5 to 3.3.6\n\nNo refs' 'Dependabot commits must use the deps type'
dependabot_bad 'Dependabot keeps uppercase first-letter rejection on Actions' $'deps: Bump nodatime from 3.3.5 to 3.3.6\n\nNo refs' 'subject must have an allowed type' dependabot/github_actions/actions/checkout-7.0.2
dependabot_bad 'NuGet rejects uppercase BUMP' $'deps: BUMP NodaTime from 3.3.5 to 3.3.6\n\nNo refs' 'subject must have an allowed type'
dependabot_bad 'NuGet rejects uppercase Update' $'deps: Update NodaTime from 3.3.5 to 3.3.6\n\nNo refs' 'subject must have an allowed type'
dependabot_bad 'NuGet rejects capitalized scoped Bump' $'deps(cli): Bump NodaTime from 3.3.5 to 3.3.6\n\nNo refs' 'subject must have an allowed type'
dependabot_bad 'NuGet rejects capitalized breaking Bump' $'deps!: Bump NodaTime from 3.3.5 to 3.3.6\n\nNo refs' 'subject must have an allowed type'
dependabot_bad 'capitalized Bump keeps trailing full-stop rejection' $'deps: Bump NodaTime from 3.3.5 to 3.3.6.\n\nNo refs' 'subject must not end with a full stop'
dependabot_bad 'capitalized Bump keeps breaking footer pairing' $'deps: Bump NodaTime from 3.3.5 to 3.3.6\n\nBREAKING CHANGE: clients use the new contract' 'breaking changes require both ! and a BREAKING CHANGE: footer'
dependabot_bad 'Dependabot keeps trailing full-stop rejection' $'deps: bump nodatime from 3.3.5 to 3.3.6.\n\nNo refs' 'subject must not end with a full stop'
dependabot_bad 'Dependabot keeps breaking marker/footer pairing' $'deps!: bump nodatime from 3.3.5 to 3.3.6\n\nNo refs' 'breaking changes require both ! and a BREAKING CHANGE: footer'

for bad_dependabot_branch in dependabot xdependabot/nuget/foo Dependabot/nuget/foo; do
	expect_output 1 "branch $bad_dependabot_branch does not get Dependabot exemption" "branch '$bad_dependabot_branch' must match" "$dependabot_base" "$dependabot_base" "$bad_dependabot_branch"
done

bad() {
	local label=$1 message=$2 previous
	previous=$(git rev-parse HEAD)
	commit "$message"
	expect 1 "$label" "$previous" HEAD "$branch"
}

bad 'unknown type' $'unknown: add workflow\n\nRefs #6'
bad 'unknown scope' $'ci(other): add workflow\n\nRefs #6'
bad 'uppercase subject' $'ci: Add workflow\n\nRefs #6'
bad 'trailing full stop' $'ci: add workflow.\n\nRefs #6'
bad 'missing separator space' $'ci:add workflow\n\nRefs #6'
bad 'empty description' $'ci: \n\nRefs #6'
bad 'empty scope' $'ci(): add workflow\n\nRefs #6'
bad 'missing footer' 'ci: add workflow'
bad 'refs in body only' $'ci: add workflow\n\nRefs #6\n\nThis is the final paragraph.'
bad 'trailers separated from refs by a blank line' $'ci: add workflow\n\nRefs #6\n\nCo-Authored-By: Test <tests@example.invalid>'
bad 'malformed footer' $'ci: add workflow\n\nRefs #nope'
bad 'missing breaking footer' $'ci!: add workflow\n\nRefs #6'
bad 'missing breaking marker' $'ci: add workflow\n\nBREAKING CHANGE: new interface\nRefs #6'
printf -v long '%069d' 0
bad 'subject over 72 characters' "ci: a$long"$'\n\nRefs #6'
bad 'em-dash subject over 72 characters' "ci: a${unicode_padding}x"$'\xe2\x80\x94\n\nRefs #6'
printf -v boundary '%067d' 0
previous=$(git rev-parse HEAD)
commit "ci: a$boundary"$'\n\nRefs #6'
expect 0 'subject exactly 72 characters' "$previous" HEAD "$branch"

for bad_branch in main ci/no-issue ci/6-UPPER ci/6-double--dash unknown/6-name ci/0-name ci/6-name/extra; do
	expect 1 "branch $bad_branch" "$base" "$valid_head" "$bad_branch"
done
expect 2 'usage'
expect 128 'invalid base' not-a-ref HEAD "$branch"

# The checker reports every bad commit, and every violated rule on each commit.
output=$(bash "$checker" "$valid_head" HEAD "$branch" 2>&1) && status=0 || status=$?
[[ $status == 1 ]]
while IFS= read -r hash; do
	message=$(git show -s --format=%s "$hash")
	[[ $message == "ci: a$boundary" ]] && continue
	[[ $output == *"FAIL $hash:"* ]] || { printf 'Missing failure for %s\n' "$hash" >&2; exit 1; }
done < <(git rev-list "$valid_head..HEAD")
previous=$(git rev-parse HEAD)
commit $'wrong: Uppercase.\n\nNo reference footer'
hash=$(git rev-parse HEAD)
output=$(bash "$checker" "$previous" HEAD "$branch" 2>&1) && status=0 || status=$?
[[ $status == 1 && $output == *"FAIL $hash: subject must have"* && $output == *"FAIL $hash: subject must not end"* && $output == *"FAIL $hash: final paragraph"* ]]
printf 'ok all failures include their commit hash and are collected\n'
