# -*- coding: utf-8 -*-
"""Executa o Tutorial.lua no stub do cliente (lupa) para achar erros."""
import os
import sys

import lupa

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(ROOT))

L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.globals().STUB_PATH = os.path.join(REPO, "tools", "drops-espolio", "stub.lua")
L.globals().LOCALE_PATH = os.path.join(REPO, "AzaathUI", "Modules", "Config", "Locale.lua")
L.globals().TUT_PATH = os.path.join(REPO, "AzaathUI", "Modules", "Config", "Tutorial.lua")

with open(os.path.join(ROOT, "harness.lua"), encoding="utf-8") as f:
    src = f.read()

try:
    L.execute(src)
    T = L.eval("_G.Azaath.ConfigUI.TUT")
    n = int(L.eval("#_G.Azaath.ConfigUI.TUT.pages"))
    for i in range(1, n + 1):
        T.Show(i, True)
    # variantes: aplica cada opcao (troca de skin/layout/placas/mochila)
    for key, values in (("bars", ("az", "split", "blizzard")),
                        ("plates", ("auto", "azaath", "zerker", "minimal")),
                        ("frames", ("modern", "bdo", "blizzard")),
                        ("bag", ("azaath", "classic")),
                        ("openmode", ("camera", "panel", "bags"))):
        for v in values:
            L.execute("local T=_G.Azaath.ConfigUI.TUT; for i,p in ipairs(T.pages) do "
                      "if p.def.key=='%s' then T.Choose(p,'%s') end end" % (key, v))
    # ingles
    L.execute("_G.Azaath.db.config.lang='enUS'")
    T.Localize()
    L.execute("_G.Azaath.db.config.lang='ptBR'")
    T.Localize()
    T.Show(1, True)
except Exception as e:
    print("ERRO:")
    print(e)
    sys.exit(1)

win = L.eval("_G.Azaath.ConfigUI.TUT.win")
print("janela:", win is not None, "tamanho:", win.w, win.h)
print("paginas:", n, "grupos:", L.eval("#(_G.Azaath.ConfigUI.TUT.railGroups or {})"))
print("OK: montou, navegou por todas as paginas, aplicou variantes e trocou idioma")
