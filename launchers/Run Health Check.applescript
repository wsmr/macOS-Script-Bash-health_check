-- Select the root macos_health_check.sh once per run; no chmod or sudo needed.
-- Compile with Script Editor or osacompile. Use with FastScripts if desired.
try
    set selectedFile to choose file with prompt "Choose the repository's macos_health_check.sh"
    set scriptPath to POSIX path of selectedFile
on error number -128
    return
end try
set quotedPath to quoted form of scriptPath
try
    do shell script "/usr/bin/test -f " & quotedPath & " && /usr/bin/test -r " & quotedPath
on error
    display alert "Health check file is not readable" message scriptPath as critical
    return
end try
set reportDirectory to (POSIX path of (path to home folder)) & "Documents/macOS Health Reports"
tell application "Terminal"
    activate
    do script "/bin/bash " & quotedPath & " --export --report-dir " & quoted form of reportDirectory
end tell
