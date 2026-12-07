# Migrating the existing repository

This package is a proposed replacement tree, not a Git clone or a committed branch. The public repository and five local scripts were reviewed. Original uploaded scripts are preserved byte-for-byte in `legacy/CleanUp-scripts/`; the root legacy version remains in Git history. No remote changes were performed.

1. Commit or back up local changes, including untracked files. Confirm `git status` and `git remote -v`.
2. Create a branch from your current local `main`: `git switch -c feat/health-check-v2`.
3. Extract this package outside the repository. Preview a copy with `rsync -avn /path/to/extracted/macOS-Script-Bash-health_check/ ./` from the existing root. Review all changes. Preserve any local documentation/history not represented here.
4. If acceptable, copy with `rsync -av /path/to/extracted/macOS-Script-Bash-health_check/ ./` (no `--delete`). The old `CleanUp-scripts/` directory will remain; compare against `legacy/CleanUp-scripts/` and move/remove duplicates manually only after backup. Keep user-specific files out of Git.
5. Review `git diff` and `git status --short`. Make sure the MIT notice and existing changelog history are retained. Test using the release checklist. Review GitHub workflow before pushing.
6. Stage the intended changes, commit, push your feature branch and open a pull request. Do not replace main until live tests pass.

## Replaced or consolidated features

| Previous file | New destination |
|---|---|
| root `macos_health_check.sh` and `CleanUp-scripts/macos_health_check_.sh` | Main report, accurate interval sample, contextual severity |
| `CleanUp-scripts/macos_health_check.sh` | Ownership and storage observations |
| `CleanUp-scripts/health_check.sh` | Network, power, hardware, export |
| `CleanUp-scripts/health_check_.sh` | CPU time, age, idle-looking RSS, rankings |
| `CleanUp-scripts/interactive_cleanup.sh` | Read-only `storage_audit.sh`; destructive original archived |

Deliberate removals: mixed CPU+RAM score, fabricated Spotlight ETA, automatic health conclusions from daemon CPU, broad file deletion, fake healthy fallback values. JSON export, historical comparisons, precise app-bundle grouping, detailed process footprint, active network performance tests and temperature readings are deferred. The current version is a release candidate, not a claim of tested compatibility with every macOS version.
