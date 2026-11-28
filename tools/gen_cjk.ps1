# Generates crates/victory-gpu/src/host/cjk_table.rs from the Chinese text in menu.rs.
#
# The settings menu draws its characters from hand-made dot pictures (font.rs): 5x7 for
# ASCII, 16x16 for Chinese. This script renders every non-ASCII character that appears in
# menu.rs with SimHei at 46 px, fits the ink box into 15 of the 16 cells (fixed 15/44 scale,
# centred), and writes one `'\u{XXXX}' => [16 u16 rows]` line per character.
#
# Run after editing menu.rs (the character set follows the text):
#   pwsh -File tools/gen_cjk.ps1
# or, on Windows PowerShell 5.1:
#   powershell -ExecutionPolicy Bypass -File tools\gen_cjk.ps1
#
# Requirements: Windows with a SimHei font, .NET System.Drawing. Nothing else.
Add-Type -AssemblyName System.Drawing

$repo = Split-Path $PSScriptRoot -Parent
$menuPath = Join-Path $repo 'crates\victory-gpu\src\host\menu.rs'
$outPath = Join-Path $repo 'crates\victory-gpu\src\host\cjk_table.rs'

$src = [System.IO.File]::ReadAllText($menuPath)
$chars = [regex]::Matches($src, '[^\x00-\x7F]') | ForEach-Object { $_.Value } | Sort-Object -Unique
Write-Output ("chars: " + $chars.Count)

$font = New-Object System.Drawing.Font('SimHei', 46, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$sf = New-Object System.Drawing.StringFormat
$sf.Alignment = [System.Drawing.StringAlignment]::Center
$sf.LineAlignment = [System.Drawing.StringAlignment]::Center

function Picture16([string]$ch) {
    $bmp = New-Object System.Drawing.Bitmap 64, 64
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::White)
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
    $g.DrawString($ch, $script:font, [System.Drawing.Brushes]::Black, (New-Object System.Drawing.RectangleF 0, 0, 64, 64), $script:sf)
    $g.Dispose()
    $px = New-Object 'int[,]' 64, 64
    $minx = 64; $miny = 64; $maxx = -1; $maxy = -1
    for ($y = 0; $y -lt 64; $y++) {
        for ($x = 0; $x -lt 64; $x++) {
            $c = $bmp.GetPixel($x, $y)
            if ($c.R -lt 140) {
                $px[$x, $y] = 1
                if ($x -lt $minx) { $minx = $x }
                if ($y -lt $miny) { $miny = $y }
                if ($x -gt $maxx) { $maxx = $x }
                if ($y -gt $maxy) { $maxy = $y }
            }
        }
    }
    $bmp.Dispose()
    $out = New-Object 'uint16[]' 16
    if ($maxx -lt 0) {
        # Blank: the table's own box, so nothing disappears silently.
        for ($r = 1; $r -lt 15; $r++) {
            if ($r -eq 1 -or $r -eq 14) { $out[$r] = 0xfffe } else { $out[$r] = 0x8002 }
        }
        return , $out
    }
    $w = $maxx - $minx + 1
    $h = $maxy - $miny + 1
    # Fixed scale first (keeps punctuation, commas and colons small instead of stretched to
    # the full box); only a character wider than the box falls back to fitting it.
    $scale = 15.0 / 44.0
    if ($w * $scale -gt 15 -or $h * $scale -gt 15) { $scale = 15.0 / [Math]::Max($w, $h) }
    $ow = [int][Math]::Round($w * $scale); if ($ow -lt 1) { $ow = 1 }
    $oh = [int][Math]::Round($h * $scale); if ($oh -lt 1) { $oh = 1 }
    $ox = [int][Math]::Floor((16 - $ow) / 2); $oy = [int][Math]::Floor((16 - $oh) / 2)
    for ($ty = 0; $ty -lt $oh; $ty++) {
        $val = [uint16]0
        for ($tx = 0; $tx -lt $ow; $tx++) {
            $fx = $minx + [int][Math]::Floor(($tx + 0.5) * $w / $ow)
            $fy = $miny + [int][Math]::Floor(($ty + 0.5) * $h / $oh)
            if ($fx -lt 0) { $fx = 0 }
            if ($fy -lt 0) { $fy = 0 }
            if ($px[$fx, $fy] -eq 1) { $val = $val -bor ([uint16](1 -shl (15 - ($ox + $tx)))) }
        }
        $out[$oy + $ty] = $val
    }
    return , $out
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.Append("// 16x16 dot pictures of the menu's Chinese characters. Generated from SimHei at 46 px,`n")
[void]$sb.Append("// ink box fitted to 15 of 16 cells, centred. Use font::glyph16, not this table directly.`n`n")
[void]$sb.Append("pub(super) fn cjk(c: char) -> Option<[u16; 16]> {`n")
[void]$sb.Append("    Some(match c {`n")
foreach ($ch in $chars) {
    if ($ch -eq "`r" -or $ch -eq "`n") { continue }
    $p = Picture16([string]$ch)
    $code = '{0:x4}' -f ([int][char]$ch)
    $vals = ($p | ForEach-Object { '0x{0:x4}' -f $_ }) -join ', '
    [void]$sb.Append("        '\u{$code}' => [$vals],`n")
}
[void]$sb.Append("        _ => return None,`n")
[void]$sb.Append("    })`n")
[void]$sb.Append("}`n")
[System.IO.File]::WriteAllText($outPath, $sb.ToString())
Write-Output ("written: " + $outPath)
