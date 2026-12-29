# CLAUDE.md

## Repository Overview

This is the **org-level `.github` repo** for Unstable Studios. It contains reusable GitHub Actions workflows called by all repos in the org.

## Structure

```
.github/workflows/     # Reusable workflows (workflow_call trigger)
.github/actions/       # Composite actions shared by the workflows (e.g. setup-pnpm)
terraform/             # Terraform modules the org's repos source from here (auth0-test-client)
README.md              # Usage docs and examples
```

## Conventions

- All workflows use `on: workflow_call` — they are never triggered directly
- Every workflow respects `vars.RUNS_ON` with a default of `ubuntu-latest`, except `e2e-stack-retrigger.yml` (always `ubuntu-latest`: it waits for a run that may need the self-hosted runner it would hold) and the two that need a Mac with Xcode: `ci-apple.yml` uses `vars.RUNS_ON_MACOS` and falls back to the GitHub runner named in its matrix, and `publish-testflight.yml` uses `vars.RUNS_ON_MACOS_PUBLISH` (a publish-only runner, never the CI pool, because CI runs pull requests' code), falling back to `xcode-27`, unless its `runs-on` input names a runner. Its `check-runner` job (no environment, no secrets, on `ubuntu-latest`) allows only a publish runner or a GitHub macOS runner, before the upload job gets the key. Jobs on self-hosted Macs share a home folder with earlier jobs: anything a job writes outside `$RUNNER_TEMP` (keychains, DerivedData, profiles) it must remove in an `always()` step
- GitHub's cache (`actions/cache`, `setup-*` `cache:`) only on GitHub-hosted runners: `if: runner.environment == 'github-hosted'`. Uploading from the self-hosted echo-turbine runners takes minutes
- pnpm is the standard package manager across the org
- Third-party actions, in workflows and composite actions, are pinned to a full commit SHA with the exact version in a trailing comment (`uses: owner/action@<sha> # v1.2.3`), which Renovate updates. The org's own `unstable-studios/*` references stay at `@main`. actionlint doesn't check the inputs of a SHA-pinned action, so check them against its `action.yml`. A pin fixes the action's own repo, not what it pulls in: `rhysd/actionlint` (`lint-workflows.yml`) has no `action.yml`, so GitHub builds its Dockerfile, which uses the moving images `golang:latest`, `alpine:latest` and `shellcheck-alpine:stable`
- Concurrency: the shared CI workflows have no concurrency group, and no job feeding a required check (`ci / CI`, or a caller's gate) has one, because a job cancelled inside a run fails that check (#100). A caller may set one workflow-level group keyed on the PR number that cancels only on `synchronize` (a new head commit); other events can carry the head commit of the run in progress, and cancelling it leaves a failed gate there (README, Browser Tests). `deploy-cloudflare.yml`, `deploy-terraform.yml`, `publish-testflight.yml` and `release-please.yml` never cancel a running run, and a newer one replaces one still waiting; `publish-npm.yml` and `publish-relay.yml` also keep waiting runs in line (`queue: max`; past 100 GitHub cancels the extras), but only runs that reach the publish job, so a caller's own workflow-level group needs `queue: max` too or it can lose a waiting run; `preview-cloudflare.yml` cancels a superseded preview
- All user-controlled inputs (PR titles, branch names) are passed via `env:` variables, never interpolated directly in `run:` blocks
- Doppler integration is opt-in via `doppler-project` input
- Terraform modules in `terraform/` are sourced by git at `?ref=main`, like the workflows, so a change reaches every caller at its next `terraform init` (`deploy-terraform.yml` caches providers only, never `.terraform/modules`, for this reason): add variables with defaults, never rename or remove one. No lock file or `.terraform/` is committed. Each has offline tests (`terraform init && terraform test`, mocked providers); nothing in CI runs them, so run them before pushing
- This repo is public: a module holds no tenant secret, account ID or person's name. A test tenant's domain is fine
- `ci.yml` is one job (`ci / CI`, the check callers require): a pull request starts one runner. Its path check and release-PR check are steps, never jobs of their own. A caller with browser tests or path-gated jobs gets every other decision from one `decide.yml` job (whether `playwright.yml` runs, which of the caller's path filters match), never from a `changes` job of its own or a decision job inside a called workflow: each one is a runner. Its gate keeps `if: always()` and accepts a skipped job only when `decide` succeeded and said to skip it. Every job in every shared workflow sets `timeout-minutes`
- Release PRs skip full CI: `ci.yml` runs the release checks in its one job, only while every commit on the PR is the release app's (authored by it, committed and signed by GitHub as `web-flow`; else full CI). `release-pr-check.yml` has the same checks without that commit check, for callers of other test workflows. Both take `release-app-login`. A release PR is identified by author (`github.event.pull_request.user.login` is the release app's bot, `release-app-login` in `release-pr-check.yml`), head branch prefix `release-please` and `head.repo.full_name == github.repository`, never by branch name alone

## Editing Workflows

When modifying workflows:
- Ensure all `workflow_call` inputs have descriptions and sensible defaults
- Never introduce required secrets that aren't clearly documented
- Test with `act` or a test repo before pushing to main
- Keep backwards compatibility — adding inputs is safe, removing/renaming is breaking
