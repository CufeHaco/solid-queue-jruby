# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2025-11-07

### Added
- Initial release
- Runtime detection for JRuby
- Thread-based executor replacing fork-based spawning
- Supervisor monkey-patching for seamless integration
- Zero-configuration auto-installation
- Comprehensive test suite
- Thread-local worker state tracking
- Graceful shutdown support

### Features
- Drop-in compatibility with Solid Queue
- True parallelism on JRuby (no GVL)
- Cross-platform support (JRuby works everywhere)
- Worker statistics and observability
- Thread-safe concurrent operations

[0.1.0]: https://github.com/CufeHaco/solid-queue-jruby/releases/tag/v0.1.0
