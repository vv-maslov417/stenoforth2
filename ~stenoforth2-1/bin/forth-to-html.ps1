param(
    [Parameter(Mandatory = $true)][string]$Path,
    [string]$Html,
    [string]$Png,
    [int]$FontSize = 14
)

$ErrorActionPreference = 'Stop'

# --- грамматика и цвета берутся из установленного расширения и настроек VS Code ---
$extRoot = Join-Path $env:USERPROFILE '.vscode\extensions'
$extDir = Get-ChildItem -LiteralPath $extRoot -Directory -Filter 'local.stenoforth-highlight-*' |
    Sort-Object Name -Descending | Select-Object -First 1
if (-not $extDir) { throw 'расширение local.stenoforth-highlight не найдено' }
$grammarPath = Join-Path $extDir.FullName 'syntaxes\forth.tmLanguage.json'
$g = Get-Content -LiteralPath $grammarPath -Raw | ConvertFrom-Json

$settingsPath = Join-Path $env:APPDATA 'Code\User\settings.json'
$colors = @{}
$bg = '#1e1e1e'; $fg = '#d4d4d4'
if (Test-Path $settingsPath) {
    $st = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
    if ($st.'editor.tokenColorCustomizations'.textMateRules) {
        foreach ($r in $st.'editor.tokenColorCustomizations'.textMateRules) {
            if ($r.settings.foreground) { $colors[$r.scope] = $r.settings.foreground }
        }
    }
    if ($st.'workbench.colorCustomizations'.'editor.background') { $bg = $st.'workbench.colorCustomizations'.'editor.background' }
}
$colorOf = @{
    'comment'                        = $(if ($colors['comment']) { $colors['comment'] } else { $fg })
    'string'                         = $(if ($colors['string']) { $colors['string'] } else { '#CE9178' })
    'entity.name.function.forth'     = $(if ($colors['entity.name.function.forth']) { $colors['entity.name.function.forth'] } else { '#DCDCAA' })
    'keyword.control.marker.forth'   = $(if ($colors['keyword.control.marker.forth']) { $colors['keyword.control.marker.forth'] } else { '#FF8A80' })
    'keyword.control.define.forth'   = $(if ($colors['keyword.control.define.forth']) { $colors['keyword.control.define.forth'] } else { '#569CD6' })
    'keyword.control.forth'          = $(if ($colors['keyword.control.forth']) { $colors['keyword.control.forth'] } else { '#C586C0' })
    'keyword.control.module.forth'   = $(if ($colors['keyword.control.module.forth']) { $colors['keyword.control.module.forth'] } else { '#4EC9B0' })
    'keyword.operator.scope.forth'   = $(if ($colors['keyword.operator.scope.forth']) { $colors['keyword.operator.scope.forth'] } else { '#4EC9B0' })
    'keyword.operator.forth'         = $(if ($colors['keyword.operator.forth']) { $colors['keyword.operator.forth'] } else { '#D7BA7D' })
    'variable.other.stenoforth.forth' = $(if ($colors['variable.other.stenoforth.forth']) { $colors['variable.other.stenoforth.forth'] } else { '#9CDCFE' })
    'constant.numeric.forth'         = $(if ($colors['constant.numeric.forth']) { $colors['constant.numeric.forth'] } else { '#8FB578' })
    'constant.numeric.hex.forth'     = $(if ($colors['constant.numeric.hex.forth']) { $colors['constant.numeric.hex.forth'] } else { '#8FB578' })
}

# --- текст ---
$full = [System.IO.Path]::GetFullPath($Path)
$text = [System.IO.File]::ReadAllText($full, [System.Text.Encoding]::UTF8)
$text = $text.TrimStart([char]0xFEFF)

$spans = New-Object 'System.Collections.Generic.List[object]'
function Add-Span([int]$start, [int]$len, [string]$color) {
    if ($len -le 0) { return }
    foreach ($s in $spans) {
        if ($start -lt ($s.Start + $s.Length) -and ($start + $len) -gt $s.Start) { return }
    }
    $spans.Add([pscustomobject]@{ Start = $start; Length = $len; Color = $color })
}

function Take-Group([string]$repoKey, [string]$color) {
    $p = $g.repository.$repoKey.patterns[0]
    if (-not $p) { return }
    foreach ($m in [regex]::Matches($text, $p.match)) {
        if ($p.beginCaptures.'2') {
            $grp = $m.Groups[2]
            if ($grp.Success) { Add-Span $grp.Index $grp.Length $colorOf['entity.name.function.forth'] }
            continue
        }
        $grp = $m.Groups[1]
        if ($grp.Success) { Add-Span $grp.Index $grp.Length $color }
        else { Add-Span $m.Index $m.Length $color }
    }
}

# комментарии
foreach ($m in [regex]::Matches($text, '(?<=^|\s)\\[^\n]*')) { Add-Span $m.Index $m.Length $colorOf['comment'] }
foreach ($m in [regex]::Matches($text, '(?<=^|\s)\([^)\n]*\)')) { Add-Span $m.Index $m.Length $colorOf['comment'] }
# строки
foreach ($m in [regex]::Matches($text, '(?i)(?<=^|\s)(?:\."|s"|c"|abort")[^\n"]*"')) {
    Add-Span $m.Index $m.Length $colorOf['string']
}
# определения: : имя
foreach ($m in [regex]::Matches($text, '(?<=^|\s):\s+(\S+)')) {
    $grp = $m.Groups[1]
    Add-Span $grp.Index $grp.Length $colorOf['entity.name.function.forth']
}
# группы слов
Take-Group 'module' $colorOf['keyword.control.module.forth']
Take-Group 'define' $colorOf['keyword.control.define.forth']
Take-Group 'control' $colorOf['keyword.control.forth']
Take-Group 'marker' $colorOf['keyword.control.marker.forth']
Take-Group 'operator' $colorOf['keyword.operator.forth']
Take-Group 'static-vars' $colorOf['variable.other.stenoforth.forth']
Take-Group 'hex' $colorOf['constant.numeric.hex.forth']
Take-Group 'number' $colorOf['constant.numeric.forth']

# --- html ---
$sorted = $spans | Sort-Object Start
$sb = New-Object System.Text.StringBuilder
$pos = 0
foreach ($s in $sorted) {
    if ($s.Start -gt $pos) { [void]$sb.Append([System.Net.WebUtility]::HtmlEncode($text.Substring($pos, $s.Start - $pos))) }
    $piece = [System.Net.WebUtility]::HtmlEncode($text.Substring($s.Start, $s.Length))
    [void]$sb.Append('<span style="color:' + $s.Color + '">' + $piece + '</span>')
    $pos = $s.Start + $s.Length
}
if ($pos -lt $text.Length) { [void]$sb.Append([System.Net.WebUtility]::HtmlEncode($text.Substring($pos))) }

if (-not $Html) { $Html = [System.IO.Path]::ChangeExtension($full, '.html') }
$htmlDoc = @"
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>$([System.IO.Path]::GetFileName($full))</title></head>
<body style="margin:0;padding:0;background:$bg;">
<pre style="margin:0;padding:16px;background:$bg;color:$fg;font-family:Consolas,'Cascadia Mono',monospace;font-size:${FontSize}px;line-height:1.35;">$($sb.ToString())</pre>
</body></html>
"@
[System.IO.File]::WriteAllText($Html, $htmlDoc, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("html: " + $Html)

if ($Png) {
    $lines = ($text -split "`n").Count
    $maxLen = ($text -split "`n" | Measure-Object -Property Length -Maximum).Maximum
    $width = [int]([Math]::Max(480, $maxLen * $FontSize * 0.62 + 48))
    $height = [int]($lines * $FontSize * 1.35 + 48)
    $edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
    if (-not (Test-Path -LiteralPath $edge)) { $edge = 'C:\Program Files\Microsoft\Edge\Application\msedge.exe' }
    $uri = ([System.Uri]([System.IO.Path]::GetFullPath($Html))).AbsoluteUri
    $pngFull = [System.IO.Path]::GetFullPath($Png)
    $cmdArgs = '--headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 ' +
               '--screenshot="' + $pngFull + '" --window-size=' + $width + ',' + $height + ' "' + $uri + '"'
    cmd /c ('"' + $edge + '" ' + $cmdArgs + ' 2>&1') | Out-Null
    Start-Sleep -Milliseconds 400
    if (Test-Path -LiteralPath $Png) { Write-Output ("png:  " + (Get-Item -LiteralPath $Png).FullName) }
    else { Write-Output 'png не создан' }
}
