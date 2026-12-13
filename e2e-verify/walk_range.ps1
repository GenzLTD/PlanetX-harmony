param(
    [string]$Path = "$env:TEMP\picker_tree.json",
    [int]$YMin = 1950,
    [int]$YMax = 2832
)
$raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
$root = $raw | ConvertFrom-Json
function Walk($node) {
    $a = $node.attributes
    if ($a -and $a.bounds -match '^\[(\d+),(\d+)\]') {
        $y = [int]$Matches[2]
        if ($y -ge $YMin -and $y -le $YMax) {
            $label = if ($a.originalText) { $a.originalText } elseif ($a.id) { "id=$($a.id)" } else { $a.type }
            "{0}  bounds={1}  clickable={2}  checked={3}  selected={4}" -f $label, $a.bounds, $a.clickable, $a.checked, $a.selected
        }
    }
    if ($node.children) {
        foreach ($c in $node.children) { Walk $c }
    }
}
Walk $root
