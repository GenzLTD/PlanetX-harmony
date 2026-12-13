param([string]$Path = "$env:TEMP\picker_tree.json")
$raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
$root = $raw | ConvertFrom-Json
function Walk($node) {
    $a = $node.attributes
    if ($a -and $a.originalText) {
        "{0}  bounds={1}  clickable={2}  selected={3}  type={4}" -f $a.originalText, $a.bounds, $a.clickable, $a.selected, $a.type
    }
    if ($node.children) {
        foreach ($c in $node.children) { Walk $c }
    }
}
Walk $root
