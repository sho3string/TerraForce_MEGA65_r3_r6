#!/usr/bin/env python3
"""
Terra Force ROM installer for the MEGA65 (MiSTer2MEGA65 port)

Builds the seven ROM files the core loads from /arcade/terraf on the SD card,
from the MAME 'terraf' set (parent set: Terra Force, Nichibutsu 1987).

    python3 terraf_rom_installer.py terraf.zip  [output folder]
    python3 terraf_rom_installer.py terraf/     [output folder]

Output (copy all of them to /arcade/terraf on the SD card):

    tf_main.rom     384 KB  68000 program, even/odd interleaved
                            (8.6e/3.6h, 7.4e/2.4h, 6.3e/1.3h)
    tf_sound.rom     64 KB  Z80 sound program (11.17k)
    tf_text.rom      32 KB  text characters (9.11e)
    tf_fg.rom       128 KB  foreground tiles (5.15h + 4.13h)
    tf_bg.rom       128 KB  background tiles (15.8a + 14.6a)
    tf_sprite.rom   128 KB  sprites, even/odd interleaved (12.7d/13.9d)
    tf_nb1414.rom    16 KB  NB1414M4 protection data (10.11c)

The byte order matches the MiSTer Arcade-ArmedF MRA and MAME's ROM_LOAD16_BYTE:
even byte = high byte of the 68000 word.
"""
import sys
import os
import zipfile
import zlib

# name -> (size, crc32) from MAME armedf.cpp ROM_START( terraf )
ROMS = {
    '8.6e':   (0x10000, 0xfd58fa06),
    '3.6h':   (0x10000, 0x54823a7d),
    '7.4e':   (0x10000, 0xfde8de7e),
    '2.4h':   (0x10000, 0xdb987414),
    '6.3e':   (0x10000, 0xa5bb8c3b),
    '1.3h':   (0x10000, 0xd2de6d28),
    '11.17k': (0x10000, 0x4407d475),
    '9.11e':  (0x08000, 0xbc6f7cbc),
    '5.15h':  (0x10000, 0x25d23dfd),
    '4.13h':  (0x10000, 0xb9b0fe27),
    '15.8a':  (0x10000, 0x2144d8e0),
    '14.6a':  (0x10000, 0x744f5c9e),
    '12.7d':  (0x10000, 0x2d1f2ceb),
    '13.9d':  (0x10000, 0x1d2f92d6),
    '10.11c': (0x04000, 0xac705812),
}


def load_set(src):
    """Return {name: bytes} for the parent-set files, from a zip or a folder."""
    data = {}
    if os.path.isdir(src):
        for name in ROMS:
            path = os.path.join(src, name)
            if os.path.isfile(path):
                with open(path, 'rb') as f:
                    data[name] = f.read()
    else:
        with zipfile.ZipFile(src) as z:
            # parent-set files live in the zip root; clone folders are ignored
            index = {os.path.basename(n): n for n in z.namelist() if '/' not in n.strip('/')}
            for name in ROMS:
                if name in index:
                    data[name] = z.read(index[name])
    return data


def check(data):
    ok = True
    for name, (size, crc) in ROMS.items():
        if name not in data:
            print(f'  MISSING  {name}')
            ok = False
            continue
        got = zlib.crc32(data[name]) & 0xffffffff
        if len(data[name]) != size or got != crc:
            print(f'  BAD      {name}: size {len(data[name]):#x} crc {got:08x}, expected {size:#x} crc {crc:08x}')
            ok = False
        else:
            print(f'  ok       {name}')
    return ok


def interleave(even, odd):
    out = bytearray(len(even) * 2)
    out[0::2] = even
    out[1::2] = odd
    return bytes(out)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) > 2 else 'terraf'
    os.makedirs(dst, exist_ok=True)

    print(f'Reading {src}')
    d = load_set(src)
    if not check(d):
        print('\nThe ROM set does not match MAME "terraf". Nothing written.')
        sys.exit(2)

    out = {
        'tf_main.rom':   interleave(d['8.6e'], d['3.6h']) +
                         interleave(d['7.4e'], d['2.4h']) +
                         interleave(d['6.3e'], d['1.3h']),
        'tf_sound.rom':  d['11.17k'],
        'tf_text.rom':   d['9.11e'],
        'tf_fg.rom':     d['5.15h'] + d['4.13h'],
        'tf_bg.rom':     d['15.8a'] + d['14.6a'],
        'tf_sprite.rom': interleave(d['12.7d'], d['13.9d']),
        'tf_nb1414.rom': d['10.11c'],
    }

    print(f'\nWriting to {dst}/')
    for name, blob in out.items():
        with open(os.path.join(dst, name), 'wb') as f:
            f.write(blob)
        print(f'  {name:<15} {len(blob) // 1024:4d} KB  crc {zlib.crc32(blob) & 0xffffffff:08x}')
    print('\nCopy these files to /arcade/terraf on the MEGA65 SD card.')


if __name__ == '__main__':
    main()
