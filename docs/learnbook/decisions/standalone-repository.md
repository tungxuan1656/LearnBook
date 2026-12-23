# ADR: LearnBook Repository and App Identity

- **Status:** Accepted

## Decision

LearnBook builds as a single native app from one standalone repository. It owns its Xcode project, tests, static `pi-mobile` engine, and release tooling. Xcode consumes the generated engine bundle from `engines/pi-mobile/dist/`; it does not run Node.

Use `LearnBook` for the display name, app target, and shared scheme. Use `com.tungxuan.learnbook` for the bundle ID and Keychain service, and `Application Support/learnbook/` for local files. See the [local data contract](../contracts/local-data.md) for storage details.

## Consequences

- App installs start with independent storage, preferences, and credentials. Do not discover or migrate another app's data at startup.
- Signed distribution needs provisioning for `com.tungxuan.learnbook` under the configured Apple development team.
