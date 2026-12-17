# Debug helper: run only build.py from the short path and log python's exit code.
# cmd /c merges stderr into stdout so PowerShell 5.1 does not turn cargo's stderr warnings into
# terminating errors (that killed the build silently when output was redirected to a log).
. C:\jkr\scripts\env.ps1
$ErrorActionPreference = 'Continue'
Set-Location C:\jkr\vendor\rustdesk
$env:PYTHONUNBUFFERED = '1'
cmd /c "python -u build.py --flutter --hwcodec --skip-portable-pack 2>&1"
"PYTHON EXIT $LASTEXITCODE"
