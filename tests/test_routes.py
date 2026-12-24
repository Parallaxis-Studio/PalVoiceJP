"""Test the generated mapping and the actual runtime in an offline Lua VM."""
from pathlib import Path
import os
import sys
import tempfile
import wave

from lupa.lua54 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from build import SCRIPTS, routes, check_audio

data, slots = routes()
assert len(data["ids"]) == 153 and slots == set(range(1, 571))
victor = [r for r in data["ids"].values() if r["actor"] == "SnowBoss"]
assert len(victor) == 27
for lang in ("ja", "zh"):
    assert {i for r in victor for i in r[lang] if i} == set(range(489, 571))
    old = {i for r in data["ids"].values() if r["actor"] != "SnowBoss" for i in r[lang] if i}
    assert old <= set(range(1, 489))
    assert len(old) == {"ja": 454, "zh": 461}[lang]
os.chdir(SCRIPTS)
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("package.path='./?.lua;'..package.path; db=require('pv_map'); M=require('pv_core')")
db = lua.globals().db
assert db.build == data["build"]
for name, actor in data["names"].items():
    assert db.names[name] == actor
for key, row in data["ids"].items():
    r = db.ids[key]
    assert r.actor == row["actor"]
    for lang, locale in (("ja", "ja"), ("zh", "zh-Hans")):
        paragraphs = row[lang + "p"]
        for page, slot in enumerate(row[lang]):
            hits, mode = lua.globals().M.route(r, locale, lua.table_from(paragraphs), page)
            assert mode == lang and list(hits.values()) == ([slot] if slot else [])
        expanded = [p for p in paragraphs for _ in range(2)]
        if expanded == row["jap"] or expanded == row["zhp"]:
            continue
        played = []
        for page in range(len(expanded)):
            hits, mode = lua.globals().M.route(r, locale, lua.table_from(expanded), page)
            assert mode == "paragraph-partition"
            played.extend(hits[i] for i in range(1, len(hits) + 1))
        assert played == [v for v in row[lang] if v]
lua.execute((ROOT / "tests/events.lua").read_text(encoding="utf8"))
print("PASS dialogue mapping, page transitions and simulated UE4SS callbacks")

with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    p = folder / "0001.wav"
    for bad in (None, b"invalid"):
        if bad:
            p.write_bytes(bad)
        try:
            check_audio(folder, {1})
        except ValueError as exc:
            assert "0001.wav" in str(exc)
        else:
            raise AssertionError("invalid audio accepted")
    with wave.open(str(p), "wb") as f:
        f.setparams((1, 2, 32000, 3200, "NONE", "none"))
        f.writeframes(bytes(6400))
    check_audio(folder, {1})
