# Advanced usage

## Run modes

```bash
/bin/bash macos_health_check.sh --sample 5 --top 20
/bin/bash macos_health_check.sh --deep --export
/bin/bash macos_health_check.sh --updates --export
/bin/bash macos_health_check.sh --strict --no-color
/bin/bash storage_audit.sh
```

The report stores no information by default. Export creates a private timestamped file in `./reports` or a chosen directory. Shell redirection is another option, but set `umask 077` first. Never post full reports without redaction. Deep directory scans and catalog checks can be slow. Keep optional checks separate when diagnosing CPU spikes, since the diagnostics themselves consume resources.

## FastScripts / Script Editor launcher

Open `launchers/Run Health Check.applescript` in Script Editor, compile and save as `Run Health Check.scpt`. It asks you to choose the repository's root script, opens Terminal, invokes `/bin/bash` and exports to `~/Documents/macOS Health Reports`.

For a fixed location, replace the choose-file `try` block with:

```applescript
set scriptPath to "/absolute/path/to/macOS-Script-Bash-health_check/macos_health_check.sh"
```

The remainder handles quoting and checking readability. Do not point at an archived script. Alternatively:

```bash
osacompile -o "$HOME/Documents/Run Health Check.scpt" 'launchers/Run Health Check.applescript'
```

Allow Terminal automation in System Settings if prompted. No executable permission change is necessary when invoking Bash directly. The `.scpt` binary must be compiled on macOS; source is provided here.

## Automation

Use absolute script and report directory paths. Example cron entry (local time, weekly; configure yourself with `crontab -e`):

```cron
0 9 * * 1 /bin/bash /absolute/path/to/macos_health_check.sh --report-dir /absolute/path/to/private-reports >/dev/null
```

Cron jobs may have restricted privacy permissions and will not necessarily run while the Mac is asleep. Avoid `--updates` and `--deep` in frequent automation. Use `--strict` for monitoring; read the documented exit codes. No monitoring server, automatic remediation, or report upload is configured.
