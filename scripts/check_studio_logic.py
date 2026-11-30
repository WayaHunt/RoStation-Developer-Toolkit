#!/usr/bin/env python3
"""Check the shared Lua syntax subset and execute exact embedded WorldLab logic.

Requires liblua5.4. This is not a Roblox Studio/Luau runtime test. No Roblox APIs
are invoked. Lua is used because the source deliberately uses their shared
syntax subset; Studio APIs, rendering, physics and undo still need Studio QA.
"""
import ctypes
import ctypes.util
import json
from pathlib import Path
import random
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "mcp"))
from scenario import simulate_scenario, rank_single_failures


def literal(value):
    if isinstance(value, dict):
        return "{" + ",".join("[" + literal(k) + "]=" + literal(v) for k, v in value.items()) + "}"
    if isinstance(value, list):
        return "{" + ",".join(literal(v) for v in value) + "}"
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


class Lua:
    def __init__(self):
        lib = ctypes.util.find_library("lua5.4")
        if not lib:
            raise RuntimeError("liblua5.4 is not installed. Run Studio checks instead; no syntax check was performed.")
        self.lib = ctypes.CDLL(lib)
        self.lib.luaL_newstate.restype = ctypes.c_void_p
        self.lib.luaL_openlibs.argtypes = [ctypes.c_void_p]
        self.lib.lua_close.argtypes = [ctypes.c_void_p]
        self.lib.luaL_loadbufferx.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_char_p, ctypes.c_char_p]
        self.lib.luaL_loadbufferx.restype = ctypes.c_int
        self.lib.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_longlong, ctypes.c_void_p]
        self.lib.lua_pcallk.restype = ctypes.c_int
        self.lib.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.POINTER(ctypes.c_size_t)]
        self.lib.lua_tolstring.restype = ctypes.c_char_p
        self.lib.lua_settop.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.state = self.lib.luaL_newstate()
        self.lib.luaL_openlibs(self.state)

    def run(self, text, name, execute=True):
        data = text.encode("utf-8")
        result = self.lib.luaL_loadbufferx(self.state, data, len(data), name.encode(), None)
        if not result and execute:
            result = self.lib.lua_pcallk(self.state, 0, 0, 0, 0, None)
        if result:
            message = self.lib.lua_tolstring(self.state, -1, None)
            self.lib.lua_settop(self.state, 0)
            raise AssertionError(message.decode("utf-8", errors="replace"))
        self.lib.lua_settop(self.state, 0)

    def close(self):
        self.lib.lua_close(self.state)


def main():
    plugin = (ROOT / "Plugin.luau").read_text(encoding="utf-8")
    lua = Lua()
    try:
        lua.run(plugin, "Plugin.luau", execute=False)
        print("Bundled Plugin.luau: shared-subset syntax compiled (not Roblox runtime)")
        for path in sorted((ROOT / "studio").glob("*.luau")):
            lua.run(path.read_text(encoding="utf-8"), path.name, execute=False)
            print(f"{path.name}: shared-subset syntax compiled")
        engine = plugin.split("-- BEGIN WHAT_IF_ENGINE", 1)[1].split("-- END WHAT_IF_ENGINE", 1)[0]
        engine = engine.replace("local WorldLab = {}", "WorldLab = {}", 1)
        lua.run(engine, "embedded-world-engine")
        lua.run('''
function same(a,b,path)
    if type(a) ~= type(b) then error(path..": type mismatch "..type(a).." / "..type(b)) end
    if type(a) ~= "table" then
        if a ~= b then error(path..": value mismatch "..tostring(a).." / "..tostring(b)) end
        return
    end
    for k,v in pairs(a) do same(v,b[k],path.."."..tostring(k)) end
    for k in pairs(b) do if a[k] == nil then error(path..": missing "..tostring(k)) end end
end
''', "deep-assertion")
        demo = json.loads((ROOT / "examples" / "world-demo.json").read_text(encoding="utf-8"))
        cases = [(demo, []), (demo, ["grid"]), (demo, ["grid", "backup"]), (demo, ["fuel", "grid"])]
        randomizer = random.Random(1977)
        for number in range(28):
            count = randomizer.randint(3, 24)
            systems = []
            for index in range(count):
                systems.append({"id": f"s{index:02}", "name": f"System {index}",
                                "enabled": randomizer.random() > .12,
                                "provides": randomizer.sample([f"cap{n}" for n in range(8)], randomizer.randint(0, 3)),
                                "requires": randomizer.sample([f"cap{n}" for n in range(8)], randomizer.randint(0, 3))})
            failures = randomizer.sample([s["id"] for s in systems], min(count, randomizer.randint(0, 4)))
            cases.append(({"schema": "rostation.world.v1", "systems": systems}, failures))
        # Dense cycles exercise bounded causal tracing and alternative providers.
        caps = [f"c{n}" for n in range(16)]
        dense = {"schema": "rostation.world.v1", "systems": [
            {"id": f"s{n:02}", "provides": caps, "requires": caps} for n in range(48)]}
        cases.append((dense, []))
        for index, (world, failures) in enumerate(cases):
            expected = simulate_scenario(world, failures)
            lua.run(f"same(WorldLab.simulate({literal(world)},{literal(failures)}),{literal(expected)},'case{index}')", f"world-parity-{index}")
            expected_ranking = rank_single_failures(world)
            lua.run(f"same(WorldLab.rank({literal(world)}),{literal(expected_ranking)},'ranking{index}')", f"ranking-parity-{index}")
        print(f"Exact embedded WorldLab matches Python for {len(cases)} simulations and {len(cases)} failure rankings")
    finally:
        lua.close()


if __name__ == "__main__":
    main()
