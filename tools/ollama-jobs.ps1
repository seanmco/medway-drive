param(
    [ValidateSet("descriptions", "shops")][string]$Job = "descriptions",
    [string]$Model = "qwen3.6:35b-a3b",
    [int]$Batch = 12,
    [int]$Limit = 0          # 0 = everything; a small number for a trial run
)
# Runs the bulk text side jobs on the local Ollama model, unattended and resumable.
# It talks only to Ollama on this machine (http://localhost:11434) and writes only to side-jobs/out/.
# Each request is a small batch with a strict JSON answer, so a bad answer costs one batch, not the run.
#   descriptions: one or two sentences for each landmark, station, hospital and shopping centre
#   shops:        sign name and category for each shop and food place
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$out = "$root\side-jobs\out"
New-Item -ItemType Directory -Force $out | Out-Null
$places = Get-Content "$root\data\places.json" -Raw | ConvertFrom-Json

if ($Job -eq "descriptions") {
    $kinds = "landmark", "shopping", "station", "hospital"
    $file = "$out\place-descriptions.json"
    $system = 'You write the info line for a sat nav in a driving game set in the Medway towns, Kent, England (Rochester, Strood, Chatham, Gillingham, Rainham, Hoo Peninsula). For each place name given, write one or two plain sentences (at most 200 characters, British English) saying what the place is. Only state what you are sure is true of the real place. If you do not recognise the place, give an empty string. Never invent dates, people, opening hours or phone numbers. Answer with one JSON object mapping each given name, exactly as written, to its text.'
} else {
    $kinds = "shop", "food"
    $file = "$out\shop-names.json"
    $system = 'You tidy shop names for shop signs in a driving game set in Medway, Kent. For each name given, answer with the name as it should appear on the sign (fix capitals and obvious typos, keep the business''s own spelling) and one category from: takeaway, cafe, restaurant, pub, supermarket, convenience, clothes, phones, hair_beauty, charity, bank, pharmacy, hardware, car, other. Answer with one JSON object mapping each given name, exactly as written, to an object {"sign": "...", "category": "..."}.'
}

$names = @($places | Where-Object { $kinds -contains $_[1] } | ForEach-Object { [string]$_[0] } | Sort-Object -Unique)
$done = @{}
if (Test-Path $file) { (Get-Content $file -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $done[$_.Name] = $_.Value } }
$todo = @($names | Where-Object { -not $done.ContainsKey($_) })
if ($Limit -gt 0) { $todo = @($todo | Select-Object -First $Limit) }
"$Job`: $($names.Count) names, $($done.Count) done, $($todo.Count) to do with $Model"

for ($i = 0; $i -lt $todo.Count; $i += $Batch) {
    $chunk = @($todo[$i..([Math]::Min($i + $Batch, $todo.Count) - 1)])
    $body = @{
        model = $Model; stream = $false; format = "json"; think = $false
        options = @{ temperature = 0.2; num_ctx = 4096 }
        system = $system
        prompt = "Places:`n" + (($chunk | ForEach-Object { "- $_" }) -join "`n")
    } | ConvertTo-Json -Depth 5
    try {
        $r = Invoke-RestMethod "http://localhost:11434/api/generate" -Method Post -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 600
        $ans = $r.response | ConvertFrom-Json
        $got = 0
        foreach ($n in $chunk) {
            $p = $ans.PSObject.Properties[$n]
            if ($null -ne $p) { $done[$n] = $p.Value; $got++ }   # names the model changed or left out are retried next run
        }
        # save after every batch so a stop loses nothing
        $ordered = [ordered]@{}
        foreach ($k in ($done.Keys | Sort-Object)) { $ordered[$k] = $done[$k] }
        [IO.File]::WriteAllText($file, ($ordered | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding $false))
        "{0}/{1}  batch ok ({2} of {3} kept, {4:N0} s)" -f ([Math]::Min($i + $Batch, $todo.Count)), $todo.Count, $got, $chunk.Count, ($r.total_duration / 1e9)
    } catch {
        "batch at $i failed: $($_.Exception.Message)"
    }
}
"saved $file ($($done.Count) entries)"
