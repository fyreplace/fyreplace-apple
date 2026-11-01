# AGENTS.md — fyreplace-apple

Apple client app for [Fyreplace](https://fyreplace.net) — Swift (SwiftUI), Xcode project
`Fyreplace.xcodeproj` with targets `Fyreplace` and `FyreplaceLegacy`; tests in `FyreplaceTests`
(unit) and `FyreplaceUITests`.

- gRPC stubs are generated from the `protos` submodule (`FyreplaceLegacy/Resources/protos`,
  github.com/fyreplace/fyreplace-protos) via grpc-swift (SwiftPM). **Never edit generated code**:
  change the `.proto` files in the submodule, commit there, then bump the pointer here. SwiftPM
  build plugins (e.g. GRPCProtobufGenerator) must be trusted once via `Scripts/trust-spm-plugins.sh`.

## Fyreplace-wide rules

- **Minimal comments** — write self-explanatory code with precise naming. Add a comment only for a non-obvious constraint or an intentional deviation; never narrate what the code already says.
- **Conventional commits** — commit messages follow the [Conventional Commits](https://www.conventionalcommits.org) format: `type(scope): subject` (e.g. `feat(ui): add dark mode`). Keep them short: a concise subject line (≤ 72 characters) and, when needed, a brief body.

## Commands

- Build and test from Xcode (schemes `Fyreplace` / `FyreplaceLegacy`), or via `xcodebuild`.
- `make` runs `Config/Config.sh` to generate the app config.

## Config and versioning

- App config lives in `Config/Config.xcconfig` / `Config.Release.xcconfig`; secrets come from a
  gitignored root `.env` (copy `.env-example`).
- Version numbers are computed from git in `Config/Config.sh` (`git describe --tags`, branch name,
  commit count) — never bump versions by hand.
