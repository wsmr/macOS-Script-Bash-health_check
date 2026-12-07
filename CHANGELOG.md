# Changelog

## [2.0.0-rc.1] — Proposed release candidate

### Added
- Two-sample CPU utilization; dynamic VM page size; kernel memory pressure; swap.
- CPU/RSS/CPU-time/elapsed-age rankings, executable counts, UID categories.
- Optional APFS/SMART/I/O, battery hardware, security, TCP listeners, storage audit and diagnostic filename checks.
- Time Machine state from `tmutil status`; explicit opt-in software catalog query.
- Complete private text export, CLI options, strict exit statuses, launcher, fixtures, and platform CI.

### Changed
- Read-only default, explicit unknown checks, measured findings and documented heuristics.
- Preserved root entry point and MIT attribution.
- Archived five original local scripts and separated inventory from destructive cleanup.

### Removed
- Unused CPU sample, mixed CPU/RAM score, unmeasured Spotlight completion estimates, daemon-instability claims, fixed page size, false healthy fallbacks, routine sudo/deletion advice.

### Validation
- Parser/CLI fixtures and synthetic report scenarios passed in the authoring environment. macOS runtime/CI and AppleScript compilation pending.

## [1.0.0] — 2025-08-24

Original release: load context, Spotlight and daemon monitoring, memory and CPU reporting, system activity and color-coded recommendations. Original project documentation recorded macOS 15.6.1 testing. This entry summarizes the original changelog; the complete historical wording remains in the existing repository's Git history. Preserve it when merging if desired.

## [Unreleased]

Potential future work: JSON output, report history, application-bundle grouping, process footprint, connectivity/latency checks, temperature measurements where supported, configurable thresholds, monitoring integrations and additional compatibility testing.
