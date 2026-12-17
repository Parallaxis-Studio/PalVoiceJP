"""Build an offline UE4SS runtime. Audio is opt-in. No loader or uploads."""
import argparse
import hashlib
import json
import re
import struct
import subprocess
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parent
BUILD = "27199634"
VERSION = "0.3.1-beta.1"
SCRIPTS = ROOT / "build/PalVoiceJP/Scripts"
SOURCES = ("main.lua", "pv_config.lua", "pv_core.lua", "pv_audio.lua")
DLL = "PalVoiceAudio.dll"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique(items):
    result = {}
    for k, v in items:
        require(k not in result, f"duplicate key {k}")
        result[k] = v
    return result


def routes():
    data = json.loads((ROOT / "data/routes.json").read_text(encoding="utf8"),
                      object_pairs_hook=unique)
    require(set(data) == {"build", "names", "ids"} and data["build"] == BUILD, "wrong build")
    slots = set()
    actors = set()
    for key, row in data["ids"].items():
        require(re.fullmatch("[a-z0-9_]+", key), key)
        require(set(row) == {"actor", "ja", "jap", "zh", "zhp"}, key)
        require(re.fullmatch("[A-Za-z0-9_]+", row["actor"]), key)
        actors.add(row["actor"])
        for lang in ("ja", "zh"):
            audio, paragraphs = row[lang], row[lang + "p"]
            require(isinstance(audio, list) and isinstance(paragraphs, list)
                    and 1 <= len(audio) == len(paragraphs) <= 64, key)
            prev = 0
            for slot, para in zip(audio, paragraphs):
                require(type(slot) is int and 0 <= slot <= 9999, key)
                require(type(para) is int and 1 <= para and prev <= para <= prev + 1, key)
                prev = para
                if slot:
                    slots.add(slot)
    require(slots and set(data["names"].values()) == actors, "speaker mismatch")
    require(all(n and n.isprintable() for n in data["names"]), "invalid alias")
    return data, slots


def lua(value):
    if isinstance(value, dict):
        return "{" + ",".join("[" + lua(k) + "]=" + lua(v) for k, v in value.items()) + "}"
    if isinstance(value, list):
        return "{" + ",".join(map(lua, value)) + "}"
    return json.dumps(value, ensure_ascii=False)


def check_audio(folder, slots):
    require(folder.is_dir(), f"missing Audio directory: {folder}")
    bad = []
    for slot in sorted(slots):
        path = folder / f"{slot:04}.wav"
        if not path.is_file():
            bad.append(f"{path.name} missing")
            continue
        size = path.stat().st_size
        with path.open("rb") as f:
            header = f.read(44)
        if not (44 < size <= 8 * 1024 * 1024 and size % 2 == 0 and
                header == struct.pack("<4sI8sIHHIIHH4sI", b"RIFF", size - 8, b"WAVEfmt ",
                                      16, 1, 1, 32000, 64000, 2, 16, b"data", size - 44)):
            bad.append(f"{path.name} invalid PCM header or length")
    require(not bad, f"{len(bad)} audio errors, first 10: {', '.join(bad[:10])}")
    print(f"Validated {len(slots)} WAV headers and lengths. Content was not verified.")


def compile_dll(src, dest):
    dest.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([sys.executable, "-m", "ziglang", "cc", "-target", "x86_64-windows-gnu",
                    "-O2", "-shared", "-s", "-Wall", "-Wextra", "-Wno-unused-parameter",
                    src, "-o", str(dest.relative_to(ROOT)), "-lwinmm"], cwd=ROOT, check=True)
    binary = dest.read_bytes()
    pe, = struct.unpack_from("<I", binary, 60)
    require(binary[pe:pe + 6] == b"PE\0\0d\x86", "expected x64 DLL")


def release(audio=None):
    # Only include explicitly mapped WAVs. Never archive a directory recursively.
    files = {"PalVoiceJP/Scripts/" + name: SCRIPTS / name
             for name in (*SOURCES, "pv_map.lua", DLL)}
    files.update({"INSTALL.md": ROOT / "docs/INSTALL.md", "NOTICE.md": ROOT / "NOTICE.md"})
    for name in SOURCES:
        require((SCRIPTS / name).read_bytes() == (ROOT / "src" / name).read_bytes(), name)
    variant = "runtime-only"
    if audio is not None:
        _, slots = routes()
        check_audio(audio, slots)
        variant = "full-ja"
        for slot in sorted(slots):
            path = audio / f"{slot:04}.wav"
            require(path.resolve().parent == audio.resolve(), f"unexpected audio link: {path.name}")
            files["PalVoiceJP/Scripts/Audio/" + path.name] = path
    out = ROOT / "dist" / f"PalVoiceJP-v{VERSION}-win64-{variant}.zip"
    out.parent.mkdir(exist_ok=True)
    with ZipFile(out, "w", ZIP_DEFLATED) as z:
        for entry, source in files.items():
            z.write(source, entry)
    with ZipFile(out) as z:
        require(set(z.namelist()) == set(files) and z.testzip() is None, "archive verification")
    digest = hashlib.sha256(out.read_bytes()).hexdigest()
    out.with_suffix(".zip.sha256").write_text(f"{digest}  {out.name}\n", encoding="ascii")
    print(out.name, digest)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check-audio", type=Path, metavar="DIR", help="only validate a local Audio folder")
    parser.add_argument("--test", action="store_true", help="run mock UE4SS and PCM tests on Windows")
    parser.add_argument("--release", action="store_true", help="package runtime without audio")
    parser.add_argument("--with-audio", type=Path, metavar="DIR",
                        help="with --release, also create a local full ZIP with mapped WAVs")
    args = parser.parse_args()
    if args.with_audio and not args.release:
        parser.error("--with-audio requires --release")
    data, slots = routes()
    print(f"Steam {BUILD}: {len(data['ids'])} dialogue IDs, {len(slots)} WAV slots")
    if args.check_audio:
        if args.release or args.test:
            parser.error("--check-audio runs separately")
        check_audio(args.check_audio, slots)
        return
    SCRIPTS.mkdir(parents=True, exist_ok=True)
    for name in SOURCES:
        (SCRIPTS / name).write_bytes((ROOT / "src" / name).read_bytes())
    (SCRIPTS / "pv_map.lua").write_text("return " + lua(data) + "\n", encoding="utf8", newline="\n")
    compile_dll("src/audio.c", SCRIPTS / DLL)
    if args.test:
        compile_dll("tests/pcm.c", ROOT / "work/pcm.dll")
        for test in ("test_routes", "test_pcm"):
            subprocess.run([sys.executable, "-X", "utf8", f"tests/{test}.py"], cwd=ROOT, check=True)
    if args.release:
        release()
        if args.with_audio:
            release(args.with_audio)


if __name__ == "__main__":
    main()
