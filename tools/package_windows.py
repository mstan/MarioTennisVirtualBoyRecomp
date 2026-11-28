"""Package an already-built production runtime using an explicit file list."""

import argparse
import sys
import hashlib
import json
import os
from pathlib import Path
import shutil
import re
import subprocess
import tempfile
import zipfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--sdl", type=Path, required=True)
    parser.add_argument("--sdl-license", type=Path, required=True)
    parser.add_argument("--git", default="git")
    parser.add_argument("--framework", type=Path)
    parser.add_argument("--ui", type=Path)
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[1]
    build = args.build.resolve()
    args.framework = (args.framework or repo / "vbrecomp").resolve()
    args.ui = (args.ui or repo / "recomp-ui").resolve()
    sys.path.insert(0, str(args.framework / 'tools'))
    from release_common import validate_cache, validate_sources, verify_members, staging, copy_dll_closure, dependency_notices, archive_stage
    cache = (build / "CMakeCache.txt").read_text(encoding="utf-8")
    validate_cache(cache, [('VBRECOMP_DEBUG_TOOLS', 'OFF'), ('VBRECOMP_CPUHOOK', 'OFF'), ('MARIO_TENNIS_UI', 'ON')],
        [('CMAKE_HOME_DIRECTORY', repo), ('VBRECOMP_ROOT', args.framework), ('RECOMP_UI_ROOT', args.ui)])
    validate_sources(repo, [('vbrecomp', args.framework), ('recomp-ui', args.ui)], args.git)
    version = (repo / "VERSION").read_text().strip()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    with staging(output, 'windows-stage-') as stage:
        runtime = build / "vbrecomp/runtime"
        exe = "MarioTennisVirtualBoyRecomp.exe"
        shutil.copy2(runtime / exe, stage / exe)
        shutil.copy2(args.sdl, stage / "SDL2.dll")
        copy_dll_closure(runtime / exe, stage, args.sdl.resolve().parent)
        shutil.copytree(runtime / "assets", stage / "assets")
        shutil.copy2(repo / "README.md", stage / "README.md")
        shutil.copytree(repo / "docs", stage / "docs")
        package = "marios-tennis-full-color-0.2.2.vbmod"
        verify_members(build / 'mod-packages' / package, {p.relative_to(repo / 'mods/full-color').as_posix(): p
            for p in (repo / 'mods/full-color').rglob('*') if p.is_file()})
        shutil.copy2(build / "mod-packages" / package, stage / package)
        shutil.copy2(stage / package, output / package)
        stereo_package = "marios-tennis-anaglyph-0.1.0.vbmod"
        verify_members(build / 'mod-packages' / stereo_package, {p.relative_to(repo / 'mods/anaglyph').as_posix(): p
            for p in (repo / 'mods/anaglyph').rglob('*') if p.is_file()})
        shutil.copy2(build / "mod-packages" / stereo_package, stage / stereo_package)
        shutil.copy2(stage / stereo_package, output / stereo_package)
        shutil.copytree(repo / "mods/anaglyph", stage / "mods/packages/marios-tennis.anaglyph/0.1.0")
        licenses = stage / "licenses"
        licenses.mkdir()
        sources = {
            "game-MIT.txt": repo / "LICENSE.md",
            "vbrecomp-license.txt": args.framework / "LICENSE",
            "recomp-ui-license.txt": args.ui / "LICENSE",
            "imgui-license.txt": args.ui / "src/third_party/imgui/LICENSE.txt",
            "snes-mod-runtime.txt": args.framework / "runtime/licenses/snes-mod-runtime.txt",
            "SDL2-license.txt": args.sdl_license,
            "font-notices.md": args.ui / "assets/common/fonts/NOTICE.md",
            "boxart-notice.md": repo / "assets/NOTICE.md",
        }
        for name, source in sources.items():
            shutil.copy2(source, licenses / name)
        for source in (repo / "assets/licenses").glob("*.txt"):
            shutil.copy2(source, licenses / source.name)
        (licenses / "Lato-notice.txt").write_text(
            "Copyright (c) 2011-2015 by tyPoland Lukasz Dziedzic "
            '(http://www.typoland.com/) with Reserved Font Name "Lato". '
            "Licensed under the SIL Open Font License, Version 1.1.\n",
            encoding="utf-8",
        )
        (stage / "README.txt").write_text(
            f"Mario's Tennis Recompiled {version} - Windows x64\n\n"
            "Extract the entire ZIP. Run MarioTennisVirtualBoyRecomp.exe and select your own ROM.\n"
            "Required ROM: 524288 bytes, CRC32 7CE7460D. No ROM is included or modified.\n\n"
            f"Optional color: use Mods to import {package}, then enable Full-color renderer.\n"
            "Color is experimental and OFF by default. Disable it to return to native red/black.\n"
            "Optional stereo: enable Red/Cyan Stereoscopic 3D in Mods; red lens on the left eye.\n"
            "Stereoscopic 3D is experimental and OFF by default, using CPU presentation at native raster resolution.\n"
            "I have little experience with stereoscopic 3D; please use caution and share feedback.\n"
            "Keyboard: arrows move, X/Z are A/B, Enter is Start, Esc opens settings.\n"
            "Controls can be rebound in the launcher. Settings/mod state use a writable user profile.\n"
            "This production build has no TCP debugger or private pose recorder.\n\n"
            "Source and documentation: https://github.com/mstan/MarioTennisVirtualBoyRecomp\n"
            "Third-party notices and licenses are in licenses/ and assets/BOXART-NOTICE.md.\n",
            encoding="utf-8",
        )

        from release_common import git
        def commit(path):
            return git(path, 'rev-parse', 'HEAD', executable=args.git)
        dependency_notices(args.framework, stage, args.git)
        (stage / "build-info.json").write_text(
            json.dumps(
                dict(
                    version=version,
                    game_commit=commit(repo),
                    vbrecomp_commit=commit(args.framework),
                    recomp_ui_commit=commit(args.ui),
                    debug_tools=False,
                    default_color_enabled=False,
                    default_anaglyph_enabled=False,
                    stereo_experimental=True,
                    executable_sha256=hashlib.sha256((stage / exe).read_bytes()).hexdigest(),
                    dlls={p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in stage.glob("*.dll")},
                ),
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        archive = output / "MarioTennisVirtualBoyRecomp-windows-x64.zip"
        archive_stage(stage, archive)
    artifacts = [archive, output / package, output / stereo_package]
    (output / "SHA256SUMS.txt").write_text(
        "".join(
            f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n"
            for p in artifacts
        ),
        encoding="ascii",
    )
    print(
        json.dumps(
            dict(stage=str(stage), artifacts=[str(p) for p in artifacts]), indent=2
        )
    )


if __name__ == "__main__":
    main()
