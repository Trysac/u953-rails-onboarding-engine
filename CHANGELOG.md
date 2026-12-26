# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Rails engine (`Web`): pages, table, settings in `config.onboarding` and `on_complete`. It adds `rails` as a dependency.
- Added declarative multi-step onboarding `Flow` DSL, branching `Engine`, version migrations, HMAC-SHA256 resume tokens, `MemoryStore`, `JsonFileStore`, and `CLI`.
- Initial project structure from the factory utility template.
