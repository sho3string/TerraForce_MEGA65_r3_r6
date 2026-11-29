<#
Terra Force ROM installer for the MEGA65 (MiSTer2MEGA65 port)
PowerShell version for Windows. Same output as terraf_rom_installer.py.

    powershell -ExecutionPolicy Bypass -File .\terraf_rom_installer.ps1 [--version NAME] [--out FOLDER] SOURCE [SOURCE ...]

    SOURCE     MAME zip(s) or folder(s). Merged, split and non-merged sets work:
               files are matched by CRC32, wherever they are.
               Split set example:  ... --version terrafj terrafj.zip terraf.zip
    --version  terraf (default) | terrafj | terrafu | terrafua   (-Version also works)
    --out      output folder (default: terraf)                    (-Out also works)
    --list     show the supported versions

Works with Windows PowerShell 5.1 (built into Windows 10/11) and PowerShell 7.

Output (copy to /arcade/terraf on the MEGA65 SD card):
    tf_main.rom 384 KB, tf_sound.rom 64 KB, tf_text.rom 32 KB, tf_fg.rom 128 KB,
    tf_bg.rom 128 KB, tf_sprite.rom 128 KB, tf_nb1414.rom 16 KB
#>

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (-not ('TerraForceRom' -as [type])) {
    Add-Type -TypeDefinition @'
public static class TerraForceRom
{
    static uint[] table;

    public static uint Crc32(byte[] data)
    {
        if (table == null)
        {
            table = new uint[256];
            for (uint i = 0; i < 256; i++)
            {
                uint c = i;
                for (int k = 0; k < 8; k++)
                    c = ((c & 1) != 0) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
                table[i] = c;
            }
        }
        uint crc = 0xFFFFFFFFu;
        for (int i = 0; i < data.Length; i++)
            crc = table[(crc ^ data[i]) & 0xFF] ^ (crc >> 8);
        return crc ^ 0xFFFFFFFFu;
    }

    // even byte, odd byte, even byte, ...
    public static byte[] Interleave(byte[] even, byte[] odd)
    {
        byte[] o = new byte[even.Length * 2];
        for (int i = 0; i < even.Length; i++)
        {
            o[2 * i]     = even[i];
            o[2 * i + 1] = odd[i];
        }
        return o;
    }

    public static byte[] Concat(byte[] a, byte[] b)
    {
        byte[] o = new byte[a.Length + b.Length];
        System.Buffer.BlockCopy(a, 0, o, 0, a.Length);
        System.Buffer.BlockCopy(b, 0, o, a.Length, b.Length);
        return o;
    }

    // pad with 0xFF up to size
    public static byte[] PadFF(byte[] a, int size)
    {
        byte[] o = new byte[size];
        for (int i = 0; i < size; i++) o[i] = 0xFF;
        System.Buffer.BlockCopy(a, 0, o, 0, a.Length);
        return o;
    }
}
'@
}

# ---------------------------------------------------------------- arguments

$Version = 'terraf'
$Out     = 'terraf'
$Sources = @()
$ShowList = $false

function Show-Usage {
    Write-Host 'Usage: terraf_rom_installer.ps1 [--version NAME] [--out FOLDER] SOURCE [SOURCE ...]'
    Write-Host '       terraf_rom_installer.ps1 --list'
    exit 1
}

for ($i = 0; $i -lt $args.Count; $i++) {
    $a = [string]$args[$i]
    switch -Regex ($a) {
        '^(--version|-version)$' { if ($i + 1 -ge $args.Count) { Show-Usage }; $i++; $Version = [string]$args[$i]; continue }
        '^--version='            { $Version = $a.Substring(10); continue }
        '^(--out|-out)$'         { if ($i + 1 -ge $args.Count) { Show-Usage }; $i++; $Out = [string]$args[$i]; continue }
        '^--out='                { $Out = $a.Substring(6); continue }
        '^(--list|-list)$'       { $ShowList = $true; continue }
        '^(-h|--help|-help|/\?)$' { Show-Usage }
        '^-'                     { Write-Host "Unknown option: $a"; Show-Usage }
        default                  { $Sources += $a }
    }
}

# ---------------------------------------------------------------- ROM tables
# @(name, size, crc32)  -  data from MAME nichibutsu/armedf.cpp
# Sprites are NOT shared: terraf has its own pair, the Japan/US sets share another.

$TEXT = @('9.11e',  0x08000, 0xbc6f7cbc)
$FG   = @(@('5.15h', 0x10000, 0x25d23dfd), @('4.13h', 0x10000, 0xb9b0fe27))
$BG   = @(@('15.8a', 0x10000, 0x2144d8e0), @('14.6a', 0x10000, 0x744f5c9e))
$NB   = @('10.11c', 0x04000, 0xac705812)

# main: 68000 pairs in address order, each @(even/high, odd/low)
$VERSIONS = [ordered]@{
    'terraf' = @{
        Title  = 'Terra Force (Nichibutsu, 1987)'
        Main   = @( @(@('8.6e', 0x10000, 0xfd58fa06), @('3.6h', 0x10000, 0x54823a7d)),
                    @(@('7.4e', 0x10000, 0xfde8de7e), @('2.4h', 0x10000, 0xdb987414)),
                    @(@('6.3e', 0x10000, 0xa5bb8c3b), @('1.3h', 0x10000, 0xd2de6d28)) )
        Sound  = @('11.17k', 0x10000, 0x4407d475)
        Sprite = @(@('12.7d', 0x10000, 0x2d1f2ceb), @('13.9d', 0x10000, 0x1d2f92d6))
    }
    'terrafj' = @{
        Title  = 'Terra Force (Japan) (Nichibutsu Japan, 1987)'
        Main   = @( @(@('tfj-8.bin', 0x10000, 0xb11a6fa7), @('tfj-3.bin', 0x10000, 0x6c6aa7ed)),
                    @(@('tfj-7.bin', 0x10000, 0xfde8de7e), @('tfj-2.bin', 0x10000, 0xdb987414)),
                    @(@('tfj-6.bin', 0x10000, 0x4911dfbf), @('tfj-1.bin', 0x10000, 0x93063d9a)) )
        Sound  = @('11.17k', 0x10000, 0x4407d475)
        Sprite = @(@('tfj-12.7d', 0x10000, 0xd74085a1), @('tfj-13.9d', 0x10000, 0x148aa0c5))
    }
    'terrafu' = @{
        Title  = 'Terra Force (US) (Nichibutsu USA, 1987)'
        Main   = @( @(@('tf-8.6e', 0x10000, 0xfea6dd64), @('tf-3.6h', 0x10000, 0x02f9d05a)),
                    @(@('tf-7.4e', 0x10000, 0xfde8de7e), @('tf-2.4h', 0x10000, 0xdb987414)),
                    @(@('tf-6.3e', 0x08000, 0xb91e9ba3), @('tf-1.3h', 0x08000, 0xd6e22375)) )
        Sound  = @('tf-001.17k', 0x10000, 0xeb6b4138)
        Sprite = @(@('tf-003.7d', 0x10000, 0xd74085a1), @('tf-002.9d', 0x10000, 0x148aa0c5))
    }
    'terrafua' = @{
        Title  = 'Terra Force (US, alternate sound) (Nichibutsu USA, 1987)'
        Main   = @( @(@('8.6e', 0x10000, 0xfea6dd64), @('3.6h', 0x10000, 0x02f9d05a)),
                    @(@('7.4e', 0x10000, 0xfde8de7e), @('2.4h', 0x10000, 0xdb987414)),
                    @(@('6.3e', 0x10000, 0x962585bf), @('1.3h', 0x10000, 0x3f060451)) )
        Sound  = @('11.17k', 0x10000, 0xd4d60a51)
        Sprite = @(@('12.7d', 0x10000, 0xd74085a1), @('13.9d', 0x10000, 0x148aa0c5))
    }
}

function Show-Versions {
    foreach ($k in $VERSIONS.Keys) { Write-Host ('  {0,-9} {1}' -f $k, $VERSIONS[$k].Title) }
}

if ($ShowList) { Show-Versions; exit 0 }
if ($Sources.Count -eq 0) { Show-Usage }

$Version = $Version.ToLower()
if (-not $VERSIONS.Contains($Version)) {
    Write-Host "Unknown version '$Version'. Supported:"
    Show-Versions
    exit 1
}
$ver = $VERSIONS[$Version]
Write-Host "${Version}: $($ver.Title)"

# ---------------------------------------------------------------- index the sources by CRC32

$byCrc = @{}

function Add-Data([byte[]]$data) {
    if ($data.Length -eq 0 -or $data.Length -gt 131072) { return }
    $key = '{0:x8}' -f [TerraForceRom]::Crc32($data)
    if (-not $byCrc.ContainsKey($key)) { $byCrc[$key] = $data }
}

function Add-Zip([string]$path) {
    try {
        $zip = [System.IO.Compression.ZipFile]::OpenRead($path)
    } catch {
        Write-Host "Cannot read ${path}: not a valid zip file"
        exit 1
    }
    try {
        foreach ($entry in $zip.Entries) {
            if ($entry.Length -eq 0 -or $entry.Length -gt 131072) { continue }
            $stream = $entry.Open()
            $ms = New-Object System.IO.MemoryStream
            $stream.CopyTo($ms)
            $stream.Close()
            Add-Data $ms.ToArray()
        }
    } finally {
        $zip.Dispose()
    }
}

foreach ($src in $Sources) {
    $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($src)
    if (Test-Path -LiteralPath $full -PathType Container) {
        foreach ($f in Get-ChildItem -LiteralPath $full -Recurse -File) {
            if ($f.Extension -ieq '.zip') { Add-Zip $f.FullName }
            elseif ($f.Length -le 131072) { Add-Data ([System.IO.File]::ReadAllBytes($f.FullName)) }
        }
    } elseif (Test-Path -LiteralPath $full -PathType Leaf) {
        Add-Zip $full
    } else {
        Write-Host "Cannot read ${src}: not a zip file or folder"
        exit 1
    }
}

# ---------------------------------------------------------------- fetch ROMs

$missing = @()

function Get-Rom($rom) {
    $name = $rom[0]; $size = [int]$rom[1]; $key = '{0:x8}' -f $rom[2]     # hex literals > 0x7FFFFFFF are negative Int32 in PowerShell; x8 still gives the right digits
    if ($byCrc.ContainsKey($key) -and $byCrc[$key].Length -eq $size) {
        Write-Host "  ok       $name"
        return ,$byCrc[$key]
    }
    $script:missing += ('{0} (crc {1}, {2} KB)' -f $name, $key, ($size / 1024))
    return ,(New-Object byte[] $size)
}

$main = New-Object byte[] 0
foreach ($pair in $ver.Main) {
    $even = Get-Rom $pair[0]
    $odd  = Get-Rom $pair[1]
    $main = [TerraForceRom]::Concat($main, [TerraForceRom]::Interleave($even, $odd))
}
$main = [TerraForceRom]::PadFF($main, 0x60000)     # 384 KB, $FF above the last pair

$files = [ordered]@{
    'tf_main.rom'   = $main
    'tf_sound.rom'  = (Get-Rom $ver.Sound)
    'tf_text.rom'   = (Get-Rom $TEXT)
    'tf_fg.rom'     = [TerraForceRom]::Concat((Get-Rom $FG[0]), (Get-Rom $FG[1]))
    'tf_bg.rom'     = [TerraForceRom]::Concat((Get-Rom $BG[0]), (Get-Rom $BG[1]))
    'tf_sprite.rom' = [TerraForceRom]::Interleave((Get-Rom $ver.Sprite[0]), (Get-Rom $ver.Sprite[1]))
    'tf_nb1414.rom' = (Get-Rom $NB)
}

if ($missing.Count -gt 0) {
    Write-Host ''
    Write-Host 'Missing or bad ROMs:'
    foreach ($m in $missing) { Write-Host "  $m" }
    Write-Host ''
    Write-Host 'Nothing written. For split sets, pass the clone zip and terraf.zip.'
    exit 2
}

# ---------------------------------------------------------------- write

$outDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Out)
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Write-Host ''
Write-Host "Writing to $outDir"
foreach ($name in $files.Keys) {
    $blob = [byte[]]$files[$name]
    [System.IO.File]::WriteAllBytes((Join-Path $outDir $name), $blob)
    Write-Host ('  {0,-15} {1,4} KB  crc {2:x8}' -f $name, ($blob.Length / 1024), [TerraForceRom]::Crc32($blob))
}
Write-Host ''
Write-Host 'Copy these files to /arcade/terraf on the MEGA65 SD card.'
