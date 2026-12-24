param(
  [Parameter(Mandatory = $true)][string]$Message,
  [string]$Repo = "seanmco/medway-drive",
  [string[]]$Paths = @("scripts", "docs", "tools", "assets", "data/terrain", "README-HANDOFF.md", "project.godot", "export_presets.cfg", "update.cfg"),
  [switch]$DryRun
)
# Commits changed and new files under the given paths to main through the GitHub API (git is not installed here).
# Files are compared with the repository by git blob hash, so only real changes are uploaded.
$ErrorActionPreference = "Stop"
$gh = "C:\Program Files\GitHub CLI\gh.exe"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$head = (& $gh api "repos/$Repo/git/ref/heads/main" | ConvertFrom-Json).object.sha
$commit = & $gh api "repos/$Repo/git/commits/$head" | ConvertFrom-Json
$tree = & $gh api "repos/$Repo/git/trees/$($commit.tree.sha)?recursive=1" | ConvertFrom-Json
$remote = @{}
foreach ($e in $tree.tree) { if ($e.type -eq "blob") { $remote[$e.path] = $e.sha } }
$sha1 = [Security.Cryptography.SHA1]::Create()
$files = foreach ($p in $Paths) {
  if (Test-Path $p -PathType Container) { Get-ChildItem $p -Recurse -File } elseif (Test-Path $p) { Get-Item $p }
}
$changed = @()
foreach ($f in $files) {
  $rel = $f.FullName.Substring($root.Length + 1).Replace("\", "/")
  if ($rel -match '^tools/export_templates/') { continue }
  # generated files: caches, logs (they hold local paths), half-written imports and render previews
  if ($rel -match '(__pycache__/|\.pyc$|\.log$|\.TMP$|^tools/blender/previews/)') { continue }
  if ($rel -match '\.(uid|import)$' -and -not $remote.ContainsKey($rel) -and $rel -notmatch '^scripts/') { continue }
  $bytes = [IO.File]::ReadAllBytes($f.FullName)
  $hdr = [Text.Encoding]::ASCII.GetBytes("blob $($bytes.Length)`0")
  $hash = -join ($sha1.ComputeHash($hdr + $bytes) | ForEach-Object { $_.ToString("x2") })
  if ($remote[$rel] -ne $hash) { $changed += [pscustomobject]@{ rel = $rel; bytes = $bytes } }
}
"head $head; $($changed.Count) changed or new files:"
$changed | ForEach-Object { "  $($_.rel)  ($([math]::Round($_.bytes.Length / 1KB)) KB)" }
if ($DryRun -or $changed.Count -eq 0) { return }
$tmp = Join-Path $env:TEMP "push-source-body.json"
$utf8 = New-Object Text.UTF8Encoding $false
$entries = @()
foreach ($c in $changed) {
  [IO.File]::WriteAllText($tmp, (@{ content = [Convert]::ToBase64String($c.bytes); encoding = "base64" } | ConvertTo-Json -Compress), $utf8)
  $blob = & $gh api "repos/$Repo/git/blobs" --method POST --input $tmp | ConvertFrom-Json
  $entries += @{ path = $c.rel; mode = "100644"; type = "blob"; sha = $blob.sha }
}
# the tree is built 150 entries at a time (GitHub times out on very large trees), each on top of the last
$treeSha = $commit.tree.sha
for ($i = 0; $i -lt $entries.Count; $i += 150) {
  $chunk = @($entries[$i..([math]::Min($i + 149, $entries.Count - 1))])
  [IO.File]::WriteAllText($tmp, (@{ base_tree = $treeSha; tree = $chunk } | ConvertTo-Json -Depth 5 -Compress), $utf8)
  $newTree = & $gh api "repos/$Repo/git/trees" --method POST --input $tmp | ConvertFrom-Json
  if (-not $newTree.sha) { throw "tree step at entry $i failed; nothing committed" }
  $treeSha = $newTree.sha
}
[IO.File]::WriteAllText($tmp, (@{ message = $Message; tree = $treeSha; parents = @($head) } | ConvertTo-Json -Compress), $utf8)
$newCommit = & $gh api "repos/$Repo/git/commits" --method POST --input $tmp | ConvertFrom-Json
if (-not $newCommit.sha) { throw "commit failed; main unchanged" }
[IO.File]::WriteAllText($tmp, (@{ sha = $newCommit.sha; force = $false } | ConvertTo-Json -Compress), $utf8)
& $gh api "repos/$Repo/git/refs/heads/main" --method PATCH --input $tmp | Out-Null
Remove-Item $tmp
"committed $($newCommit.sha)"
