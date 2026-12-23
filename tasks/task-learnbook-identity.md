# Set the LearnBook App and Repository Identity

- **Status:** `done`
- **Owner:** Repository maintainer
- **Decision:** [Repository and app identity](../docs/learnbook/decisions/standalone-repository.md)

## Acceptance

- The checkout, Xcode targets and shared scheme, app display name, and tooling use LearnBook. Bundle, Keychain, and local storage identities are independent, with no data migration.
- Keep canonical specs and unresolved roadmap items. Do not carry over historical work records or repository-specific references.
- Full verification passes in a separate checkout. Leave the local Git repository uncommitted and without a remote.

## Plan

1. Align source namespaces, Xcode, engine, tooling, and documentation with the new identity.
2. Check paths and links, build the engine, and run `./init.sh` in a separate checkout. Confirm bundle identity using the hosted tests.

## Verification and Handoff

- A separate checkout passed `npm ci`, `npm run build`, and `./init.sh`: format, strict lint, 20 engine tests, iPhone and iPad simulator builds, unsigned macOS build, and 111 iPhone tests. Hosted tests check the app name, bundle ID, and local storage and Keychain namespaces.
- Repository paths, file contents, and local documentation links passed the identity and link checks. Git has no commits, staged files, or remote.
- `bundle exec fastlane ios prepare` confirmed automatic signing is configured. Signed IPA export and Diawi upload were not tested; provision the new bundle ID before distribution.
