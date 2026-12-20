param([string]$Source = (Join-Path $PSScriptRoot '../../anchor-godot'))
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$expected = (Get-Content (Join-Path $root 'plugin-rev') -Raw).Trim()
if ((git -C $Source rev-parse HEAD) -ne $expected) { throw "Expected anchor-godot $expected" }
if ((git -C "$Source/../anchor-rust" rev-parse HEAD) -ne (Get-Content "$Source/native/runtime-rev" -Raw).Trim()) {
    throw 'Check out the matching anchor-rust revision.'
}
$files = @(git -C $Source ls-files -- 'addons/anchor/*.gd' 'addons/anchor/*.gdextension')
if (!$files.Count) { throw 'No player scripts found.' }
$installed = @(Get-ChildItem "$root/addons/anchor" -File -Recurse -Include '*.gd','*.gdextension' | ForEach-Object {
    $_.FullName.Substring($root.Length + 1).Replace('\','/')
})
if (Compare-Object $files $installed -CaseSensitive) { throw 'Player file list differs from the pinned version.' }
foreach ($file in $files + 'LICENSE') {
    $dest = if ($file -eq 'LICENSE') { 'addons/anchor/LICENSE' } else { $file }
    if ((Get-Content "$Source/$file" -Raw).Replace("`r`n","`n") -cne (Get-Content "$root/$dest" -Raw).Replace("`r`n","`n")) {
        throw "Player differs: $file"
    }
}
Write-Output "Matched $expected"
