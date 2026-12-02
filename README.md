# MarioTennisVirtualBoyRecomp

## Experimental color mods

[Watch the full-color gameplay video on YouTube](https://www.youtube.com/watch?v=ull3_HgJeYM).

<table>
  <tr>
    <td width="50%"><a href="https://www.youtube.com/watch?v=ull3_HgJeYM"><img src="color-video-gameplay.png" alt="Experimental color mod gameplay: Mario faces Donkey Kong on a blue tennis court with green scenery" width="100%"></a></td>
    <td width="50%"><img src="color-video-character-select.png" alt="Experimental color mod character selection and match settings, with Mario selected against Donkey Kong" width="100%"></td>
  </tr>
</table>

These screenshots show the optional experimental color mod. See [Mods and color](docs/MODS-AND-COLOR.md) for setup and limitations.

The optional **Red/Cyan Stereoscopic 3D** mod combines the two independently
rendered Virtual Boy eye images. Use glasses with red over the left eye and
cyan over the right eye. Enable it in Mods; the selection is saved. It is off
by default and can be combined with the full-color mod (anaglyph output uses
monochrome brightness for each eye). Stereo currently uses the native raster
resolution through CPU presentation, with ordinary window scaling; the
optional HD GPU path is bypassed for this mode.

Stereoscopic 3D is experimental. I have little experience with stereoscopic 3D,
so please use caution and share feedback about how it works for you.

---

Static V810→C recompilation of **Mario's Tennis** (Virtual Boy, 1995) running as a native Windows binary.
Built with the [vbrecomp](https://github.com/mstan/vbrecomp) framework.

Includes a shared launcher, persistent controls/settings, a ROM-preserving
mod catalog, and an optional full-color renderer using the original artwork. See [Mods and color](docs/MODS-AND-COLOR.md)
for installation, palette authoring, validation, and the experiment's limitations.

> **Status: Playable.** A full match against the CPU completes without crashes. Audio, video, and input are all wired. Pixel-perfect on the title/warning screen versus the Beetle VB reference (0 / 86 016 pixels differ at zero tolerance).

<p align="center"><img src="native-red-gameplay.png" alt="Native red gameplay: Mario swings at the ball against Luigi, with the court and scoreboard visible" width="768"></p>

Native red gameplay captured from the recomp with color mods disabled.

---

## For players

### Quick start

The **v0.2.4 Windows release** includes the Virtual Boy launcher, box art,
the optional full-color mod and experimental Red/Cyan Stereoscopic 3D. Both
mods are disabled by default; the original ROM is
never modified. Source builds on Windows, Linux and macOS use the shared
engine build driver described below.

1. Download `MarioTennisVirtualBoyRecomp-windows-x64.zip` from [Releases](../../releases).
2. Extract the entire ZIP, including `assets`, `licenses`, and `SDL2.dll`.
3. Provide your own Mario's Tennis cart dump (the binary will not run against any other file — it CRC32-verifies the ROM at launch). Required:
   - **CRC32:** `0x7CE7460D`
   - **SHA-256:** `5dc5e6b5d5f538f56b3b9727db1c7931d9dfe1bbd0743f698897e0fd90e70101`
   - **Size:** 524 288 bytes
4. Run it:
   ```
   MarioTennisVirtualBoyRecomp.exe --rom path\to\marios_tennis.vb
   ```

To enable color, import the included `marios-tennis-full-color-0.2.2.vbmod` in
**Mods**, then enable **Full-color renderer**. You can also install and enable
it explicitly from the command line:

```powershell
.\MarioTennisVirtualBoyRecomp.exe --install-mod .\marios-tennis-full-color-0.2.2.vbmod --enable-mod marios-tennis.full-color:full-color
```

The release executable omits the TCP debugger and private pose recorder.

### Controls

Keyboard:

| Virtual Boy   | Keyboard       |
|---------------|----------------|
| Left D-pad    | Arrow keys     |
| Right D-pad   | W / A / S / D  |
| A / B         | X / Z          |
| L / R         | Q / E          |
| Start / Select| Enter / Right Shift |
| Turbo         | TAB (skip 50.27 Hz pacing) |
| Settings menu | Esc (UI builds); close the window to quit |

Xbox controller (XInput, player 1):

| Virtual Boy   | Xbox             |
|---------------|------------------|
| Left D-pad    | D-pad (rebindable in launcher) |
| Right D-pad   | Right stick      |
| A / B         | A / B            |
| L / R         | LB / RB          |
| Start / Select| Start / Back     |

### Command-line flags

| Flag                  | Effect                                                  |
|-----------------------|---------------------------------------------------------|
| `--rom PATH`          | Cart file (required for play)                           |
| `--stereo`            | Show both eyes stacked vertically instead of single-eye |
| `--headless`          | Run without an SDL window                              |
| `--frames N`          | Exit cleanly after N guest frames (1–1,000,000)         |
| `--port N`            | TCP debug port (default 4390)                           |
| `--help`              | Print full usage                                        |

The window opens at 768 × 448 (single-eye, 2× scale) by default. Resize freely — content letterboxes to preserve aspect.

---

## For developers

### ROM details

| Field   | Value |
|---------|-------|
| Title   | Mario's Tennis (Virtual Boy) |
| CRC32   | `0x7CE7460D` |
| SHA-256 | `5dc5e6b5d5f538f56b3b9727db1c7931d9dfe1bbd0743f698897e0fd90e70101` |
| Size    | 524 288 bytes |

The recompiler bakes this CRC32 into the generated dispatch file via `vb_game_expected_crc32()`. The runtime verifies at startup and refuses to launch on mismatch.

### Repo layout

```text
MarioTennisVirtualBoyRecomp/
|-- CMakeLists.txt             - one shared engine title declaration
|-- game-build.json            - cartridge identity, artwork and hook metadata
|-- marios_tennis.toml         - cartridge code-discovery configuration
|-- src/                      - title-specific hook bodies
|-- mods/                     - authored mod manifests and content
|-- assets/                   - cover art and notices
|-- README.md                 - this file
|-- LICENSE.md                - repository licence
|-- build-quick/              - default quick build (ignored)
|   `-- generated/            - generated cartridge C (never committed)
|-- build-release/            - optimized player build (ignored)
|-- vbrecomp/                 - pinned shared engine
`-- recomp-ui/                - pinned shared launcher
```

The original cartridge can remain anywhere on disk; pass its path to the
build driver. Submodule gitlinks are the authoritative dependency pins.

### Coverage and reproducible builds

The October 2026 pass reached actual courts with all seven characters in both
singles and doubles. A fresh independent Beetle comparison also covers singles
and doubles tournament brackets, rallies, pause and resume. See
[coverage scope and commands](docs/COVERAGE-20261018.md).

### Shared builds

The engine owns cartridge generation, compiler quality, mod staging and the
launcher build. The same driver serves Windows, Linux and macOS. Requirements
are Python 3.11+, CMake, Ninja, a C/C++ compiler and SDL2 development files.
Windows uses the native MinGW toolchain from PowerShell; see
[the engine title-build guide](vbrecomp/docs/TITLE_BUILD.md) for platform setup.
Initialize the pinned dependencies first:

```powershell
git submodule update --init --recursive
python vbrecomp/tools/build_game.py --game-root . --rom 'C:/Games/marios_tennis.vb'
```

This defaults to the engine's **quick** player profile. It validates the
original cartridge, reuses unchanged generation, and writes generated C under
`build-quick/generated/`; generated code is never committed. The program is
`build-quick/vbrecomp/runtime/MarioTennisVirtualBoyRecomp.exe` on Windows (no
`.exe` suffix on Linux or macOS):

```powershell
.\build-quick\vbrecomp\runtime\MarioTennisVirtualBoyRecomp.exe --rom 'C:/Games/marios_tennis.vb'
```

The launcher can also select the original ROM. The build stages the cover and
mod catalog beside the program; each mod keeps its independent version.
The shared engine's PowerShell adapter, `vbrecomp/tools/build_game.ps1`, accepts
`-GameRoot . -Rom <original.vb>`. The Bash adapter is
`bash vbrecomp/tools/build_game.sh` with the Python driver's arguments.

For an optimized player build, select the engine's release setting:

```powershell
python vbrecomp/tools/build_game.py --game-root . --rom 'C:/Games/marios_tennis.vb' --profile release
```

Player builds have normal audio and omit debug rings, the TCP listener and
CPU-hook recording. Add `--development` to a quick build when developer TCP
controls or `--paused` are needed. It retains debug rings but leaves CPU-hook
recording off. `--build`, `--ui`, and the Windows `--toolchain` select alternate
build/dependency locations; invoke another engine checkout's driver when
reviewing an engine change. `--no-ui` is the shared launcher-free selection.
The deliberate `--execution lle` reference build is separate from the default
HLE build; counted interpreter fallback remains linked in player builds.

### Beetle VB oracle (development only)

Independent Beetle reference work is documented in the engine's
[bring-up guide](vbrecomp/docs/BRINGUP.md) and
[development parity guide](vbrecomp/docs/PARITY.md). The shared player-build
driver does not link an oracle archive. Published packages contain none of
Beetle's code.

### Packaging

The engine packager builds the optimized release setting and refuses a quick
or diagnostic tree, including when asked to skip rebuilding:

```powershell
python vbrecomp/tools/package_game.py --game-root . --rom 'C:/Games/marios_tennis.vb' --out dist
```

Packages use committed default-branch sources. Packaging creates a local
archive; it does not publish a release. See the engine title-build guide for
platform packaging requirements.

### Architecture

This is a **static recompiler**, not an emulator. The V810 machine code in the cart ROM is decoded once at codegen time and translated to C functions, one per cart function. Those C functions are compiled into native host code. Generated native code is the normal execution path; a counted V810 interpreter fallback handles uncompiled entries and resumes native dispatch.

- **Decoder + recompiler**: `vbrecomp/recompiler/` (Python).
- **Runtime**: `vbrecomp/runtime/` — V810 register state, MMIO bus, VIP (renderer), VSU (audio synthesis), interrupt controller, timer, input register, TCP debug server, SDL window + audio + XInput frontend.
- **Per-cart generated code**: `build-quick/generated/marios_tennis_*.c` — regenerated from your cartridge image by each build; never committed.

### Licence

The recompiler, runtime, and tooling are MIT (see [`vbrecomp/LICENSE`](https://github.com/mstan/vbrecomp/blob/master/LICENSE) and [`LICENSE.md`](LICENSE.md)).

Mario's Tennis is © 1995 Nintendo. This project does not include or distribute any copyrighted ROM content. Provide your own cart dump.

---

<p align="center">
  <sub><b>R.A.I.D. — Retro AI Development</b> · a Discord for AI-assisted retro reverse-engineering, decomp &amp; recomp</sub>
</p>

<p align="center">
  <a href="https://discord.gg/Ad9BwSzctP"><img src=".github/raid-discord.png" alt="Join the Retro AI Development (R.A.I.D.) Discord" width="200"></a>
</p>
