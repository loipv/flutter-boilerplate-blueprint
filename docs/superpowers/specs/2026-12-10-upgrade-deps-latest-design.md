# Upgrade all dependencies to latest — design

Date: 2026-12-10 · Size: small change (short design)

## Intent

Ten Dependabot PRs are open and none can merge cleanly. Bring the blueprint up to the
latest stable versions in one pass, then close the Dependabot backlog.

Why one pass: Flutter 3.41.4 (pinned in `.fvmrc` and three workflows) blocks most newer
packages. `pub outdated` shows freezed 4, riverpod 3.5, go_router 18 and others as not
resolvable on it, so the Dependabot pub PR fails CI as-is. Dependabot's 5-PR limit also
hides several majors (go_router 18, sentry 10, posthog 6, lucide 4,
flutter_local_notifications 23, permission_handler 13, sign_in_with_apple 8,
flutter_slidable 5, cupertino_icons 2).

## Goals

- Flutter SDK → latest stable (3.50.2) in `.fvmrc`, `ci.yml`, `integration.yml`, `blueprint.yml`, plus `environment.sdk` in `pubspec.yaml` if the new Dart needs it.
- Every direct pub dependency at its latest version, majors included, with code fixed for API changes and `make codegen` rerun.
- `functions/` and `firebase_tests/` npm packages at latest (exceptions below).
- GitHub Actions at latest majors (checkout 7, cache 6, setup-node 7, setup-java 5, release-please-action 5).
- Docs that name versions (`docs/tech.md`, setup docs, README) updated to match.
- All 10 Dependabot PRs closed after the merge.

## Non-goals

- New features or refactors beyond what the upgrades require.
- Moving the Cloud Functions runtime off Node 22.

## Anti-goals

- No silent behavior changes: if a major changes runtime behavior (auth flow, notifications scheduling, ad consent, Sentry/PostHog init), match the old behavior and note it.
- No loosening of the project rules in `AGENTS.md` (lint, coverage gate, layout check) to make an upgrade pass.

## Constraints

- `make release-preflight` (format, analyze, l10n, layout, coverage gate) and `make test-firebase` must pass. `blueprint.yml` scaffolds an app and tests it, so the BEGIN/END optional blocks (`REMOTE_CONFIG`, `POSTHOG`, `SENTRY`, `NOTIFICATIONS`, `ADS`) must stay intact and still work when stripped.
- `fvm flutter` only, never bare `flutter`.

## Approaches

1. **One branch, one PR, commits grouped by ecosystem** — *chosen*. Order: Flutter SDK + pub (with code fixes and codegen) → `functions/` → `firebase_tests/` → Actions. Each group passes its checks before the next. Upgrades that depend on each other (SDK → riverpod/freezed → generated code) are verified together, and one `blueprint.yml` run covers everything.
2. One PR per ecosystem. Easier review, but four CI rounds, and the pub PR holds nearly all the risk anyway.
3. Fix on the Dependabot branches. Rejected: the pub PR can't resolve without the SDK bump, and Dependabot rebases over manual edits.

## Decided

- Branch `chore/upgrade-deps-latest`, approach 1 (user).
- Upgrade to latest including the Flutter SDK (user).
- Release as v1.6.0 via `feat(deps):`, not a major (user).

## Calls I made (correct any)

- **Node / @types/node:** keep Node 22 and `@types/node` at the latest `^22`, since types should match the runtime. Add a Dependabot `ignore` for `@types/node` semver-major in `/functions` (and `/firebase_tests` if present).
- **TypeScript 7:** try it. If `tsc`, the functions build or vitest breaks and a fix isn't small, stay on latest 5.x and record why in the PR.
- **Release:** PR title `feat(deps): upgrade to Flutter 3.50.2 and latest dependencies` → release-please cuts **v1.6.0** (user chose minor over v2.0.0). Note the new minimum Flutter version in the PR description so it lands in the release notes.
- **Majors that can't be adopted** (for example a package that doesn't support the new SDK yet, or a migration that would mean a redesign): stay on the newest version that works, and list it in the PR with the reason.

## Left to the builder

- The exact code migrations per package (read each changelog or migration guide via Context7 / release notes).
- Whether `environment.sdk` needs a bump.
- Commit granularity inside each ecosystem group.
