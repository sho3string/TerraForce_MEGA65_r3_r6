#!/usr/bin/env python3
"""
Terra Force ROM installer for the MEGA65 (MiSTer2MEGA65 port)

Builds the seven ROM files the core loads from /arcade/terraf on the SD card.

    python3 terraf_rom_installer.py [--version NAME] [--out FOLDER] SOURCE [SOURCE ...]

    SOURCE   MAME zip(s) or folder(s). Merged, split and non-merged sets all work:
             files are matched by CRC32, wherever they are in the zip.
             For a split set give the clone and the parent:
                 terraf_rom_installer.py --version terrafj terrafj.zip terraf.zip

    --version  terraf    Terra Force                          (Nichibutsu, 1987)   default
               terrafj   Terra Force (Japan)                  (Nichibutsu Japan, 1987)
               terrafu   Terra Force (US)                     (Nichibutsu USA, 1987)
               terrafua  Terra Force (US, alternate sound)    (Nichibutsu USA, 1987)
    --out      output folder (default: terraf)
    --list     show the supported versions

All versions run on the same core build (MiSTer "pcb" 0). terrafb (bootleg set 2)
and terrafjb (bootleg with Z80) use other boards (pcb 9 / 8) and are not supported.

Output (copy all of them to /arcade/terraf on the SD card):

    tf_main.rom     384 KB  68000 program, even/odd interleaved, $FF padded
    tf_sound.rom     64 KB  Z80 sound program
    tf_text.rom      32 KB  text characters
    tf_fg.rom       128 KB  foreground tiles
    tf_bg.rom       128 KB  background tiles
    tf_sprite.rom   128 KB  sprites, even/odd interleaved
    tf_nb1414.rom    16 KB  NB1414M4 protection data

Byte order matches MAME's ROM_LOAD16_BYTE and the MiSTer Arcade-ArmedF MRAs:
even byte = high byte of the 68000 word.
"""
import argparse
import os
import sys
import zipfile
import zlib

# ROM = (MAME name, size, crc32). Data from MAME nichibutsu/armedf.cpp.
# Shared ROMs (identical in every version)
TEXT   = [('9.11e',  0x08000, 0xbc6f7cbc)]
FG     = [('5.15h',  0x10000, 0x25d23dfd), ('4.13h', 0x10000, 0xb9b0fe27)]
BG     = [('15.8a',  0x10000, 0x2144d8e0), ('14.6a', 0x10000, 0x744f5c9e)]
SPRITE = [('12.7d',  0x10000, 0xd74085a1), ('13.9d', 0x10000, 0x148aa0c5)]
NB1414 = [('10.11c', 0x04000, 0xac705812)]

VERSIONS = {
    'terraf': {
        'title': 'Terra Force (Nichibutsu, 1987)',
        # 68000 pairs: (even/high, odd/low), in address order
        'main': [(('8.6e', 0x10000, 0xfd58fa06), ('3.6h', 0x10000, 0x54823a7d)),
                 (('7.4e', 0x10000, 0xfde8de7e), ('2.4h', 0x10000, 0xdb987414)),
                 (('6.3e', 0x10000, 0xa5bb8c3b), ('1.3h', 0x10000, 0xd2de6d28))],
        'sound': [('11.17k', 0x10000, 0x4407d475)],
    },
    'terrafj': {
        'title': 'Terra Force (Japan) (Nichibutsu Japan, 1987)',
        'main': [(('tfj-8.bin', 0x10000, 0xb11a6fa7), ('tfj-3.bin', 0x10000, 0x6c6aa7ed)),
                 (('tfj-7.bin', 0x10000, 0xfde8de7e), ('tfj-2.bin', 0x10000, 0xdb987414)),
                 (('tfj-6.bin', 0x10000, 0x4911dfbf), ('tfj-1.bin', 0x10000, 0x93063d9a))],
        'sound': [('11.17k', 0x10000, 0x4407d475)],
    },
    'terrafu': {
        'title': 'Terra Force (US) (Nichibutsu USA, 1987)',
        'main': [(('tf-8.6e', 0x10000, 0xfea6dd64), ('tf-3.6h', 0x10000, 0x02f9d05a)),
                 (('tf-7.4e', 0x10000, 0xfde8de7e), ('tf-2.4h', 0x10000, 0xdb987414)),
                 (('tf-6.3e', 0x08000, 0xb91e9ba3), ('tf-1.3h', 0x08000, 0xd6e22375))],   # half size
        'sound': [('tf-001.17k', 0x10000, 0xeb6b4138)],
    },
    'terrafua': {
        'title': 'Terra Force (US, alternate sound) (Nichibutsu USA, 1987)',
        'main': [(('8.6e', 0x10000, 0xfea6dd64), ('3.6h', 0x10000, 0x02f9d05a)),
                 (('7.4e', 0x10000, 0xfde8de7e), ('2.4h', 0x10000, 0xdb987414)),
                 (('6.3e', 0x10000, 0x962585bf), ('1.3h', 0x10000, 0x3f060451))],
        'sound': [('11.17k', 0x10000, 0xd4d60a51)],
    },
}

MAIN_SIZE = 0x60000    # 384 KB 68000 region, $FF above the last ROM pair


def index_sources(sources):
    """Read every file from the given zips/folders and index it by CRC32."""
    by_crc = {}

    def add(data):
        by_crc.setdefault(zlib.crc32(data) & 0xffffffff, data)

    for src in sources:
        if os.path.isdir(src):
            for root, _, files in os.walk(src):
                for name in files:
                    path = os.path.join(root, name)
                    if name.lower().endswith('.zip'):
                        with zipfile.ZipFile(path) as z:
                            for info in z.infolist():
                                if not info.is_dir():
                                    add(z.read(info))
                    elif os.path.getsize(path) <= 0x100000:
                        with open(path, 'rb') as f:
                            add(f.read())
        elif zipfile.is_zipfile(src):
            with zipfile.ZipFile(src) as z:
                for info in z.infolist():
                    if not info.is_dir():
                        add(z.read(info))
        else:
            sys.exit(f'Cannot read {src}: not a zip file or folder')
    return by_crc


def fetch(by_crc, rom, missing):
    name, size, crc = rom
    data = by_crc.get(crc)
    if data is None or len(data) != size:
        missing.append(f'{name} (crc {crc:08x}, {size // 1024} KB)')
        return bytes(size)
    print(f'  ok       {name}')
    return data


def interleave(even, odd):
    out = bytearray(len(even) * 2)
    out[0::2] = even
    out[1::2] = odd
    return bytes(out)


def main():
    ap = argparse.ArgumentParser(description='Terra Force ROM installer for the MEGA65')
    ap.add_argument('sources', nargs='*', help='MAME zip(s) or folder(s)')
    ap.add_argument('--version', default='terraf', choices=sorted(VERSIONS),
                    help='MAME set to install (default: terraf)')
    ap.add_argument('--out', default='terraf', help='output folder (default: terraf)')
    ap.add_argument('--list', action='store_true', help='list supported versions')
    args = ap.parse_args()

    if args.list:
        for name, v in VERSIONS.items():
            print(f'  {name:<9} {v["title"]}')
        return
    if not args.sources:
        ap.error('give at least one MAME zip or folder')

    ver = VERSIONS[args.version]
    print(f'{args.version}: {ver["title"]}')
    by_crc = index_sources(args.sources)

    missing = []
    main_rom = b''
    for even, odd in ver['main']:
        main_rom += interleave(fetch(by_crc, even, missing), fetch(by_crc, odd, missing))
    main_rom += b'\xff' * (MAIN_SIZE - len(main_rom))

    out = {
        'tf_main.rom':   main_rom,
        'tf_sound.rom':  fetch(by_crc, ver['sound'][0], missing),
        'tf_text.rom':   fetch(by_crc, TEXT[0], missing),
        'tf_fg.rom':     fetch(by_crc, FG[0], missing) + fetch(by_crc, FG[1], missing),
        'tf_bg.rom':     fetch(by_crc, BG[0], missing) + fetch(by_crc, BG[1], missing),
        'tf_sprite.rom': interleave(fetch(by_crc, SPRITE[0], missing), fetch(by_crc, SPRITE[1], missing)),
        'tf_nb1414.rom': fetch(by_crc, NB1414[0], missing),
    }

    if missing:
        print('\nMissing or bad ROMs:')
        for m in missing:
            print(f'  {m}')
        print('\nNothing written. For split sets, pass the clone zip and terraf.zip.')
        sys.exit(2)

    os.makedirs(args.out, exist_ok=True)
    print(f'\nWriting to {args.out}/')
    for name, blob in out.items():
        with open(os.path.join(args.out, name), 'wb') as f:
            f.write(blob)
        print(f'  {name:<15} {len(blob) // 1024:4d} KB  crc {zlib.crc32(blob) & 0xffffffff:08x}')
    print('\nCopy these files to /arcade/terraf on the MEGA65 SD card.')


if __name__ == '__main__':
    main()
