import io

p = r"D:\ProjectAzaath\tools\drops-reimagine\index.html"
s = io.open(p, encoding="utf-8").read()

css_start = s.index("/* ---------- códice ---------- */")
css_end = s.index("</style>", css_start)

CSS = r'''/* ---------- códice ---------- */
.codex{position:absolute;left:1384px;top:18px;width:448px;height:928px;filter:drop-shadow(0 24px 46px rgba(0,0,0,.55))}
.cpage{position:absolute;inset:0;background:url(assets/codex_card.png) 0 0/100% 100% no-repeat;z-index:1}
.sealglow{position:absolute;left:50%;top:104px;width:180px;height:180px;margin-left:-90px;border-radius:50%;z-index:2;
 background:radial-gradient(circle,rgba(168,85,247,.34),rgba(120,40,200,.06) 55%,transparent 72%);filter:blur(8px)}
.seal{position:absolute;left:50%;top:116px;width:96px;height:96px;margin-left:-48px;border-radius:50%;z-index:3;padding:4px;
 border:1px solid rgba(238,210,150,.9);background:#04070d;box-shadow:0 0 34px rgba(168,85,247,.45),0 0 0 4px rgba(6,12,22,.9),0 0 0 5px rgba(232,196,120,.28)}
.seal img{width:100%;height:100%;border-radius:50%;object-fit:cover;display:block;filter:saturate(1.08) contrast(1.06)}
.pname{position:absolute;left:62px;right:62px;top:214px;height:48px;display:flex;align-items:center;justify-content:center;text-align:center;z-index:3;
 font-family:Cinzel,sans-serif;font-size:16.5px;line-height:18px;color:#241304;text-shadow:0 1px 0 rgba(255,242,205,.55),0 -1px 0 rgba(0,0,0,.35)}
.itype{position:absolute;left:30px;right:30px;top:308px;text-align:center;font-size:12px;letter-spacing:1.8px;text-transform:uppercase;color:#9fb0c0;z-index:3}
.tags{position:absolute;left:0;right:0;top:332px;display:flex;justify-content:center;gap:8px;z-index:3}
.tag{height:28px;padding:0 12px;display:flex;align-items:center;font-size:11px;letter-spacing:1.2px;text-transform:uppercase;border:1px solid rgba(150,175,200,.2);background:rgba(8,18,30,.75)}
.tag.q{color:#dcbcff;border-color:rgba(168,85,247,.5);background:rgba(88,32,130,.25)}
.tag.g{color:#f1d08a;border-color:rgba(232,196,120,.4)}
.tag.c{color:#8fe6fa;border-color:rgba(110,225,255,.32)}
.sect{position:absolute;left:34px;right:34px;z-index:3}
.sect h4{display:flex;align-items:center;gap:8px;font-family:Cinzel,sans-serif;font-size:12px;letter-spacing:2.1px;font-weight:400;color:#e8c478}
.sect h4:before{content:"";width:6px;height:6px;background:#e8c478;transform:rotate(45deg);box-shadow:0 0 10px rgba(230,193,121,.7)}
.sect h4:after{content:"";flex:1;height:1px;background:linear-gradient(90deg,rgba(232,196,120,.32),transparent)}
.stats{top:386px}
.sbox{margin-top:9px;border:1px solid rgba(120,160,190,.14);background:linear-gradient(180deg,rgba(10,26,44,.7),rgba(5,12,22,.7));padding:4px 14px}
.stat{display:flex;align-items:center;justify-content:space-between;height:28px;border-bottom:1px solid rgba(120,160,190,.07);font-size:13.5px;color:#d3dfe9}
.stat:last-child{border-bottom:0}
.stat em{font-style:normal;font-size:10px;letter-spacing:1px;color:#8197a9}
.stat .up{color:#6fe08a;font-size:11px}
.sources{top:552px}
.srcrow{position:relative;display:flex;align-items:center;gap:10px;height:46px;margin-top:7px;padding:0 11px;border:1px solid rgba(140,170,200,.12);background:rgba(8,20,34,.55)}
.srcrow .si{width:26px;height:26px;flex:none;display:flex;align-items:center;justify-content:center;color:#7fd0e6;border:1px solid rgba(120,200,225,.25);border-radius:50%;background:rgba(10,40,60,.4)}
.srcrow .sx b{display:block;font-size:13px;font-weight:600;color:#dbe7f1;line-height:15px}
.srcrow .sx span{display:block;font-size:9.5px;letter-spacing:.8px;color:#7a90a3;text-transform:uppercase;line-height:11px}
.srcrow .sch{margin-left:auto;font-family:PTB;font-size:14.5px;color:#f1d08a}
.srcrow .pin{width:26px;height:26px;display:flex;align-items:center;justify-content:center;color:#8fb6c9;border:1px solid rgba(140,170,200,.16);margin-left:4px}
.lore{position:absolute;left:38px;right:38px;top:740px;text-align:center;z-index:3;font-family:Fell,serif;font-style:italic;font-size:12.5px;line-height:16px;color:#93a6b8}
.meta{position:absolute;left:34px;right:34px;top:794px;text-align:center;z-index:3;font-size:9.5px;letter-spacing:1.5px;color:#6f8598;text-transform:uppercase}
.actions{position:absolute;left:26px;right:26px;bottom:52px;display:flex;gap:8px;z-index:4}
.btn{height:48px;display:flex;align-items:center;justify-content:center;gap:8px;border:1px solid transparent;font-family:Cinzel,sans-serif;font-size:11px;letter-spacing:1.4px;text-transform:uppercase}
.btn.gold{flex:1;color:#ffe9b8;border-color:rgba(240,217,166,.9);background:linear-gradient(180deg,#9a6a27,#5a3a12);box-shadow:0 0 22px rgba(230,193,121,.28),inset 0 1px 0 rgba(255,234,190,.4)}
.btn.dark{width:138px;color:#c3d3df;border-color:rgba(150,180,210,.24);background:linear-gradient(180deg,rgba(20,38,58,.85),rgba(8,18,30,.92))}
.btn.star{width:48px;color:#e8c478;border-color:rgba(232,196,120,.4);background:rgba(30,22,10,.6);font-size:15px}
'''

s = s[:css_start] + CSS + s[css_end:]

html_start = s.index('    <div class="codex" id="codex">')
end_marker = "\n  </div>\n</div>\n\n<script>"
html_end = s.index(end_marker, html_start)

HTML = r'''    <div class="codex" id="codex">
      <div class="cpage"></div>
      <div class="sealglow"></div>
      <div class="seal"><img src="icons/inv_helmet_69.jpg" alt=""></div>
      <div class="pname">Capacete das Dez Tempestades</div>
      <div class="itype">Cabeça · Placa</div>
      <div class="tags">
        <div class="tag q">Épico</div>
        <div class="tag g">iLvl 76</div>
        <div class="tag c">Nv. 60</div>
      </div>

      <div class="sect stats">
        <h4>ATRIBUTOS DA RELÍQUIA</h4>
        <div class="sbox">
          <div class="stat"><span>+28 Força</span><span class="up">+2</span></div>
          <div class="stat"><span>+21 Vigor</span></div>
          <div class="stat"><span>+2% Acerto crítico</span></div>
          <div class="stat"><span>Armadura 1.008</span><em>Placa</em></div>
        </div>
      </div>

      <div class="sect sources">
        <h4>ONDE OBTER</h4>
        <div class="srcrow">
          <div class="si"><svg width="14" height="14"><use href="#i-pin"/></svg></div>
          <div class="sx"><b>Pântano Viscoso</b><span>Zona</span></div>
          <div class="pin"><svg width="13" height="13"><use href="#i-pin"/></svg></div>
        </div>
        <div class="srcrow">
          <div class="si"><svg width="14" height="14"><use href="#i-banner"/></svg></div>
          <div class="sx"><b>Covil da Onyxia</b><span>Raide · 40</span></div>
          <div class="pin"><svg width="13" height="13"><use href="#i-pin"/></svg></div>
        </div>
        <div class="srcrow" style="border-color:rgba(168,85,247,.3)">
          <div class="si" style="color:#c9a2ff;border-color:rgba(168,85,247,.4);background:rgba(70,25,110,.35)"><svg width="14" height="14"><use href="#i-skull"/></svg></div>
          <div class="sx"><b>Onyxia</b><span>Chefe · Fase 2</span></div>
          <div class="sch">11%</div>
        </div>
      </div>

      <div class="lore">«O trovão ainda dorme sob o metal.»</div>
      <div class="meta">3 fontes · 1 chefe · dados locais</div>

      <div class="actions">
        <div class="btn gold"><svg width="15" height="15"><use href="#i-cube"/></svg>Provador 3D</div>
        <div class="btn dark"><svg width="13" height="13"><use href="#i-link"/></svg>Chat</div>
        <div class="btn star">★</div>
      </div>
    </div>'''

s = s[:html_start] + HTML + s[html_end:]
io.open(p, "w", encoding="utf-8").write(s)
print("ok", len(s))
