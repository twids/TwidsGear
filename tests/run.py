"""Run with uv run --python 3.12 --with lupa python tests/run.py [addon path]."""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime

TESTS = Path(__file__).resolve().parent
ADDON = Path(sys.argv[1]) if len(sys.argv) > 1 else TESTS.parent


def load():
    lua = LuaRuntime(unpack_returned_tuples=True)
    env = lua.globals()
    env.Gear = lua.table()
    lua.execute((TESTS / "FakeWoW.lua").read_text(encoding="utf-8"), name="@FakeWoW.lua")
    manifest = (ADDON / "TwidsGear.toc").read_text(encoding="utf-8-sig")
    assert "## Interface: 16001" in manifest and "## SavedVariablesPerCharacter: TwidsGearDB" in manifest
    for entry in manifest.splitlines():
        if entry.endswith(".lua"):
            path = ADDON / entry
            lua.execute(path.read_text(encoding="utf-8-sig"), "TwidsGear", env.Gear, name="@" + entry)
    lua.execute((TESTS / "Tests.lua").read_text(encoding="utf-8"), name="@Tests.lua")
    return lua


if __name__ == "__main__":
    scenarios = sorted(load().globals().tests.keys())
    failed = []
    for case in scenarios:
        runtime = load()
        try:
            runtime.globals().tests[case]()
            print("PASS", case)
        except Exception as exc:
            failed.append(case)
            print("FAIL", case, exc)
            print(*runtime.globals().wow.chat.values(), sep="\n")
    print(f"{len(scenarios) - len(failed)}/{len(scenarios)} scenarios passed for {ADDON}")
    sys.exit(bool(failed))
