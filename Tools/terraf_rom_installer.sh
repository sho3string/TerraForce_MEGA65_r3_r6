#!/usr/bin/env bash
#
# Terra Force ROM installer for the MEGA65 (MiSTer2MEGA65 port)
# Shell version for macOS / Linux. Same output as terraf_rom_installer.py.
#
#   ./terraf_rom_installer.sh [--version NAME] [--out FOLDER] SOURCE [SOURCE ...]
#
#   SOURCE     MAME zip(s) or folder(s). Merged, split and non-merged sets work:
#              files are matched by CRC32, wherever they are.
#              Split set example:  ./terraf_rom_installer.sh --version terrafj terrafj.zip terraf.zip
#   --version  terraf (default) | terrafj | terrafu | terrafua
#   --out      output folder (default: terraf)
#   --list     show the supported versions
#
# Needs: bash, unzip, gzip, perl  (all preinstalled on macOS and most Linux systems)
#
# Output (copy to /arcade/terraf on the MEGA65 SD card):
#   tf_main.rom 384 KB, tf_sound.rom 64 KB, tf_text.rom 32 KB, tf_fg.rom 128 KB,
#   tf_bg.rom 128 KB, tf_sprite.rom 128 KB, tf_nb1414.rom 16 KB
#

set -u

VERSION="terraf"
OUT="terraf"
SOURCES=()

usage() {
    sed -n '5,14p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
}

list_versions() {
    echo "  terraf    Terra Force (Nichibutsu, 1987)"
    echo "  terrafj   Terra Force (Japan) (Nichibutsu Japan, 1987)"
    echo "  terrafu   Terra Force (US) (Nichibutsu USA, 1987)"
    echo "  terrafua  Terra Force (US, alternate sound) (Nichibutsu USA, 1987)"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --version)   [ $# -ge 2 ] || usage; VERSION="$2"; shift 2 ;;
        --version=*) VERSION="${1#*=}"; shift ;;
        --out)       [ $# -ge 2 ] || usage; OUT="$2"; shift 2 ;;
        --out=*)     OUT="${1#*=}"; shift ;;
        --list)      list_versions; exit 0 ;;
        -h|--help)   usage ;;
        -*)          echo "Unknown option: $1"; usage ;;
        *)           SOURCES+=("$1"); shift ;;
    esac
done

[ ${#SOURCES[@]} -gt 0 ] || usage

for tool in unzip gzip perl od; do
    command -v "$tool" >/dev/null 2>&1 || { echo "This script needs '$tool', which was not found."; exit 1; }
done

# ---------------------------------------------------------------- ROM tables
# Each entry: crc32:size:name   (data from MAME nichibutsu/armedf.cpp)
# Sprites are NOT shared: terraf has its own pair, the Japan/US sets share another.

TEXT="bc6f7cbc:32768:9.11e"
FG1="25d23dfd:65536:5.15h";   FG2="b9b0fe27:65536:4.13h"
BG1="2144d8e0:65536:15.8a";   BG2="744f5c9e:65536:14.6a"
NB="ac705812:16384:10.11c"

# 68000 pairs in address order: even (high byte), odd (low byte)
case "$VERSION" in
    terraf)
        TITLE="Terra Force (Nichibutsu, 1987)"
        MAIN="fd58fa06:65536:8.6e 54823a7d:65536:3.6h fde8de7e:65536:7.4e db987414:65536:2.4h a5bb8c3b:65536:6.3e d2de6d28:65536:1.3h"
        SOUND="4407d475:65536:11.17k"
        SPR1="2d1f2ceb:65536:12.7d";     SPR2="1d2f92d6:65536:13.9d" ;;
    terrafj)
        TITLE="Terra Force (Japan) (Nichibutsu Japan, 1987)"
        MAIN="b11a6fa7:65536:tfj-8.bin 6c6aa7ed:65536:tfj-3.bin fde8de7e:65536:tfj-7.bin db987414:65536:tfj-2.bin 4911dfbf:65536:tfj-6.bin 93063d9a:65536:tfj-1.bin"
        SOUND="4407d475:65536:11.17k"
        SPR1="d74085a1:65536:tfj-12.7d"; SPR2="148aa0c5:65536:tfj-13.9d" ;;
    terrafu)
        TITLE="Terra Force (US) (Nichibutsu USA, 1987)"
        MAIN="fea6dd64:65536:tf-8.6e 02f9d05a:65536:tf-3.6h fde8de7e:65536:tf-7.4e db987414:65536:tf-2.4h b91e9ba3:32768:tf-6.3e d6e22375:32768:tf-1.3h"
        SOUND="eb6b4138:65536:tf-001.17k"
        SPR1="d74085a1:65536:tf-003.7d"; SPR2="148aa0c5:65536:tf-002.9d" ;;
    terrafua)
        TITLE="Terra Force (US, alternate sound) (Nichibutsu USA, 1987)"
        MAIN="fea6dd64:65536:8.6e 02f9d05a:65536:3.6h fde8de7e:65536:7.4e db987414:65536:2.4h 962585bf:65536:6.3e 3f060451:65536:1.3h"
        SOUND="d4d60a51:65536:11.17k"
        SPR1="d74085a1:65536:12.7d";     SPR2="148aa0c5:65536:13.9d" ;;
    *)
        echo "Unknown version '$VERSION'. Supported:"; list_versions; exit 1 ;;
esac

echo "$VERSION: $TITLE"

# ---------------------------------------------------------------- helpers

TMP=$(mktemp -d "${TMPDIR:-/tmp}/terraf.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' EXIT
INDEX="$TMP/index.txt"
: > "$INDEX"

# CRC32 of a file, using the CRC that gzip stores in its trailer (little endian)
crc32() {
    gzip -c < "$1" | tail -c 8 | od -An -N4 -tx1 | awk '{ print $4 $3 $2 $1 }'
}

index_file() {
    local f="$1" size
    size=$(wc -c < "$f" | tr -d ' ')
    [ "$size" -gt 0 ] && [ "$size" -le 131072 ] || return 0
    printf '%s\t%s\n' "$(crc32 "$f")" "$f" >> "$INDEX"
}

index_zip() {
    local dir="$TMP/z$1"
    mkdir -p "$dir"
    unzip -qq -o "$2" -d "$dir" >/dev/null 2>&1 || { echo "Cannot read $2: not a valid zip file"; exit 1; }
    while IFS= read -r f; do index_file "$f"; done < <(find "$dir" -type f)
}

# ---------------------------------------------------------------- index the sources

n=0
for src in "${SOURCES[@]}"; do
    n=$((n + 1))
    if [ -d "$src" ]; then
        while IFS= read -r f; do
            case "$f" in
                *.zip|*.ZIP) n=$((n + 1)); index_zip "$n" "$f" ;;
                *)           index_file "$f" ;;
            esac
        done < <(find "$src" -type f)
    elif [ -f "$src" ]; then
        index_zip "$n" "$src"
    else
        echo "Cannot read $src: not a zip file or folder"; exit 1
    fi
done

# ---------------------------------------------------------------- find ROMs by CRC

# find_rom crc:size:name -> path of a matching file (or a zero file if missing)
find_rom() {
    local crc="${1%%:*}" rest="${1#*:}"
    local size="${rest%%:*}" name="${rest#*:}"
    local path
    path=$(awk -F '\t' -v c="$crc" '$1 == c { print $2; exit }' "$INDEX")
    if [ -n "$path" ] && [ "$(wc -c < "$path" | tr -d ' ')" = "$size" ]; then
        echo "  ok       $name" >&2
        echo "$path"
    else
        echo "$name (crc $crc, $((size / 1024)) KB)" > "$TMP/missing_$crc"
        echo "$TMP/missing_$crc"
    fi
}

# interleave even odd out : even byte, odd byte, ...
interleave() {
    perl -e '
        binmode STDOUT;
        sub slurp { local $/; open(my $h, "<", $_[0]) or die; binmode $h; my $d = <$h>; close $h; $d }
        my ($e, $o) = (slurp($ARGV[0]), slurp($ARGV[1]));
        my $out = "";
        for my $i (0 .. length($e) - 1) { $out .= substr($e, $i, 1) . substr($o, $i, 1) }
        print $out;
    ' "$1" "$2" > "$3"
}

set -- $MAIN
E1=$(find_rom "$1"); O1=$(find_rom "$2")
E2=$(find_rom "$3"); O2=$(find_rom "$4")
E3=$(find_rom "$5"); O3=$(find_rom "$6")
SND=$(find_rom "$SOUND")
TXT=$(find_rom "$TEXT")
F1=$(find_rom "$FG1");  F2=$(find_rom "$FG2")
B1=$(find_rom "$BG1");  B2=$(find_rom "$BG2")
S1=$(find_rom "$SPR1"); S2=$(find_rom "$SPR2")
NBR=$(find_rom "$NB")

# find_rom runs in a subshell, so look for the missing markers it left behind
if ls "$TMP"/missing_* >/dev/null 2>&1; then
    echo
    echo "Missing or bad ROMs:"
    for m in "$TMP"/missing_*; do echo "  $(cat "$m")"; done
    echo
    echo "Nothing written. For split sets, pass the clone zip and terraf.zip."
    exit 2
fi

# ---------------------------------------------------------------- build the files

mkdir -p "$OUT" || exit 1

interleave "$E1" "$O1" "$TMP/m1"
interleave "$E2" "$O2" "$TMP/m2"
interleave "$E3" "$O3" "$TMP/m3"
cat "$TMP/m1" "$TMP/m2" "$TMP/m3" > "$TMP/main"
# pad the 68000 region to 384 KB with $FF (terrafu has a half-size last pair)
perl -e 'binmode STDOUT; print "\xff" x (393216 - $ARGV[0])' "$(wc -c < "$TMP/main" | tr -d ' ')" >> "$TMP/main"

cp "$TMP/main" "$OUT/tf_main.rom"
cp "$SND"      "$OUT/tf_sound.rom"
cp "$TXT"      "$OUT/tf_text.rom"
cat "$F1" "$F2" > "$OUT/tf_fg.rom"
cat "$B1" "$B2" > "$OUT/tf_bg.rom"
interleave "$S1" "$S2" "$OUT/tf_sprite.rom"
cp "$NBR"      "$OUT/tf_nb1414.rom"

echo
echo "Writing to $OUT/"
for f in tf_main.rom tf_sound.rom tf_text.rom tf_fg.rom tf_bg.rom tf_sprite.rom tf_nb1414.rom; do
    size=$(wc -c < "$OUT/$f" | tr -d ' ')
    printf '  %-15s %4d KB  crc %s\n' "$f" $((size / 1024)) "$(crc32 "$OUT/$f")"
done
echo
echo "Copy these files to /arcade/terraf on the MEGA65 SD card."
