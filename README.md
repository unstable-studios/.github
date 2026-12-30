# .github

Org-level reusable GitHub Actions workflows for Unstable Studios.

## Reusable Workflows

| Workflow | Purpose | Key Inputs |
|----------|---------|------------|
| [`ci.yml`](.github/workflows/ci.yml) | Lint, typecheck, build, test in one job; release PRs get the release checks, docs-only PRs end early | `node-version`, `doppler-project`, scripts, `release-app-login`, `timeout-minutes` |
| [`decide.yml`](.github/workflows/decide.yml) | One decision job per run: whether the browser tests run (the top PR of a stack or a lone PR, once it's ready) and which of the caller's path filters match | `only-stack-top`, `skip-on-docs-only`, `filters` |
| [`playwright.yml`](.github/workflows/playwright.yml) | Playwright tests as their own job, where `decide.yml` says they run | `playwright-script`, `playwright-install-args`, `report-path`, `report-name`, `cleanup-script`, `doppler-project` |
| [`e2e-stack-retrigger.yml`](.github/workflows/e2e-stack-retrigger.yml) | Run the tests on the PR below when the one above closes, moves or drops its commits | `ci-workflow`, `decide-job` |
| [`ci-apple.yml`](.github/workflows/ci-apple.yml) | Run an Apple app's test script on a Mac with Xcode | `script`, `matrix`, `pull-request-matrix` |
| [`release-please.yml`](.github/workflows/release-please.yml) | Automated versioning and changelogs | `config-file`, `manifest-file`, `mark-latest`, `environment` |
| [`release-pr-check.yml`](.github/workflows/release-pr-check.yml) | Release PR checks for callers whose tests aren't `ci.yml` (`ci-apple.yml`, a repo's own jobs) | `manifest-file`, `release-app-login` |
| [`commitlint.yml`](.github/workflows/commitlint.yml) | Conventional commit enforcement | `config-file`, `registry-url` |
| [`publish-npm.yml`](.github/workflows/publish-npm.yml) | Publish to GitHub Packages | `package-filter`, `registry-url` |
| [`deploy-cloudflare.yml`](.github/workflows/deploy-cloudflare.yml) | Workers deploy + migrations | `migration-command`, `doppler-project`, scripts |
| [`preview-cloudflare.yml`](.github/workflows/preview-cloudflare.yml) | Workers PR preview upload + URL comment | `wrangler-subcommand`, `build-script`, `comment-on-pr` |
| [`deploy-terraform.yml`](.github/workflows/deploy-terraform.yml) | Plan on PR, apply on tag | `working-directory`, `plan-only`, `doppler-project`, `plan-args`, `environment` |
| [`publish-relay.yml`](.github/workflows/publish-relay.yml) | Publish release artifacts to Relay | `org`, `product`, `version`, `artifact-name`, `artifact-path` |
| [`publish-testflight.yml`](.github/workflows/publish-testflight.yml) | Archive an iOS app, sign it and upload it to TestFlight | `project`, `scheme`, `version` |
| [`stale.yml`](.github/workflows/stale.yml) | Auto-close stale issues and PRs | `days-before-stale`, `days-before-close` |

## Terraform Modules

| Module | Purpose | Inputs |
|--------|---------|--------|
| [`terraform/auth0-test-client`](terraform/auth0-test-client) | An app's CI client on the Auth0 test tenant, for signed-in browser tests, and its Doppler values | `app`, `doppler_project`, `doppler_config` |

## Usage

Call from any repo in the org:

```yaml
# .github/workflows/ci.yml
name: CI
on:
  pull_request:

permissions:
  contents: read
  packages: read
  pull-requests: read  # the path check and the release checks read the PR

jobs:
  ci:
    uses: unstable-studios/.github/.github/workflows/ci.yml@main
    secrets: inherit
```

Require the check `ci / CI` in the repo's ruleset. It is the only job a pull request starts, and it always reports:

- A docs-only pull request (Markdown anywhere, the root `docs/` and `LICENSE*`, editor files; a package named `docs` is code) ends after the path check, with success (`skip-on-docs-only`).
- A release PR gets the release checks instead of the full CI, since its commits already passed: the manifest exists, the title matches, `CHANGELOG.md` changed. Only while every commit on it is the release app's: once anyone else pushes to the branch, it gets the full CI. A PR counts as a release PR only when all three hold: the release app (`release-app-login`, or `release-please[bot]`) opened it, its head branch starts with `release-please`, and the branch is in this repository, not a fork. Never decide on the branch name alone: anyone who can open a PR can name a branch `release-please-x`. A repo whose release PRs come from another app passes its login:

```yaml
    uses: unstable-studios/.github/.github/workflows/ci.yml@main
    with:
      release-app-login: dragonfoot-studios-release[bot]
```

Don't put an `if:` on the calling job, or a gate job after it: a skipped job leaves a required check pending, and a gate is one more runner and one more billed minute. CI runs on pull requests only; `main` runs release and deploy (decision 0007 in `unstable-studios/echo-core`). A repo that adds its own jobs (browser tests, a Terraform plan) adds a gate over them; see Browser Tests.

`release-pr-check.yml` is the same release checks (manifest, title, changelog) as a workflow of its own, without the commit check: a release PR someone else pushed to still passes there. Use it for a repo whose tests aren't `ci.yml` (`ci-apple.yml`). It checks the release-PR condition itself and fails, rather than skips, when called for any other PR, so a caller with a weaker condition gets a red check instead of a silent pass. Use `github.event.pull_request.user.login`, not `github.actor`, which is whoever triggered the run (a re-run, for one):

```yaml
    uses: unstable-studios/.github/.github/workflows/release-pr-check.yml@main
    with:
      release-app-login: dragonfoot-studios-release[bot]
```

Both pass a title that is `chore(release): …`, or `chore: release …` with any scope or none. That covers release-please's default (`chore(main): release 1.12.0`) and the patterns the org's repos set: `chore: release ${version}`, `chore(release): ${version}` and `chore(${component}): release ${version}`.

### With Doppler

```yaml
jobs:
  ci:
    uses: unstable-studios/.github/.github/workflows/ci.yml@main
    with:
      doppler-project: my-app
      doppler-config: ci
    secrets: inherit
```

### Release + Publish

```yaml
# .github/workflows/release-please.yml
name: Release
on:
  push:
    branches: [main]

jobs:
  release:
    uses: unstable-studios/.github/.github/workflows/release-please.yml@main
    with:
      environment: release
    secrets: inherit

# .github/workflows/publish.yml
name: Publish
on:
  push:
    tags: ["v*"]

jobs:
  publish:
    uses: unstable-studios/.github/.github/workflows/publish-npm.yml@main
    secrets: inherit
```

### Deploy on Release Tag

```yaml
# .github/workflows/deploy.yml
name: Deploy
on:
  push:
    tags: ["v*"]

jobs:
  cloudflare:
    uses: unstable-studios/.github/.github/workflows/deploy-cloudflare.yml@main
    with:
      migration-command: "pnpm drizzle-kit migrate"
      doppler-project: my-app
    secrets: inherit

  terraform:
    uses: unstable-studios/.github/.github/workflows/deploy-terraform.yml@main
    with:
      plan-only: false
    secrets: inherit
```

With `sync-doppler-secrets: true`, `deploy-cloudflare.yml` also compares the Worker's secrets with what the sync sent, because `wrangler secret bulk` only adds and updates: a key that leaves Doppler stays bound to the Worker. After the sync it lists `wrangler secret list` against the names the sync pushed as secrets (the config's masked keys, minus `doppler-exclude-keys`) and handles the extras by name, never by value. A Worker that doesn't exist yet has none. `extra-worker-secrets` picks what happens; any other value fails the job, even with sync off:

- `warn` (default): print the names as a warning annotation and continue, so no caller's deploy breaks. If the check can't run (the secret list or the sync's names can't be read), it warns and continues too.
- `fail`: print the names and fail before the deploy. Delete each stale one with `wrangler secret delete <NAME>`, or add it to Doppler as a masked key.
- `prune`: print the names, then delete them from the Worker after a successful deploy and `post-deploy-script` (each delete makes a new version from the live code, so it never strips a secret from code a failed deploy left running). Only for callers that accept production secrets being removed; nothing prunes unless you set it.

Everything not synced as a secret counts as extra, not only keys removed from Doppler:
- a secret set outside Doppler, such as by hand or in a `pre-deploy-script`, or one whose name matches `doppler-exclude-keys`. The workflow can't tell which names a `pre-deploy-script` sets, so don't use `fail` or `prune` in a repo that sets secrets outside Doppler: `prune` would delete them from the live Worker after every deploy;
- a key with restricted visibility in Doppler (the sync sends only masked keys);
- a key changed from masked to unmasked: the sync now passes it as `--var`, so the old secret of that name is extra. Delete that secret by hand before the deploy, since `prune` runs only after a successful one.

The default `wrangler-command` passes `--no-x-provision`, which turns off wrangler's automatic provisioning: a binding to an R2 bucket, KV namespace or D1 database that doesn't exist fails the deploy instead of wrangler creating it. Where Terraform owns those resources, that keeps them out of reach of a deploy, and the app tokens are losing the account-wide R2 write needed to create buckets (echo-core#535). An app with Terraform-managed bindings keeps the flag in any `wrangler-command` override.

The sync, the check and the prune act on the top-level Worker in the wrangler config of `working-directory`. None of them pass `--env`, so with a `wrangler-command` that deploys `--env X` they act on a different Worker than the one deployed: keep `extra-worker-secrets: warn` there.

### Cloudflare PR Preview

Uploads a Worker version without deploying it, then posts (and updates on each
push) a comment with the versioned preview URL. Nothing on the live routes
changes.

```yaml
# .github/workflows/preview.yml
name: PR Preview
on:
  pull_request:

jobs:
  preview:
    uses: unstable-studios/.github/.github/workflows/preview-cloudflare.yml@main
    secrets: inherit
```

`CLOUDFLARE_ACCOUNT_ID` is optional here — wrangler reads `account_id` from
`wrangler.jsonc`/`wrangler.toml` when it isn't set. The preview URL is also
exposed as a `preview-url` output for downstream jobs (smoke tests, Lighthouse):

```yaml
jobs:
  preview:
    uses: unstable-studios/.github/.github/workflows/preview-cloudflare.yml@main
    secrets: inherit

  smoke:
    needs: preview
    runs-on: ubuntu-latest
    steps:
      - run: curl -fsS "$URL" > /dev/null
        env:
          URL: ${{ needs.preview.outputs.preview-url }}
```

### Terraform Plan on PR

```yaml
jobs:
  terraform-plan:
    uses: unstable-studios/.github/.github/workflows/deploy-terraform.yml@main
    with:
      plan-only: true
      post-plan-comment: true
    secrets: inherit
```

A plan whose credentials can only read (no state lock, no refresh) passes
`plan-args: -refresh=false -lock=false`. Doppler upper-cases key names, so
`TF_CLI_ARGS_plan` can't come from a Doppler config: Terraform only reads the
lower-case name.

`environment` runs the job in a GitHub environment, so its secrets and
protection rules apply. Pass it for the apply with `secrets: inherit`; an
environment secret takes precedence over a repository secret of the same name.
Left empty, the job runs in no environment.

### Release token from a GitHub App, in an environment

`release-please.yml` gets its token from the `unstable-studios-release` app, and
nothing else. A repository secret, or an org secret visible to the repository,
can be read by any same-repo pull request: its own copy of a workflow gets every
secret. A token that can push release tags would then let a pull request tag its
own commit and run its own deploy workflow. So the app's key lives only in an
environment limited to the default branch:

1. The app (Contents, Pull requests and Issues: read and write) is installed on
   every org repository, so its key can mint a token for any of them. Keep
   every copy of the key in a `release` environment, never in a repository or
   org secret.
2. Create the environment `release` first, with deployment branches set to the
   default branch only and administrators unable to bypass. GitHub creates a
   missing environment on first use with no protection rules.
3. The key reaches the environment only through Doppler, never `gh secret set`
   or the GitHub console. Its one home is Doppler `github-common/base`. In the
   repository's Doppler project, add a `release` environment and config that
   inherits `github-common.base` and adds `RELEASE_APP_CLIENT_ID`
   (`Iv23li4awXAzkYwZj1l2`) unmasked:

   ```sh
   p=<repo>
   doppler environments create release release -p "$p"
   doppler configs update release -p "$p" --inherits github-common.base
   doppler secrets set RELEASE_APP_CLIENT_ID=Iv23li4awXAzkYwZj1l2 \
     -p "$p" -c release --visibility unmasked
   ```

   Then add a GitHub sync from the `release` config to the repository's
   `release` environment, with unmasked secrets synced as variables, so
   `RELEASE_APP_CLIENT_ID` lands as a variable and `RELEASE_APP_PRIVATE_KEY`
   as a secret. The CLI has no sync command, but the API does
   ([syncs-create](https://docs.doppler.com/reference/syncs-create)); the
   integration is the `github-actions` one named `unstable-studios`:

   ```sh
   token=$(doppler configure get token --plain)
   integration=$(curl -sf https://api.doppler.com/v3/integrations \
     -H "Authorization: Bearer $token" |
     jq -r '.integrations[] | select(.type == "github-actions" and .name == "unstable-studios") | .slug')
   curl -sf -X POST \
     "https://api.doppler.com/v3/configs/config/syncs?project=$p&config=release" \
     -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
     -d "{\"integration\":\"$integration\",\"import_option\":\"none\",\"await_initial_sync\":true,\"data\":{\"feature\":\"actions\",\"sync_target\":\"repo\",\"repo_name\":\"<repo>\",\"environment_name\":\"release\",\"sync_unmasked_as_variables\":true}}"
   ```

   A key rotation in the home then reaches every repository within a minute.
   `RELEASE_APP_PRIVATE_KEY` stays masked in `github-common/base`: an
   unmasked one would land as a plain variable.

   Only `release` configs inherit `github-common.base`, and a `release`
   config syncs only to the `release` environment: a `base` that inherits it,
   or a second sync of `release` to the repository, puts the key in a
   repository secret. This lists every config that inherits it; only
   `<project>/release` lines belong there:

   ```sh
   for p in $(doppler projects --json | jq -r '.[].id'); do
     doppler configs -p "$p" --json | jq -r --arg p "$p" \
       '.[] | select(any(.inherits[]?; .project == "github-common")) | "\($p)/\(.name)"'
   done
   ```

   In echo-core's `tools/rotate/credentials.toml`, list the repository in the
   `github/release-app-key` copies as
   `{ via = "sync", repo = "unstable-studios/<repo>" }`, replacing any
   `via = "console"` copy it had, so the rotation tool knows Doppler carries
   it.
4. The caller passes the environment and inherits secrets:

```yaml
jobs:
  release-please:
    uses: unstable-studios/.github/.github/workflows/release-please.yml@main
    with:
      environment: release
    secrets: inherit
```

The job mints a token for this repository only; keep it that way (no `owner`
or `repositories` on `create-github-app-token`). Tags and pull requests it
makes start workflows, which `GITHUB_TOKEN`'s don't. Without the key the job
fails rather than release on `GITHUB_TOKEN`.

Add a tag ruleset on the release tags (creation, update, deletion), with
bypass for repository admins and the app, so nothing else can push or move one.

`deploy-cloudflare.yml` and `deploy-terraform.yml` take `secrets: inherit` the
same way: their secrets are optional, so a caller whose deploy secrets are in
`environment` passes none, and `CLOUDFLARE_ACCOUNT_ID` can be a variable.

### Release whose files are attached later

GitHub marks a release Latest the moment it is created. If installers are built and attached afterwards, anything that reads the Latest release (an in-app updater, a download link) finds a release with nothing in it for a few minutes.

Set `mark-latest: false` to leave the mark on the release that had it. The job that attaches the files then marks the new release:

```yaml
jobs:
  release:
    uses: unstable-studios/.github/.github/workflows/release-please.yml@main
    with:
      environment: release
      mark-latest: false
    secrets: inherit
```

```yaml
# In the workflow that builds the files, after they are attached:
- run: gh release edit "$TAG" --repo "$GITHUB_REPOSITORY" --latest
  env:
    GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
    TAG: ${{ github.event.release.tag_name }}
```

The new release has the mark for a few seconds before it is moved back, since Release Please has no setting for it. The first release of a repository keeps it, there being no earlier release to give it to.

Marking `$TAG` assumes one build at a time. If builds can overlap or be re-run for an old tag, mark the newest release that has its files instead, so the mark never moves backwards.

### Publish Artifact to Relay

The publish workflow expects a GitHub Actions artifact (from `actions/upload-artifact`). A prior job must build the file and upload it:

```yaml
jobs:
  release:
    uses: unstable-studios/.github/.github/workflows/release-please.yml@main
    with:
      environment: release
    secrets: inherit

  build:
    needs: release
    if: needs.release.outputs.release_created == 'true'
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - run: pnpm install --frozen-lockfile && pnpm build
      - uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          name: my-app-release
          path: dist/my-app.zip

  publish:
    needs: [release, build]
    uses: unstable-studios/.github/.github/workflows/publish-relay.yml@main
    with:
      org: "unstable-studios"
      product: "my-app"
      version: ${{ needs.release.outputs.version }}
      artifact-name: "my-app-release"
      artifact-path: "my-app.zip"
    secrets:
      RELAY_API_SECRET: ${{ secrets.RELAY_API_SECRET }}
```

Outputs `file-ids` (comma-separated) for downstream jobs. Set `RELAY_API_SECRET` as a repo or org secret.

### Browser Tests (E2E) Where They Count

`playwright.yml` runs Playwright as its own job, apart from `ci.yml`'s lint, typecheck, build and unit tests, which run on every push. On a pull request `decide.yml` says whether they run: only for a PR that is ready (not a draft) and the top of its stack, or alone. A PR is lower in a stack when another open, ready PR from a branch in this repo has its head branch as its base and contains its head commit. Fork PRs don't count, since anyone can open one on any branch, and a fork PR always runs the tests itself; a draft above doesn't count, since it skips them too; nor does a PR above that doesn't have this PR's latest push yet. `gh stack merge` needs a green gate on every PR of the stack, and the top PR's run tests the code of all of them. Marking a draft ready (`ready_for_review`) starts the tests. Pushes and manual runs always run them.

A push starts at most four runners, two hops deep: `decide / decide` and `ci / CI` together, then `e2e / e2e` if the decision says so, then `ci-gate`. A draft or a lower PR starts three. A path-gated job that matches (the Terraform plan below) is one more. `decide.yml` is the one decision job of the run: a repo's own path-gated jobs (a Terraform plan) take their answer from it too (`filters`), instead of a `changes` job of their own.

```yaml
# .github/workflows/ci.yml
name: CI
on:
  pull_request:
    types: [opened, synchronize, reopened, ready_for_review]

permissions:
  contents: read
  packages: read
  pull-requests: read  # decide reads the PR and the PRs based on it

# One group per PR at workflow level. Only a push (a new head commit) cancels
# the run in progress; other events can carry the same commit, and cancelling
# a run on the head commit leaves a failed gate there (#100), so they wait.
# No job-level groups, none on the gate.
concurrency:
  group: ${{ github.workflow }}-pr-${{ github.event.pull_request.number }}
  cancel-in-progress: ${{ github.event.action == 'synchronize' }}

jobs:
  decide:
    uses: unstable-studios/.github/.github/workflows/decide.yml@main
    with:
      # optional: the repo's own path filters, read below from `changes`
      filters: |
        infra:
          - 'infra/**'

  ci:
    uses: unstable-studios/.github/.github/workflows/ci.yml@main
    secrets: inherit

  e2e:
    needs: decide
    if: needs.decide.outputs.e2e == 'true'
    uses: unstable-studios/.github/.github/workflows/playwright.yml@main
    with:
      playwright-script: pnpm e2e
      playwright-install-args: chromium --with-deps
      # optional: uploaded as the playwright-report artifact when the job fails
      report-path: |
        playwright-report/
        test-results/
    secrets: inherit

  terraform-plan:
    needs: decide
    if: contains(fromJSON(needs.decide.outputs.changes || '[]'), 'infra')
    uses: unstable-studios/.github/.github/workflows/deploy-terraform.yml@main
    with:
      plan-only: true
    secrets: inherit

  ci-gate:
    if: always()
    needs: [decide, ci, e2e]
    runs-on: ${{ vars.RUNS_ON || 'ubuntu-latest' }}
    timeout-minutes: 5
    steps:
      # e2e may be skipped only when decide succeeded and said to skip it.
      - run: |
          if [ "$CI" = success ] && [ "$DECIDE" = success ]; then
            if [ "$RUN_E2E" = true ] && [ "$E2E" = success ]; then exit 0; fi
            if [ "$RUN_E2E" = false ] && [ "$E2E" = skipped ]; then exit 0; fi
          fi
          echo "::error::CI gate failed: ci=$CI decide=$DECIDE (e2e=$RUN_E2E) e2e=$E2E"
          exit 1
        env:
          CI: ${{ needs.ci.result }}
          DECIDE: ${{ needs.decide.result }}
          RUN_E2E: ${{ needs.decide.outputs.e2e }}
          E2E: ${{ needs.e2e.result }}
```

- The gate keeps `if: always()`: a skipped required check counts as passed, so a gate that skipped on a cancelled run would turn that commit green. It fails when `ci`, `decide` or `e2e` failed or was cancelled, and it accepts a skipped `e2e` only when `decide` succeeded with `e2e` `'false'`. With `'true'`, anything but `success` fails it, including a run cancelled before the tests started; with no output (`decide` failed or was cancelled), it fails.
- `ci` doesn't need `decide`: they start together, and a re-run of `decide` leaves `ci`'s result alone.
- A docs-only PR into the default branch skips the tests (`skip-on-docs-only`). A PR into another branch doesn't: a stack's top PR is diffed against the PR below, and skipping it would leave the whole stack untested. `only-stack-top: false` runs them on every PR.
- A lower PR's green gate means the tests are left to the top PR, not that they passed on it. Merge a stack from its top (`gh stack merge`); merging a lower PR on its own merges code the tests haven't run on.
- `decide` reads the PR's draft state from the API, not from the event, so a re-run sees the PR as it is now.
- `changes` is a JSON array of the names of the caller's `filters` that match (`[]` with none); a file matches a filter when it matches any of its patterns. Read it with `|| '[]'`: the output is empty when `decide` was skipped or failed, and `fromJSON('')` is an error in a condition that is evaluated then (one with `always()`).
- `report-path` uploads those paths (from the repository root, one per line) as the `playwright-report` artifact (`report-name`), kept 14 days, when the test job fails. Empty by default.
- A PR's place in a stack can change without a run on it: a PR opened on top of it doesn't stop tests already running (harmless), and when the PR above closes, moves to another base, goes back to draft or is rewritten without the commits of the PR below (rebased onto main, say), the PR below becomes the top while its last run skipped the tests. `e2e-stack-retrigger.yml` covers the second case: unless that PR's latest run in this repo runs the tests itself or a newer one exists, it waits for that run to end (up to an hour) and re-runs its `decide` job; GitHub re-runs the jobs that depend on it (the tests, the gate and any job gated on `changes`). A re-run tests the merge commit the run started with. GitHub re-runs a run at most 50 times and within 30 days: past that the job fails and says to push to the PR below instead. GitHub also starts no `pull_request` workflow on a PR with a merge conflict, so when the PR above has one, rewriting it, closing it or turning it back into a draft re-runs nothing below. The PR below then stands alone with a green gate and no browser tests: push a commit to it before merging it.
- `e2e-stack-retrigger.yml` runs on `ubuntu-latest`, never on `vars.RUNS_ON`, so it can't hold the runner that run needs; the time it waits is billed in a private repo. A push to a PR into the default branch or to a draft starts no runner, and one to a stacked PR that still contains the PR below ends in under a minute.
- Right after a draft is marked ready, or the PR above closes, moves or drops the commits of the PR below, the head commit still shows the earlier green gate, with the tests skipped, until the new run or re-run posts its own. Wait for that run's `e2e / e2e` before merging such a PR, and don't use auto-merge on it. Say so in the repo's CLAUDE.md.

```yaml
# .github/workflows/e2e-stack-retrigger.yml
name: E2E stack retrigger
on:
  pull_request:
    types: [closed, edited, converted_to_draft, synchronize]

permissions:
  actions: write
  pull-requests: read

jobs:
  retrigger:
    uses: unstable-studios/.github/.github/workflows/e2e-stack-retrigger.yml@main
    with:
      ci-workflow: ci.yml
      decide-job: decide / decide
      e2e-job: e2e / e2e
```

### Signed-in Browser Tests

Tests that open the app already signed in, as a throwaway user on the Auth0 test tenant ([`@unstable-studios/auth0/testing`](https://github.com/unstable-studios/echo-libs/tree/main/packages/auth0#signed-in-tests-playwright)). Three parts: a client on the test tenant (the Terraform module below), the app's own SPA client and API there, and a second call of `playwright.yml`.

Test values live in a Doppler config of their own, `ci`. The job that runs the tests reads the whole config it is given, and a pull request's code runs in that job, so it never gets `base`: that holds the app's live secrets and the test tenant's management client. The job's token for `ci` is read-only; Terraform writes with a second token the job never sees.

**The client.** [`terraform/auth0-test-client`](terraform/auth0-test-client) makes the app's CI client on the test tenant: the password-realm grant to sign a test user in without a login page, enabled on the `test-users` connection, and the Management API scopes `create:users`, `read:users` and `delete:users`. It writes what the tests read to the `ci` config.

```hcl
# infra/auth0-test.tf
# data.doppler_secrets.this is the app's own: `data "doppler_secrets" "this" {}`
# on the default doppler provider, which reads `base`.
provider "auth0" {
  alias         = "test"
  domain        = data.doppler_secrets.this.map.AUTH0_TEST_MGMT_DOMAIN
  client_id     = data.doppler_secrets.this.map.AUTH0_TEST_MGMT_CLIENT_ID
  client_secret = data.doppler_secrets.this.map.AUTH0_TEST_MGMT_CLIENT_SECRET
  audience      = data.doppler_secrets.this.map.AUTH0_TEST_MGMT_AUDIENCE
}

provider "doppler" {
  alias         = "ci"
  doppler_token = data.doppler_secrets.this.map.DOPPLER_TOKEN_CI_WRITE
}

module "auth0_test_client" {
  source = "git::https://github.com/unstable-studios/.github.git//terraform/auth0-test-client?ref=main"
  providers = {
    auth0   = auth0.test
    doppler = doppler.ci
  }

  app             = "my-app"
  doppler_project = "my-app"
}
```

| Doppler key | Config | Written by | Value |
| --- | --- | --- | --- |
| `AUTH0_TEST_MGMT_DOMAIN`, `AUTH0_TEST_MGMT_CLIENT_ID`, `AUTH0_TEST_MGMT_CLIENT_SECRET`, `AUTH0_TEST_MGMT_AUDIENCE` | `base` | By hand, once, as references to Doppler `auth0-test/base` | The test tenant's management client, for the `auth0.test` provider |
| `DOPPLER_TOKEN_CI_WRITE` | `base` | By hand, once | A service token for the `ci` config with write access, for the `doppler.ci` provider. Only Terraform uses it |
| `DOPPLER_TOKEN_CI` | `base` | By hand, once | A second service token for the `ci` config, read-only (a service token's default). The test job reads with it |
| `AUTH0_TEST_TENANT_DOMAIN` | `ci` | The module | The test tenant's `auth0.com` domain |
| `AUTH0_TEST_CI_CLIENT_ID`, `AUTH0_TEST_CI_CLIENT_SECRET` | `ci` | The module | The CI client |
| `AUTH0_TEST_CI_CONNECTION` | `ci` | The module | `test-users` |

The `ci` config and both tokens come first: the plan of the pull request that adds the HCL reads `DOPPLER_TOKEN_CI_WRITE` and the four references from `base`.

```sh
p=my-app
doppler environments create ci ci -p "$p"
# the job token: read-only, the default
(t="$(doppler configs tokens create tests -p "$p" -c ci --plain)" && [ -n "$t" ] &&
  printf %s "$t" | doppler secrets set DOPPLER_TOKEN_CI -p "$p" -c base --silent >/dev/null)
# the Terraform token
(t="$(doppler configs tokens create terraform -p "$p" -c ci --access read/write --plain)" && [ -n "$t" ] &&
  printf %s "$t" | doppler secrets set DOPPLER_TOKEN_CI_WRITE -p "$p" -c base --silent >/dev/null)
# prints two lines, "tests read" and "terraform read/write", each with its date and slug
doppler configs tokens -p "$p" -c ci --json | jq -r '.[] | "\(.name) \(.access) \(.created_at) \(.slug)"'
# sets a throwaway key in ci with the stored write token, removes it,
# then prints "write token works"
(t="$(doppler secrets get DOPPLER_TOKEN_CI_WRITE -p "$p" -c base --plain)" && [ -n "$t" ] &&
  DOPPLER_TOKEN="$t" doppler secrets set WRITE_PROBE=1 -p "$p" -c ci --silent >/dev/null &&
  doppler secrets delete WRITE_PROBE -p "$p" -c ci --yes --silent >/dev/null &&
  echo "write token works")
```

- A token command that fails stores nothing, and the last command prints nothing when the stored value is missing or empty.
- The last command matters because a plan before the first apply never uses the write token: a wrong token under that name passes that plan and fails the first apply.
- A third line in the listing is an extra token: one whose value was never stored, or one a second run replaced. Revoke it by its slug, the last column, then run the last command again: `doppler configs tokens revoke <slug> -p "$p" -c ci`.
- If the last command stops at the delete, `WRITE_PROBE` is still in `ci`: delete it by hand.

The repository's sync of `base` brings both tokens to GitHub as repository secrets. Only `DOPPLER_TOKEN_CI` is ever passed to a job.

- The module refuses any tenant that isn't in its own list of test tenants. It checks the domain the provider sends its calls to, so a provider set to a live tenant fails the plan. A tenant without the `test-users` connection (echo-core's `auth0-test-core` stack makes it) fails too.
- It refuses to write to `base`, `release` or `prd`. The `AUTH0_TEST_` prefix is a second guard: a value in the wrong config can't replace a live `AUTH0_*` one.
- It fails when Auth0 returns no secret for the client, which happens without an error when the management client lacks `read:client_keys`.
- The app's SPA client and API on the test tenant stay in the app's Terraform, on the same two providers, with their values written to `ci` under `AUTH0_TEST_` names of the app's choosing (`AUTH0_TEST_CLIENT_ID`, `AUTH0_TEST_AUDIENCE`). A `post-login` action is bound with `auth0_trigger_action` (singular) and returns early for other apps' clients: the tenant is shared.
- `deploy-cloudflare.yml` leaves `AUTH0_TEST_*` out of the Worker by default, which covers the management client's references in `base`. A caller with its own `doppler-exclude-keys` adds `AUTH0_TEST_` to it and keeps `DOPPLER_`, which is what keeps the two tokens out.
- `?ref=main` follows this repo, like the workflows. `deploy-terraform.yml` fetches the module on every run (it caches providers only); locally, `terraform init -upgrade` picks up a change.
- To rotate the client's secret, rotate it in Auth0 and apply: the module writes the new value to Doppler.
- The module's tests are offline: `terraform init && terraform test` in its folder.

**The job.** A second call of `playwright.yml`, with the `ci` config and a command that deletes the users a stopped run left:

```yaml
  signed-in:
    needs: decide
    # It reads secrets: on a pull request, only one from this repo by a person
    # or by Claude's sessions. Renovate's and Dependabot's bring package
    # versions nobody has looked at yet.
    if: >-
      needs.decide.outputs.e2e == 'true' &&
      (github.event_name != 'pull_request' ||
        (github.event.pull_request.head.repo.full_name == github.repository &&
          (github.event.pull_request.user.type == 'User' ||
            github.event.pull_request.user.login == 'unstable-studios-claude-sessions[bot]')))
    uses: unstable-studios/.github/.github/workflows/playwright.yml@main
    with:
      playwright-script: pnpm e2e:signed-in
      # runs when the tests failed or the run was cancelled too
      cleanup-script: pnpm e2e:signed-in:cleanup
      report-name: playwright-report-signed-in
      report-path: |
        playwright-report-signed-in/
        test-results-signed-in/
      doppler-project: my-app
      doppler-config: ci
    secrets:
      DOPPLER_TOKEN: ${{ secrets.DOPPLER_TOKEN_CI }}
```

- Not a job of the gate: `ci-gate` doesn't `need` it. It skips for pull requests that get no secrets, and it depends on Auth0 being up, so a required check on it would block merges for reasons the change didn't cause. Read its result on the pull request before merging.
- `decide` itself has no author check and says yes to a fork's pull request, so the condition is on this job.
- `DOPPLER_TOKEN_CI` is read-only, so nothing that runs in the job can change the test values for a later run or add a value to `ci`. Never pass `DOPPLER_TOKEN_CI_WRITE` to a job: Terraform reads it from `base` itself.
- That holds for this job only. A job that reads `base` on a pull request, such as a Terraform plan run with `base`'s token, reaches everything in `base`, the write token included.
- `cleanup-script` is the app's own command around the package's `cleanUp`. It runs with the same Doppler config as the tests, and is skipped when the tests never started. If it fails, the job fails.
- `report-name` keeps this job's report apart from the local browser tests' in the same run.
- The upload never includes `.playwright-artifacts-*`, where a stopped run leaves raw traces with the test users' tokens. The package keeps tokens out of the finished traces of the contexts it opens; a trace of any other context in `report-path` is uploaded as it is.

### CI for an Apple App

```yaml
# .github/workflows/ci.yml
name: CI
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read
  pull-requests: read

jobs:
  test:
    uses: unstable-studios/.github/.github/workflows/ci-apple.yml@main
```

The repo provides `scripts/test`, which takes an iOS major version (`scripts/test 27`), picks a simulator of that version and runs the tests and builds. The workflow sets `DEVELOPER_DIR` to the matrix entry's Xcode.

- Every run tests each entry of `matrix`: by default Xcode 27.2 on iOS 27 and Xcode 26.6 on iOS 26. Pass your own JSON list to change that, or `pull-request-matrix` to test less on pull requests.
- The Mac is the org's macOS runner pool when the org variable `RUNS_ON_MACOS` is set, which private repos see. What the pool has installed is listed in `unstable-studios/echo-core` under `runners/macos`: a matrix entry must name an Xcode and an iOS that are there. Without the variable, each entry's `hosted` label picks one of GitHub's macOS runners: `xcode-27` for Xcode 27.2 and `macos-26` for Xcode 26.6 (GitHub's `xcode-27` image has no iOS 26 simulator). An entry can name a different Xcode for GitHub's runner with `hosted-xcode`.
- The caller must grant `contents: read` and `pull-requests: read` (the docs-only check lists the pull request's files); without them the run fails at startup.
- A pull request that only touches docs skips the tests and still reports success. Every run finishes: a newer push to a pull request doesn't cancel the run before it (#100).
- It's one job per matrix entry: on GitHub's runners every job is billed a whole minute at the macOS rate.
- The pool's runners aren't fresh machines. A job there shares a home folder, build caches and simulators with earlier jobs, and a pull request's own scripts run as the runner's account. That's why only private repos see the variable, and why `publish-testflight.yml` never uses it: the signing key would be on a runner that pull requests' code runs on.

### Publish an iOS App to TestFlight

Chained off release-please, so merging the release PR uploads that version:

```yaml
jobs:
  release:
    uses: unstable-studios/.github/.github/workflows/release-please.yml@main
    with:
      environment: release
    secrets: inherit

  testflight:
    needs: release
    if: needs.release.outputs.release_created == 'true'
    uses: unstable-studios/.github/.github/workflows/publish-testflight.yml@main
    with:
      project: MyApp.xcodeproj
      scheme: MyApp
      version: ${{ needs.release.outputs.version }}
    secrets:
      ASC_KEY_P8: ${{ secrets.ASC_KEY_P8 }}
```

Pass `ref` too when the caller has the release's commit (release-please's `sha` output), so the build is the tagged commit even if `main` has moved on.

The job always runs in the calling repo's `testflight` environment, which isn't an input, and reads the App Store Connect key from it: `ASC_KEY_ID` and `ASC_ISSUER_ID` as variables, `ASC_KEY_P8` as a secret. Keep the key in Doppler, in a config of its own, with a GitHub sync to that environment and "Sync unmasked secrets as variables" on. The secret has to be passed by name even though it only exists in the environment ([reusing workflows](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows)).

- The archive is unsigned (`CODE_SIGNING_ALLOWED=NO`); `xcodebuild -exportArchive -allowProvisioningUpdates` signs it, with the export options' automatic signing. That is cloud signing: no distribution certificate on the runner, and no Apple Development certificate for the archive. The key is a team key with the Admin role. Apple's engineers have said API keys only support exporting archives, not building them ([forum report, cited in a community PR](https://github.com/T0mSIlver/starbridge/pull/1416)), which is why the archive doesn't sign in.
- Xcode embeds entitlements only when it signs, and the export signs with the entitlements it finds on the archived binaries, so an unsigned archive would lose App Groups without an error ([a community report of exactly that](https://github.com/Nicolapps/let-it-go/pull/5)). The job therefore signs the app and every bundle nested in it ad hoc (`codesign --sign -`: no certificate, no keychain) with their entitlements files, innermost first: `PlugIns/*.appex`, `Extensions/*.appex` (ExtensionKit), `Watch/*.app` and `AppClips/*.app`, at any depth (a Watch app's own extensions included). It finds each target in `xcodebuild -showBuildSettings -json -alltargets -configuration Release -sdk iphoneos` (run again with `-sdk watchos` and so on for bundles built for another SDK, because `-sdk` applies to every target and would hide `CODE_SIGN_ENTITLEMENTS[sdk=watchos*]`) by bundle identifier (`-scheme` lists only the app target, not its embedded extensions). When two targets share one it uses the archived bundle's file name (`FULL_PRODUCT_NAME`), then the platform the bundle was built for (its `CFBundleSupportedPlatforms` against the target's `SUPPORTED_PLATFORMS`, so two targets that share a bundle id and product name but support different platforms can be told apart; a universal-purchase iOS and macOS pair is the case this is meant for, untested on a real project), and fails if that still leaves more than one. It then reads `CODE_SIGN_ENTITLEMENTS`, expands `$(VAR)` references from that target's build settings, and fails if `com.apple.security.application-groups` isn't on the archived binary afterward. Everything nested is signed ad hoc too, innermost first (a bundle's `Frameworks/*.framework` and `*.dylib`, then the bundle, up to the app), because `codesign` needs nested code signed before its container; only targets with an entitlements file get `--entitlements`. The job fails if a nested bundle's target resolves none for its own SDK but one for iphoneos, or if `CODE_SIGN_ENTITLEMENTS` names a file that doesn't exist, or if the app's own target resolves none (it asks for the `iphoneos` SDK, since a project can set `CODE_SIGN_ENTITLEMENTS[sdk=iphoneos*]`). This was chosen over archiving with `CODE_SIGN_IDENTITY=-`, which I found no report of working for a device archive and which keeps Xcode signing during the archive, the step the key is reported not to support; it is untried.
- The export runs twice from the same archive: first with the options' `destination` set to `export`, into a folder, where the job reads each signed binary's entitlements from the `.ipa` and fails if an application group is missing; then with the caller's options, whose `upload` sends it. Nothing reaches App Store Connect unless the check passes. (`xcrun altool --upload-app` would upload the checked file itself, but it needs the key in `~/.appstoreconnect/private_keys` or `API_PRIVATE_KEYS_DIR`, and its documentation is `man altool` only; a second `-exportArchive` reuses the flow that works.)
- The key file is written after the archive and the entitlements step, just before the export, so the key isn't on disk when the caller's build phases and package plugins run (a process they start could outlive the archive step).
- Limit the environment to the branch the caller runs on (`main` when chained off release-please). Whoever can run a workflow there can use the key.
- The environment is fixed because its branch rule is also what keeps other branches off the publish runner: the runner group limits the workflow and the repos, not the caller's branch. If a caller could name another environment, a workflow on any branch could run the job on the publish runner without the key and change the account's files before the next real upload.
- Create the `testflight` environment with its `main` branch rule before adding a repo to the `testflight-publish` runner group; GitHub creates a missing environment on first use with no protection rules ([managing environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)).
- With no `version`, it reads the root package's version from `.release-please-manifest.json`. A `workflow_dispatch` caller then uploads whatever is on the branch it ran for, under the last released version, as a new build.
- The build number is the time in UTC to the minute (`202611251630`), so it rises across re-runs, renamed workflows and several callers alike.
- The key's ID and issuer ID show in the job's log, because `xcodebuild` prints its command line. They are no use without the key file. In a public repo they would be public.
- The repo provides an export options plist (default `Config/TestFlight-ExportOptions.plist`) with `method` `app-store-connect`, `destination` `upload`, `teamID` (the unsigned archive records no team, so the export takes it from here; the job fails early without it), and its Info.plist answers the export compliance question (`ITSAppUsesNonExemptEncryption`).
- The Mac is the runner the org variable `RUNS_ON_MACOS_PUBLISH` names, and GitHub's `xcode-27` when it isn't set, with Xcode 27.2 on either. `runs-on` and `xcode-path` override both. The publish runner is one only publish jobs use, outside the CI pool (`RUNS_ON_MACOS`), so no pull request's build can leave a process behind there that reads the key. A `check-runner` job, with no environment and no secrets, runs first on `ubuntu-latest` and fails unless the runner the upload would use is `RUNS_ON_MACOS_PUBLISH`, the label `echo-macos-publish` or one of GitHub's macOS runners (`xcode-27`, `macos-latest`, `macos-<n>`, with `-large` or `-xlarge`), so the key is never sent to a CI pool runner. It is an allow list because the pool's runners also carry the default labels (`self-hosted`, `macOS`, `ARM64`); the publish runner's label follows `unstable-studios/echo-core`: change both together. The upload job checks the runner's name again as a backstop.
- One runner per publish account: the keychain list and provisioning profiles are per account, so two runners sharing an account would undo each other's.
- The org runner group `testflight-publish` keeps other workflows off the publish runner, not its label: selected repositories tabstash-apple and rabbithole-apple, and workflows limited to `unstable-studios/.github/.github/workflows/publish-testflight.yml@refs/heads/main`. The calling repo's own code on the allowed branch still runs there during the archive (build phases, package plugins); the key is written only after it. `vars.RUNS_ON` doesn't apply: it names a Linux runner.
- A self-hosted runner keeps its home folder, so there the job signs with a keychain it creates in `$RUNNER_TEMP` and makes the only one on the account's search list. Its last steps (`if: always()`) delete that keychain, restore the account's keychain list and default, and remove any provisioning profile the job downloaded. On GitHub's runners signing uses the login keychain, as before.
- On a self-hosted runner the job also removes anything new in `~/Library/Keychains`. The first `xcodebuild` call can make macOS create the account's data protection keychain there (`<hardware UUID>/keychain-2.db`), which the search list doesn't cover and which may hold an Apple Development key if signing made one. `secd`, the account's keychain daemon, stays running between jobs with that database open, and its scheduled tasks can start it again after a job. So at the start the job stops `secd`, waits for it to exit and removes any data protection keychain an earlier job left; at the end it stops `secd` again around removing the new entries. launchd starts it again on demand. The step fails if a removal fails (unlinking an open SQLite database [can corrupt it](https://www.sqlite.org/howtocorrupt.html), which is why it waits for `secd` to exit first). The start-of-job list of what's already in `~/Library/Keychains` leaves out `<UUID>` folders, so one recreated after the removal is still deleted at the end.
- Cleanup on a self-hosted runner also deletes Xcode's URL caches and HTTP stores: `com.apple.dt.xcodebuild`, `com.apple.dt.Xcode.ITunesSoftwareService` and `com.apple.itunes.swinfo` under `~/Library/Caches` and `~/Library/HTTPStorages`, and `~/Library/Application Support/com.apple.dt.Xcode.ITunesSoftwareService`. A URL cache keeps request headers, which can include the App Store Connect token `xcodebuild` makes from the key ([valid up to 20 minutes](https://developer.apple.com/documentation/appstoreconnectapi/generating-tokens-for-api-requests)).
- What a self-hosted job leaves in the account's home: SwiftPM's caches (`~/Library/Caches/org.swift.swiftpm`, `~/Library/org.swift.swiftpm`, and `~/.swiftpm`, which links to them). They hold clones of the app's package dependencies, their fingerprints and parsed manifests, and no credentials; a private dependency's source would be there. Also Xcode's preferences, and `~/Library/Developer/CoreSimulator`, `~/Library/Developer/DVTDownloads`, `~/Library/Caches/com.apple.cds*`, `~/Library/Logs/CoreSimulator` and `~/Library/Containers/com.apple.CoreDevice.*`, none of which holds credentials.
- On both, the build goes to `$RUNNER_TEMP` (`-derivedDataPath`, and `TMPDIR` for distribution logs and export staging), and the key file, archive and build are deleted at the end.
- On a self-hosted runner each run's keychain is new. Signing the archive with `-allowProvisioningUpdates` used to create an Apple Development certificate ("Created via API") each run, with its private key in the job keychain, and Apple emailed the account holder about each one. Once cleanup deletes that key, such a certificate can't sign, and while it exists the next run fails ("Your account already has an Apple Development signing certificate for this machine, but its private key is not installed in your keychain"). The archive is now unsigned, so the job should make none. The step "Revoke the job's Apple Development certificate" (`if: always()`, self-hosted only) stays as a fallback in case the export still makes one. It runs before the key and the keychain are deleted, even when an earlier step failed:
  - It takes the certificates whose private key is in the job keychain (`security find-identity`), so only ones this job made, and reads their serial numbers with `openssl x509 -serial`.
  - Before the export it also lists the account's `DEVELOPMENT` certificates and keeps their ids. After, a certificate that is new and wasn't revoked above (its key went elsewhere, the data protection keychain say) fails the job with its id, instead of passing silently; it isn't revoked, since nothing shows it is the job's. With none new, the log says so.
  - It lists the account's `DEVELOPMENT` certificates ([`GET /v1/certificates`](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-certificates)) and matches serials as hex, ignoring case and leading zeros: a serial is a positive integer ([RFC 5280, 4.1.2.2](https://www.rfc-editor.org/rfc/rfc5280#section-4.1.2.2)), and `openssl` prints it a byte at a time, so it can start with `0`.
  - It revokes each match ([`DELETE /v1/certificates/{id}`](https://developer.apple.com/documentation/appstoreconnectapi/delete-v1-certificates-_id_)). The account's other certificates, by name or date, are never touched. A certificate in the keychain without its key there gets a warning and stays. With no Apple Development key in the job keychain nothing is revoked, which is the expected case.
  - The token is an ES256 JWT made with `/usr/bin/openssl` and the job's key, expiring in 10 minutes ([generating tokens](https://developer.apple.com/documentation/appstoreconnectapi/generating-tokens-for-api-requests)). It's masked, sent only to `api.appstoreconnect.apple.com` and never printed.
  - If revocation fails, the job fails with an error naming the serial, and the rest of cleanup still runs. Revoke that certificate in Certificates, Identifiers & Profiles before the next upload.
- Uploads from one repo run one at a time (the concurrency group is per repo).

First used by `rabbithole-apple`.

### Custom Overrides (e.g. Electron)

For repos needing custom steps (like Electron cross-platform builds), use the shared workflows for the common parts and add repo-specific jobs:

```yaml
jobs:
  ci:
    uses: unstable-studios/.github/.github/workflows/ci.yml@main
    with:
      node-version: "24"
      build-script: "pnpm run typecheck && electron-vite build"
      post-build-script: |
        test -d out/main && test -d out/preload && test -d out/renderer
    secrets: inherit

  # Repo-specific: cross-platform Electron builds
  build-release:
    needs: ci
    strategy:
      matrix:
        os: [macos-latest, windows-latest, ubuntu-latest]
    runs-on: ${{ matrix.os }}
    steps:
      # ... electron-builder steps
```

## Conventions

- **Package manager**: pnpm everywhere
- **Runner**: All workflows respect `vars.RUNS_ON`, defaulting to `ubuntu-latest`, except the `check-runner` job of `publish-testflight.yml`, which always runs on `ubuntu-latest` so publishing doesn't depend on the Linux pool. It's set at the org level for private repos (`unstable-studios/echo-core`, decision 0007). `ci-apple.yml` needs a Mac and uses `vars.RUNS_ON_MACOS` the same way. `publish-testflight.yml` uses `vars.RUNS_ON_MACOS_PUBLISH`, a runner only publish jobs use, and takes a `runs-on` input to override it. `playwright.yml`'s test job takes `vars.E2E_RUNS_ON` first, so a repo can send its browser tests to a pool that caps how many run at once (`echo-turbine-e2e`, at most 2, in `unstable-studios/echo-core`'s runners/README.md); size Playwright's `workers` to that pool's pods (4 CPUs), not the host.
- **Caching**: the pnpm store and Terraform plugin caches use GitHub's cache on GitHub-hosted runners only (`if: runner.environment == 'github-hosted'`). On self-hosted runners (echo-turbine) uploading to GitHub's cache took minutes per job; there, pnpm 11+ share a store on the host, and pnpm 10 keeps its store in the job's pod and downloads its packages every job (unstable-studios/echo-core#449). Follow the same rule for new `actions/cache` steps and `setup-*` `cache:` inputs.
- **Concurrency**: the shared CI workflows (`ci.yml`, `decide.yml`, `playwright.yml`, `ci-apple.yml`) have no concurrency group, and no job in a workflow that feeds a required check (`ci / CI`, or a caller's gate) has one: a job-level group cancels a job inside a run whose gate then fails (#100). A caller may cancel superseded runs with one workflow-level group keyed on the PR number that cancels only on `synchronize` (see Browser Tests): a push of a new commit cancels the whole older run, whose failed gate is on an older commit, and the head commit's run completes. Other events (opened, reopened, ready_for_review, and the doubled events of `gh stack submit`) can carry the head commit of the run in progress; cancelling that run leaves a failed gate on the head commit that blocks the merge (#100), so they wait, and a waiting run that a newer one replaces never started and has no gate. `deploy-cloudflare.yml`, `deploy-terraform.yml`, `publish-testflight.yml` and `release-please.yml` never cancel a running run; a newer one replaces one still waiting. `publish-npm.yml` and `publish-relay.yml` never cancel either, and keep waiting runs in line (`queue: max`), one at a time per repo and `package-filter` (npm) or `org` and `product` (Relay). Past 100 waiting runs GitHub cancels the extras. The queue only covers runs that reach the publish job: a caller with its own workflow-level group can still lose a waiting run on the default queue, so that group needs `queue: max` too. `preview-cloudflare.yml` cancels a superseded preview, since only the latest one matters. A repo's own deploy workflow sets its own rule.
- **Release PRs**: `ci.yml` gives a release PR the release checks instead of the full CI, since its commits already passed; `release-pr-check.yml` does the same for callers of other test workflows. Identify a release PR by its author, branch prefix and source repository together (see Usage), never by branch name alone.
- **Timeouts**: every job in the shared workflows sets `timeout-minutes`, since the default is six hours and a hung job holds a runner that long. `ci.yml`, `playwright.yml`, `ci-apple.yml`, `publish-testflight.yml`, `deploy-cloudflare.yml` and `deploy-terraform.yml` take a `timeout-minutes` input. A timeout mid-deploy leaves the deploy half done, so a slow deploy raises it rather than hits it.
- **Secrets**: Use `secrets: inherit` to pass all secrets from the caller. Doppler integration is opt-in via `doppler-project` input.
- **Conventional commits**: Enforced via `commitlint.yml`. Repos should have `@commitlint/config-conventional` as a dev dependency.
- **Database migrations**: Use [Drizzle ORM](https://orm.drizzle.team/) with `drizzle-kit` for D1 schema management. Define schema in TypeScript, generate migrations with `drizzle-kit generate`, and run them in CI via the `migration-command` input on `deploy-cloudflare.yml`. This replaces hand-written SQL migrations and `wrangler d1 migrations apply`.
