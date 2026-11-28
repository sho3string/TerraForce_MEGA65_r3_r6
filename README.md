# Terra Force for MEGA65

An unofficial FPGA port of **Terra Force** (Nichibutsu, 1987) to the [MEGA65](https://mega65.org/).

The game logic is the MiSTer **Arcade-ArmedF** core by Erin Olafson, which reproduces the Nichibutsu 68000 (Terra Force) arcade hardware and was checked against real Terra Force boards. This port runs it on the MEGA65 using the [MiSTer2MEGA65](https://github.com/sy2002/MiSTer2MEGA65) framework and [QNICE-FPGA](https://github.com/sy2002/QNICE-FPGA).

This is an independent, unofficial project. It is not affiliated with or endorsed by Nichibutsu (Nihon Bussan) or the current rights holders of the game.

## Credits

- **Nichibutsu**: original game (1987)
- **Erin Olafson**: MiSTer Arcade-ArmedF core (Nichibutsu 68000 hardware, NB1414M4)
- **TheJesusfish**: maintenance and quality-of-life work on the MiSTer core
- **atrac17** and **djhardrich**: donated the Terra Force PCBs used to verify the MiSTer core
- **Jorge Cwik**: fx68k (68000 CPU)
- **Daniel Wallner** and **MiSTer-devel**: T80 (Z80 CPU)
- **Jose Tejada (Jotego)**: jtopl (YM3812 / OPL2 sound)
- **sy2002**, **MJoergen** and the MiSTer2MEGA65 contributors: MiSTer2MEGA65 and QNICE-FPGA

## How to install the core

### 1. Get the MAME ROMs

ROMs are not included. You need your own MAME ROM set for one of the supported versions:

| Version    | Set        | Title                                                |
|------------|------------|------------------------------------------------------|
| World      | `terraf`   | Terra Force (Nichibutsu, 1987)                       |
| Japan      | `terrafj`  | Terra Force (Japan) (Nichibutsu Japan, 1987)         |
| US         | `terrafu`  | Terra Force (US) (Nichibutsu USA, 1987)              |
| US alt.    | `terrafua` | Terra Force (US, alternate sound) (Nichibutsu USA, 1987) |

Merged, split and non-merged sets all work. For a split clone set, give the installer both the clone zip and `terraf.zip`.

### 2. Build the ROM files

Three installers are included. They do the same thing, so use whichever suits you. Each one checks every ROM against MAME's CRC32 values and writes nothing if anything is missing or wrong.

**Python** (any OS):
```
python3 terraf_rom_installer.py terraf.zip
python3 terraf_rom_installer.py --version terrafj terraf.zip
```

**Shell** (macOS / Linux; needs `unzip`, `gzip` and `perl`, which are normally preinstalled):
```
chmod +x terraf_rom_installer.sh
./terraf_rom_installer.sh terraf.zip
./terraf_rom_installer.sh --version terrafu terraf.zip
```

**PowerShell** (Windows 10/11):
```
powershell -ExecutionPolicy Bypass -File .\terraf_rom_installer.ps1 terraf.zip
powershell -ExecutionPolicy Bypass -File .\terraf_rom_installer.ps1 --version terrafj terraf.zip
```

Options for all three:

| Option             | Meaning                                                        |
|--------------------|----------------------------------------------------------------|
| `--version NAME`   | `terraf` (default), `terrafj`, `terrafu` or `terrafua`         |
| `--out FOLDER`     | output folder (default: `terraf`)                              |
| `--list`           | show the supported versions                                    |

The installer writes seven files:

| File            | Size   | Contents                                  |
|-----------------|--------|-------------------------------------------|
| `tf_main.rom`   | 384 KB | 68000 program                             |
| `tf_sound.rom`  |  64 KB | Z80 sound program                         |
| `tf_text.rom`   |  32 KB | text characters                           |
| `tf_fg.rom`     | 128 KB | foreground tiles                          |
| `tf_bg.rom`     | 128 KB | background tiles                          |
| `tf_sprite.rom` | 128 KB | sprites                                   |
| `tf_nb1414.rom` |  16 KB | NB1414M4 protection chip data             |

### 3. Copy the files to the SD card

Copy all seven `.rom` files to `/arcade/terraf/` on your MEGA65 SD card, keeping the file names exactly as they are.

To have your menu settings saved, also create `/arcade/terraf/tfcfg`: a file of exactly 71 bytes whose first byte is `$FF` (the remaining bytes can be anything). Without it, the core still works but starts with the default settings every time.

### 4. Install the core

Install the `.cor` file the usual way for MEGA65 cores, choosing the build for your MEGA65 board revision.

### 5. Start the game

Start the core and press **Space** to close the welcome screen. Press **HELP** at any time to open the on-screen menu.

## Game setup

### Controls

Player 1 uses **either** the joystick in port 1 **or** the keyboard, never both at once. Choose with **Input: Joystick / Input: Keyboard** in the menu. Player 2 always uses the joystick in port 2.

| Action          | Joystick                   | Keyboard (Player 1)  |
|-----------------|----------------------------|----------------------|
| Move            | stick                      | cursor keys          |
| Beam Cannon     | fire button                | `Z`                  |
| Hyper Missile   | second button (POTX/POTY)  | `X`                  |

These keys always work:

| Key         | Function                         |
|-------------|----------------------------------|
| `1` / `2`   | Player 1 / Player 2 start        |
| `5` / `6`   | insert coin (coin A / coin B)    |
| `9`         | service coin                     |
| `F1`        | toggle the test switch           |
| `Caps Lock` | pause                            |
| `HELP`      | on-screen menu                   |

**Second button:** Hyper Missile on the joystick uses the second button of a two- or three-button joystick, which is read through a paddle line. If it doesn't respond, try **Second Fire: POTX / POTY** and **P1 POT Polarity: High / Low** in the menu. Both players use the same setting.

### DIP switches

Both switch banks are in the menu under **DIP SW1** and **DIP SW2**. A ticked item means that switch is **on**. The defaults match the MAME and MiSTer defaults.

DIP switches are read when the core resets, so after changing them, reset the core (or press the reset button) for them to take effect.

**DIP SW1**

| Setting     | SW1-1 | SW1-2 | Result |
|-------------|:-----:|:-----:|--------|
| Lives       | off   | off   | **3** (default) |
|             | on    | off   | 4      |
|             | off   | on    | 5      |
|             | on    | on    | 6      |

| Setting     | SW1-3 | SW1-4 | Result |
|-------------|:-----:|:-----:|--------|
| Bonus life  | off   | off   | **20k, then every 60k** (default) |
|             | off   | on    | 20k, then every 90k |
|             | on    | off   | 50k, then every 60k |
|             | on    | on    | 50k, then every 90k |

| Setting     | SW1-7 | SW1-8 | Result |
|-------------|:-----:|:-----:|--------|
| Difficulty  | off   | off   | **Easy** (default) |
|             | on    | off   | Normal |
|             | off   | on    | Hard   |
|             | on    | on    | Hardest |

| Switch | On                      | Off      |
|--------|-------------------------|----------|
| SW1-5  | **Demo sounds on** (default) | Demo sounds off |
| SW1-6  | **Upright** (default)   | Cocktail |

**DIP SW2**

| Setting     | SW2-1 | SW2-2 | Result |
|-------------|:-----:|:-----:|--------|
| Coin A      | off   | off   | **1 coin, 1 credit** (default) |
|             | off   | on    | 2 coins, 1 credit |
|             | on    | off   | 1 coin, 2 credits |
|             | on    | on    | Free play |

| Setting     | SW2-3 | SW2-4 | Result |
|-------------|:-----:|:-----:|--------|
| Coin B      | off   | off   | **1 coin, 1 credit** (default) |
|             | off   | on    | 2 coins, 1 credit |
|             | on    | off   | 1 coin, 2 credits |
|             | on    | on    | 2 coins, 3 credits |

| Setting        | SW2-7 | SW2-8 | Result |
|----------------|:-----:|:-----:|--------|
| Allow continue | off   | off   | No |
|                | on    | off   | Only 3 times |
|                | off   | on    | Only 5 times |
|                | on    | on    | **Yes** (default) |

| Switch | On          | Off                     |
|--------|-------------|-------------------------|
| SW2-5  | unused      | unused                  |
| SW2-6  | Flip screen | **Normal** (default)    |

### Video and audio

- **Video:** horizontal, 320×240 visible pixels, 6 MHz pixel clock, 15.5 kHz horizontal and about 59 Hz vertical, as on the original board.
- **HDMI:** 720p (50 or 60 Hz), 576p (4:3 or 5:4), 640×480, 720×480 and 800×600, with an optional CRT emulation filter.
- **VGA / analogue:** standard, or a 15 kHz mode with separate H/V sync or composite sync for CRT monitors and TVs.
- **Audio:** YM3812 (OPL2) FM sound plus the board's two 8-bit DACs, as on the original hardware. **Audio improvements** in the menu turns on a filter.

## How it works

The MiSTer core keeps its ROMs in SDRAM and uses Intel-specific RAM blocks. On the MEGA65, the whole game, including all ROMs, runs from the FPGA's internal block RAM, so no HyperRAM is needed.

- `CORE/vhdl/rtl/terraf_core.sv` is generated from the MiSTer core's top-level file by `tools/make_terraf_core.py`. The game logic is unchanged; only the MiSTer framework parts (SDRAM, save states, hiscores, OSD) are removed, and the ROMs become external ports.
- `CORE/vhdl/rtl/dual_port_ram.sv` replaces the MiSTer core's Intel-only RAM module with one Vivado can build.
- The core runs at 72 MHz, the same clock as on MiSTer.

## Upstream projects

- [Arcade-ArmedF_MiSTer](https://github.com/MiSTer-devel/Arcade-ArmedF_MiSTer): the game core (Erin Olafson, TheJesusfish)
- [fx68k](https://github.com/ijor/fx68k): 68000 CPU (Jorge Cwik)
- [T80](https://github.com/MiSTer-devel/T80): Z80 CPU
- [jtopl](https://github.com/jotego/jtopl): YM3812 sound (Jotego)
- [MiSTer2MEGA65](https://github.com/sy2002/MiSTer2MEGA65): MEGA65 framework (sy2002, MJoergen)
- [QNICE-FPGA](https://github.com/sy2002/QNICE-FPGA): the framework's control CPU (sy2002)

Each source file keeps its own copyright notice and license.

## Status and known issues

- **Supported:** `terraf`, `terrafj`, `terrafu` and `terrafua`. They all run on the same core.
- **Not supported:** the bootlegs `terrafb` and `terrafjb`. They use different board hardware, which this build does not include.
- **Service menu:** the values on the Adjustments and Switch Test screens are not drawn. This comes from the MiSTer core's NB1414M4 implementation and is the same on MiSTer.
- **Not ported from MiSTer:** save states and hiscore saving.

### Reporting problems

Please report problems with this MEGA65 port in this repository's issue tracker, not to the upstream projects, unless you can also reproduce the problem on MiSTer. Include:

- your MEGA65 board revision
- the ROM set (`--version`) you installed
- your video output (HDMI mode or VGA mode)
- what happens, and how to make it happen

## License

This project is licensed under the GNU General Public License v3.0. The MiSTer Arcade-ArmedF core is licensed under the GNU General Public License v2.0 or later, which allows it to be used under GPL v3.0.
