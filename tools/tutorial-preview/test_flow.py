# -*- coding: utf-8 -*-
import os
import lupa

ROOT = r"D:\ProjectAzaath"
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.globals().STUB_PATH = os.path.join(ROOT, "tools", "drops-espolio", "stub.lua")
L.globals().LOCALE_PATH = os.path.join(ROOT, "AzaathUI", "Modules", "Config", "Locale.lua")
L.globals().TUT_PATH = os.path.join(ROOT, "AzaathUI", "Modules", "Config", "Tutorial.lua")
L.execute(open(os.path.join(ROOT, "tools", "tutorial-preview", "harness.lua"), encoding="utf-8").read())
try:
    L.execute("""
local T = _G.Azaath.ConfigUI.TUT
T.Show(14, true)
local cam = T.pages[14]
assert(_G.Azaath.db.actioncam.enabled == false, 'cam deveria comecar desligada')
assert(T.camForced == true, 'regra de cam desligada nao marcada')
cam.switch:GetScript('OnClick')(cam.switch)
assert(_G.Azaath.db.actioncam.enabled == true, 'cam nao ligou')
assert(T.camForced == false, 'camForced nao limpou ao ligar')
cam.switch:GetScript('OnClick')(cam.switch)
assert(_G.Azaath.db.actioncam.enabled == false, 'cam nao desligou')
assert(_G.GetBindingKey('AZAATH_MOUSELOOK') == nil, 'mouse look nao deveria ter tecla padrao')
cam.keyBtn:GetScript('OnClick')(cam.keyBtn)
cam.keyBtn:GetScript('OnKeyDown')(cam.keyBtn, 'K')
assert(_G.GetBindingKey('AZAATH_MOUSELOOK') == 'K', 'tecla do mouse look nao mudou')
T.Show(17, true)
assert(T.pages[17].rows[6].key:GetText() == 'K', 'atalho nao refletiu a tecla')
T.Show(14, true)
cam.keyBtn:GetScript('OnClick')(cam.keyBtn)
cam.keyBtn:GetScript('OnKeyDown')(cam.keyBtn, 'BACKSPACE')
assert(_G.GetBindingKey('AZAATH_MOUSELOOK') == nil, 'backspace nao removeu')
_G.Azaath.db.actioncam.enabled = true
_G.Azaath:GetModule('Tutorial').Open()
assert(_G.Azaath.db.actioncam.enabled == false, 'abrir o tutorial nao desligou a cam')
T.Show(13, true)
local p = T.pages[13]
local s = p.cards[1].sw
local before = _G.Azaath.db.compass.enabled
s:GetScript('OnClick')(s)
assert(_G.Azaath.db.compass.enabled ~= before, 'switch nao alternou')
T.Show(16, true)
local q = T.pages[16]
local seg = q.rows[1].seg.btns[2]
seg:GetScript('OnClick')(seg)
assert(_G.Azaath.db.actionbars.enabled == false, 'modulo nao desligou')
T.Show(11, true)
local b = T.pages[11]
T.Choose(b, 'classic')
assert(_G.Azaath.db.inventory.style == 'classic', 'mochila nao mudou')
assert(T.reload == true, 'reload pendente nao marcado')
T.Show(18, true)
T.pages[18].Refresh()
assert(T.pages[18].finish.text:GetText() ~= '', 'botao final vazio')
T.pages[18].finish:GetScript('OnClick')(T.pages[18].finish)
assert(_G.RELOADED == true, 'nao recarregou')
""")
    print("OK: interruptores, segmentos, variantes, resumo e conclusao")
except Exception as e:
    print("ERRO:", e)
