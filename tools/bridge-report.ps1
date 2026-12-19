# Regenerate the inventory section without overwriting the visual review.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$styles=@{}
$issues=@{}
$docs=Join-Path $root 'docs'
foreach($line in Get-Content "$docs/bridges/baked.tsv"){
    $r=$line -split "`t"
    $styles[$r[0]]=$r[5]
}
foreach($line in Get-Content "$docs/bridges/suspects.tsv"){
    $r=$line -split "`t"
    if($r.Count -gt 2){$issues[$r[1]]+=@($r[0])}
}
$rows=Import-Csv "$docs/bridges/bridges.tsv" -Delimiter "`t"
$report=@(
    '# Bridge and landmark inventory'
    ''
    'This table uses the original survey. Warnings are screening results, not proof that a vehicle hits an obstacle. Heights and clearances are in metres. An empty clearance means no measurement. A crossing can have multiple road, footway and railway records.'
    ''
    '| Way | Tile | Crossing | Model | Original minimum clearance | Original grade | What still needs checking |'
    '|---|---|---|---|---|---|---|'
    foreach($row in $rows){
        $id=$row.id
        $model=if($styles.ContainsKey($id)){$styles[$id]}else{'Base or bespoke'}
        $label=("$($row.kind) $($row.name) $($row.ref)").Trim().Replace('|','/')
        $note=if($issues[$id]){($issues[$id]|Sort-Object -Unique) -join ', '}else{'No individual photo comparison'}
        if($id -in '10349','10350','10356','10408'){$note+=' / See river support test'}
        if($id -in '918','1415'){$note+=' / See New Road correction'}
        "| $id | $($row.tile) | $label | $model | $($row.minClr) | $($row.maxGrade) | $note |"
    }
    ''
    '## Landmark placements'
    ''
    'Names are derived from the tile registry calls. Composite sites can contain several models. Named views have a camera in the comparison manifest. Remaining entries lack a separate verified view.'
    ''
    '| Area | Tile | Subject | View |'
    '|---|---|---|---|'
    foreach($file in Get-ChildItem "$root/scripts/lm_*.gd" -Exclude lm_bridges.gd){
        $area=$file.BaseName.Substring(3)
        $tile=''
        $inside=$false
        foreach($line in Get-Content -Encoding UTF8 $file.FullName){
            if($line -match '^static func build'){ $inside=$true;continue }
            if(!$inside){continue}
            if($line -match '^\s*return out'){break}
            if($line -match '^\s*"(-?\d+_-?\d+)"'){$tile=$Matches[1]}
            if($line -notmatch 'out\.append\(|out = \['){continue}
            foreach($match in [regex]::Matches($line,'\b_([a-z0-9_]+)\((?:"([^"]+)")?')){
                $name=if($match.Groups[2].Success){$match.Groups[2].Value}else{$match.Groups[1].Value.Replace('_',' ')}
                $view=switch -Regex ($name){
                    'old bridge|rail bridge' {'rochester'}
                    'upnor castle' {'upnor'}
                    'municipal' {'municipal'}
                    '^library$' {'library'}
                    'Victory Pier' {'pier'}
                    default {'Not individually checked'}
                }
                "| $area | $tile | $name | $view |"
            }
        }
    }
)
[IO.File]::WriteAllLines("$docs/bridges/INVENTORY.md",[string[]]$report,[Text.UTF8Encoding]::new($false))
"Survey ways $($rows.Count), baked models $($styles.Count), ways flagged $($issues.Count)"

