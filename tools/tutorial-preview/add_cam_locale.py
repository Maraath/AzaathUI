# -*- coding: utf-8 -*-
p = r"D:\ProjectAzaath\AzaathUI\Modules\Config\Locale.lua"
s = open(p, encoding="utf-8").read()

s = s.replace('P["tut.p.welcome.chip1"] = "17 capítulos"', 'P["tut.p.welcome.chip1"] = "18 capítulos"')
s = s.replace('E["tut.p.welcome.chip1"] = "17 chapters"', 'E["tut.p.welcome.chip1"] = "18 chapters"')

pt = '''P["tut.ch.actioncam"]   = "Câmera Action"

-- Câmera Action ---------------------------------------------------------------
P["tut.p.actioncam.kick"]  = "A LUTA"
P["tut.p.actioncam.title"] = "Câmera Action: o mouse no seu controle"
P["tut.p.actioncam.sub"]   = "Ligue ou desligue aqui mesmo, sem sair do tutorial."
P["tut.p.actioncam.body"]  = "A Câmera Action aproxima a câmera do ombro e deixa o mouse comandar o olhar. É ótima para combate, mas atrapalha quando você precisa clicar em janelas. Por isso o tutorial começa com ela desligada — e você escolhe o que fica valendo depois."
P["tut.p.actioncam.b1"]    = "V segura ou alterna o mouse look: a câmera gira com o mouse."
P["tut.p.actioncam.b2"]    = "F interage com o alvo mirado, sem clique."
P["tut.p.actioncam.b3"]    = "G abre o menu radial; as teclas podem ser trocadas no jogo."
P["tut.p.actioncam.tip"]   = "O ajuste fino (ombro, mira, sensibilidade, física e menu radial) fica em /azaath > Câmera & Ação."
P["tut.cam.name"]          = "Câmera Action"
P["tut.cam.on"]            = "Ligada"
P["tut.cam.off"]           = "Desligada"
P["tut.cam.rule"]          = "Regra do tutorial: a Câmera Action começa desligada para você navegar com o mouse livre."
P["tut.cam.note"]          = "Ligue quando quiser: o mouse só é preso enquanto você usa o mouse look (V)."
P["tut.cam.forced"]        = "Desligada automaticamente ao abrir o tutorial para o mouse ficar livre."
P["tut.cam.keys"]          = "Teclas da Câmera Action"
P["tut.cam.k1"]            = "Mouse look: segure ou alterne e a câmera segue o mouse."
P["tut.cam.k2"]            = "Interagir com o alvo mirado, sem clicar."
P["tut.cam.k3"]            = "Menu radial (segure)."
P["tut.cam.panel"]         = "Abrir painel /azaath"
'''

en = '''E["tut.ch.actioncam"]   = "Action Camera"

E["tut.p.actioncam.kick"]  = "THE FIGHT"
E["tut.p.actioncam.title"] = "Action Camera: your mouse, your call"
E["tut.p.actioncam.sub"]   = "Turn it on or off right here, without leaving the tutorial."
E["tut.p.actioncam.body"]  = "The Action Camera pulls the camera to your shoulder and lets the mouse steer your view. It shines in combat but gets in the way when you need to click windows. That is why the tutorial starts with it off — and you choose what stays afterwards."
E["tut.p.actioncam.b1"]    = "V holds or toggles mouse look: the camera follows your mouse."
E["tut.p.actioncam.b2"]    = "F interacts with the targeted object, no clicking."
E["tut.p.actioncam.b3"]    = "G opens the radial menu; keys can be rebound in game."
E["tut.p.actioncam.tip"]   = "Fine tuning (shoulder, reticle, sensitivity, physics and radial menu) lives in /azaath > Camera & Action."
E["tut.cam.name"]          = "Action Camera"
E["tut.cam.on"]            = "On"
E["tut.cam.off"]           = "Off"
E["tut.cam.rule"]          = "Tutorial rule: the Action Camera starts off so you can navigate with a free mouse."
E["tut.cam.note"]          = "Turn it on whenever you like: the mouse is only captured while mouse look (V) is active."
E["tut.cam.forced"]        = "Turned off automatically when the tutorial opens, so the mouse stays free."
E["tut.cam.keys"]          = "Action Camera keys"
E["tut.cam.k1"]            = "Mouse look: hold or toggle and the camera follows the mouse."
E["tut.cam.k2"]            = "Interact with the targeted object, no clicking."
E["tut.cam.k3"]            = "Radial menu (hold)."
E["tut.cam.panel"]         = "Open /azaath panel"
'''

s = s.replace('P["tut.ch.finish"]      = "Conclusão"\n', 'P["tut.ch.finish"]      = "Conclusão"\n' + pt)
s = s.replace('E["tut.ch.finish"]      = "Summary"\n', 'E["tut.ch.finish"]      = "Summary"\n' + en)

open(p, "w", encoding="utf-8").write(s)
print("ok")
