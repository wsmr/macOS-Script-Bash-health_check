# Release candidate acceptance checklist

## Automated

- [ ] Bash 3.2 syntax checks on macOS.
- [ ] Parser tests: Intel/ARM page size, invalid data, zero values, CPU sampling, disk parsing, time conversion, backup/update state.
- [ ] Report fixtures: normal, Spotlight activity, overload, incomplete measurements.
- [ ] GitHub Actions on macOS 15/26 ARM and Intel (VMs); Linux parser fixtures.
- [ ] Inspect shellcheck output if installed; not a substitute for runtime tests.
- [ ] Compile AppleScript on a Mac.

## Physical Mac (Apple M2 first)

- [ ] Run `./macos_health_check.sh --sample 5 --top 10` in Terminal.
- [ ] Compare CPU/load with Activity Monitor and `top` under the same workload (not necessarily exact equality, because sampling times differ).
- [ ] Compare physical RAM and page size with `sysctl hw.memsize` and `vm_stat`.
- [ ] Check pressure level, swap and APFS capacity independently.
- [ ] Compare historical CPU and process age with `ps`; full command names with spaces remain intact.
- [ ] Test normal and active Time Machine/Spotlight states without forcing either.
- [ ] Run deep mode; inspect unsupported SMART, battery, thermal or permission-restricted data.
- [ ] Run `--updates` separately; compare result to System Settings.
- [ ] Export into a directory with spaces; compare report to stdout and check mode 600.
- [ ] Test the launcher from Script Editor/FastScripts.
- [ ] Confirm no deletion, process termination or configuration changes occur.
- [ ] Review output on an Intel Mac if available.
- [ ] Redact examples and confirm no actual sensitive report is committed.

Only tag `v2.0.0` once the supported configurations pass. Until then use `v2.0.0-rc.1`. CI fixture tests simulate commands; GitHub-hosted macOS VMs cannot validate all physical hardware behavior. Do not claim support for older releases until tested.
