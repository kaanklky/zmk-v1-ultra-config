$ErrorActionPreference = 'Stop'

$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script from PowerShell started as administrator.'
}

$compiler = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Keyboard Layout Creator 1.4\bin\i386\kbdutool.exe'
if (-not (Test-Path $compiler)) {
    throw "Microsoft Keyboard Layout Creator 1.4 is not installed: $compiler"
}

$source = Join-Path $PSScriptRoot 'usturk.klc'
$work = Join-Path $env:TEMP ('usturk-' + [guid]::NewGuid())
$targets = @(
    @{ Flag = '-m'; Folder = Join-Path $env:SystemRoot 'System32' },
    @{ Flag = '-o'; Folder = Join-Path $env:SystemRoot 'SysWOW64' }
)

try {
    foreach ($target in $targets) {
        $build = Join-Path $work $target.Flag.TrimStart('-')
        New-Item -ItemType Directory -Path $build | Out-Null
        Copy-Item $source (Join-Path $build 'usturk.klc')
        Push-Location $build
        try {
            & $compiler -u -w $target.Flag usturk.klc | Out-Host
        } finally {
            Pop-Location
        }
        $dll = Join-Path $build 'usturk.dll'
        if (-not (Test-Path $dll)) {
            throw "The compiler produced no DLL for $($target.Flag)."
        }
        Copy-Item $dll (Join-Path $target.Folder 'usturk.dll') -Force
    }
} finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}

$key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layouts\a0000409'
New-Item -Path $key -Force | Out-Null
New-ItemProperty -Path $key -Name 'Layout File' -Value 'usturk.dll' -PropertyType String -Force | Out-Null
New-ItemProperty -Path $key -Name 'Layout Text' -Value 'US with Turkish letters' -PropertyType String -Force | Out-Null
New-ItemProperty -Path $key -Name 'Layout Id' -Value '00c0' -PropertyType String -Force | Out-Null

Write-Host 'Installed. Restart Windows, then select the layout.'
