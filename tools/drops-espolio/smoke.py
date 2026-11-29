# -*- coding: utf-8 -*-
import os, sys, traceback
import lupa

ROOT = os.path.dirname(os.path.abspath(__file__))
MODULES = os.path.join(ROOT, "..", "..", "AzaathUI", "Modules")
L = lupa.LuaRuntime(unpack_returned_tuples=True)

# 1) stub
env = L.execute(open(os.path.join(ROOT, "stub.lua"), encoding="utf-8").read())
for k, v in env.items():
    L.globals()[k] = v

Azaath = env["Azaath"]
# 2) módulos (mesma ordem do .toc: ItemCard antes de SheetDrops)
for mod in ("ItemCard", "SheetDrops"):
    src = open(os.path.join(MODULES, mod + ".lua"), encoding="utf-8").read()
    chunk = L.eval('function(src, name) return assert(load(src, name)) end')(src, mod + ".lua")
    chunk("AzaathUI", Azaath)

M = Azaath.GetModule(Azaath, "SheetDrops")

# 3) build + refresh
L.execute('''
function boot(Azaath, M)
    local page = CreateFrame("Frame", "AzaathUISheet", UIParent)
    local ok, err = xpcall(function() M:BuildPage(page, 1840, 930); M:Refresh() end, debug.traceback)
    if not ok then error(err, 0) end
    return page
end
''')
try:
    page = L.globals().boot(Azaath, M)
    print("build/refresh OK")
except lupa.LuaError as e:
    print("BOOT ERROR:", e)
    sys.exit(1)

# 4) clica em todos os botões com OnClick
L.execute('''
function walk(f, out, depth)
    if depth > 8 then return end
    local kids = f.children or {}
    for _, c in ipairs(kids) do
        if c.scripts and c.scripts.OnClick then out[#out + 1] = c end
        walk(c, out, depth + 1)
    end
end
function clickAll(page)
    local list = {}
    walk(page, list, 0)
    local ok, fail = 0, 0
    for i, b in ipairs(list) do
        local good, err = pcall(b.scripts.OnClick, b)
        if good then ok = ok + 1 else fail = fail + 1; print("CLICK ERR " .. tostring(err)) end
    end
    return ok, fail
end
''')
try:
    ok, fail = L.globals().clickAll(page)
    print("clicks ok=%d fail=%d" % (ok, fail))
except lupa.LuaError as e:
    print("CLICK LOOP ERROR:", e)

# 5) OnUpdate do frame de eventos
try:
    L.execute('''
        local function findEv(f, depth)
            if depth > 8 then return nil end
            for _, c in ipairs(f.children or {}) do
                if c.scripts and c.scripts.OnUpdate then return c end
                local r = findEv(c, depth + 1)
                if r then return r end
            end
        end
        local ev = findEv(UIParent, 0)
        for i = 1, 20 do if ev and ev.scripts.OnUpdate then ev.scripts.OnUpdate(ev, 0.05) end end
    ''')
    print("OnUpdate OK")
except lupa.LuaError as e:
    print("UPDATE ERROR:", e)

# 6) eventos extras
try:
    L.execute(open(os.path.join(ROOT, "tests.lua"), encoding="utf-8").read())
    errs = L.globals().runExtra(page)
    print("extras errs=%s" % errs)
except lupa.LuaError as e:
    print("EXTRA ERROR:", e)

print("done")
