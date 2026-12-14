# Opens Claude sessions as tabs in one named Windows Terminal window ("claude"). Dot-source after common.ps1.

function ConvertTo-WtArg([string]$s) { '"' + ($s -replace '"', '\"') + '"' }

# Tab commands are passed encoded: with plain -Command the inner quotes are lost on the way through wt.exe, so
# --remote-control "Two Words" arrived unquoted and "Words" was sent to the conversation as a prompt.
function ConvertTo-EncodedCommand([string]$s) { [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($s)) }

# $Specs: objects with Title, Cwd, Command (what to run inside the tab). Adds a Dispatcher tab first if -WithDispatcher.
function Open-ClaudeTabs($Specs, [switch]$WithDispatcher) {
    $parts = @()
    if ($WithDispatcher) {
        $d = Join-Path $PSScriptRoot 'dispatch.ps1'
        $parts += "new-tab --title Dispatcher -d $(ConvertTo-WtArg $env:USERPROFILE) powershell -NoExit -ExecutionPolicy Bypass -File $(ConvertTo-WtArg $d)"
    }
    foreach ($s in $Specs) {
        $parts += "new-tab --title $(ConvertTo-WtArg $s.Title) -d $(ConvertTo-WtArg $s.Cwd) powershell -NoExit -EncodedCommand $(ConvertTo-EncodedCommand $s.Command)"
    }
    if (-not $parts) { return }
    Start-Process wt.exe -ArgumentList ('-w claude ' + ($parts -join ' ; '))
}

# Extra arguments added to every claude command we launch. Default: Remote Control, named after the folder.
# Override with {"claudeArgs": "..."} in config.json next to these scripts ("{name}" = folder name; "" = none).
function Get-ClaudeArgs([string]$Name) {
    $extra = '--remote-control "{name}"'
    $cfg = Join-Path $script:Root 'config.json'
    if (Test-Path -LiteralPath $cfg) {
        try { $c = Get-Content -LiteralPath $cfg -Raw | ConvertFrom-Json; if ($null -ne $c.claudeArgs) { $extra = [string]$c.claudeArgs } } catch {}
    }
    $safe = ($Name -replace '["`$%;\r\n]', '').Trim()   # ';' would split the Windows Terminal command line
    if ($safe.Length -gt 60) { $safe = $safe.Substring(0, 60).Trim() }
    ($extra -replace '\{name\}', $safe).Trim()
}

# $Title (the conversation's name) is used for the Remote Control name and tab title when known, else the folder name.
function New-ResumeSpec([string]$SessionId, [string]$Cwd, [string]$Title) {
    $label = if ($Title) { $Title } else { Split-Path $Cwd -Leaf }
    $label = $label -replace ';', ','
    [pscustomobject]@{ Title = $label; Cwd = $Cwd; Command = ("claude --resume $SessionId " + (Get-ClaudeArgs $label)).Trim() }
}
function New-FreshSpec([string]$Cwd) {
    [pscustomobject]@{ Title = (Split-Path $Cwd -Leaf); Cwd = $Cwd; Command = ('claude ' + (Get-ClaudeArgs (Split-Path $Cwd -Leaf))).Trim() }
}
