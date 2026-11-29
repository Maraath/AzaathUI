import io, re, sys

path = r"D:\ProjectAzaath\tools\drops-reimagine\index.html"
s = io.open(path, encoding="utf-8").read()

css_start = s.index("/* ---------- códice ---------- */")
css_end = s.index("</style>", css_start)

NEW_CSS = r'''/* ---------- códice ---------- */
.codex{position:absolute;left:1384px;top:18px;width:448px;height:928px}
.cframe{position:absolute;inset:0;border:1px solid rgba(226,190,120,.62);background:
 linear-gradient(180deg,#0b1829,#07111f 34%,#050c17 100%);
 box-shadow:0 30px 90px rgba(0,0,0,.78),inset 0 0 0 1px rgba(255,228,170,.05),inset 0 0 80px rgba(18,64,100,.18)}
.cframe:before{content:"";position:absolute;inset:6px;border:1px solid rgba(110,225,255,.07)}
.cframe:after{content:"";position:absolute;left:0;right:0;top:0;height:2px;background:linear-gradient(90deg,transparent,rgba(255,230,175,.75),transparent);box-shadow:0 0 24px rgba(255,220,160,.35)}
.chead{position:absolute;left:0;right:0;top:0;height:66px;display:flex;align-items:center;justify-content:center;gap:11px;
 border-bottom:1px solid rgba(226,190,120,.25);background:linear-gradient(180deg,rgba(34,56,82,.42),rgba(8,18,32,0))}
.chead .crest{width:7px;height:7px;background:#e8c478;transform:rotate(45deg);box-shadow:0 0 12px rgba(232,196,120,.85)}
.chead b{font-family:Cinzel,sans-serif;font-size:12px;letter-spacing:3.4px;color:#f0dcae;font-weight:400}
.chead:after{content:"";position:absolute;left:50%;bottom:-4px;width:6px;height:6px;margin-left:-3px;transform:rotate(45deg);background:#e8c478;box-shadow:0 0 12px rgba(232,196,120,.7)}
.hero{position:absolute;left:0;top:80px;width:448px;height:160px}
.halo{position:absolute;left:50%;top:0;width:190px;height:190px;margin-left:-95px;border-radius:50%;
 background:radial-gradient(circle,var(--qa) 0%,rgba(120,40,200,.06) 52%,transparent 70%);filter:blur(9px)}
.medal{position:absolute;left:50%;top:6px;width:148px;height:148px;margin-left:-74px;padding:6px;border-radius:50%;
 border:1px solid rgba(236,206,146,.8);background:#04070d;z-index:2;
 box-shadow:0 0 46px var(--qa),0 0 0 5px rgba(6,12,22,.9),0 0 0 6px rgba(232,196,120,.2),inset 0 0 24px #000}
.medal:before{content:"";position:absolute;inset:-13px;border-radius:50%;border:1px solid rgba(232,196,120,.16)}
.medal img{width:100%;height:100%;display:block;border-radius:50%;object-fit:cover;border:1px solid rgba(0,0,0,.6)}
.iname{position:absolute;left:28px;right:28px;top:246px;text-align:center;font-family:Cinzel,sans-serif;font-size:23px;line-height:28px;color:#dcbcff;
 text-shadow:0 0 26px rgba(168,85,247,.45),0 2px 4px #000}
.itype{position:absolute;left:0;right:0;top:310px;text-align:center;font-size:12px;letter-spacing:1.7px;text-transform:uppercase;color:#9aadbe}
.tags{position:absolute;left:0;right:0;top:336px;display:flex;justify-content:center;gap:8px}
.tag{height:28px;padding:0 13px;display:flex;align-items:center;font-size:10.5px;letter-spacing:1.3px;text-transform:uppercase;border:1px solid rgba(150,175,200,.2);background:rgba(8,18,30,.7)}
.tag.q{color:#dcbcff;border-color:rgba(168,85,247,.5);background:rgba(88,32,130,.22)}
.tag.g{color:#f1d08a;border-color:rgba(232,196,120,.4)}
.tag.c{color:#8fe6fa;border-color:rgba(110,225,255,.32)}
.sect{position:absolute;left:32px;right:32px}
.sect h4{display:flex;align-items:center;gap:9px;font-family:Cinzel,sans-serif;font-size:12px;letter-spacing:2.3px;font-weight:400;color:#e8c478}
.sect h4:before{content:"";width:7px;height:7px;background:#e8c478;transform:rotate(45deg);box-shadow:0 0 10px rgba(230,193,121,.7)}
.sect h4:after{content:"";flex:1;height:1px;background:linear-gradient(90deg,rgba(232,196,120,.32),transparent)}
.stats{top:384px}
.sbox{margin-top:10px;border:1px solid rgba(120,160,190,.14);background:linear-gradient(180deg,rgba(10,26,44,.72),rgba(5,12,22,.7));padding:4px 16px}
.stat{display:flex;align-items:center;justify-content:space-between;height:30px;border-bottom:1px solid rgba(120,160,190,.075);font-size:13.5px;color:#d3dfe9}
.stat:last-child{border-bottom:0}
.stat b{color:#f3d79b;font-weight:600}
.stat em{font-style:normal;font-size:10px;letter-spacing:1.1px;color:#8197a9}
.stat .up{color:#6fe08a;font-size:11px;letter-spacing:.5px}
.sources{top:566px}
.srcrow{position:relative;display:flex;align-items:center;gap:12px;height:50px;margin-top:8px;padding:0 12px;border:1px solid rgba(140,170,200,.12);background:rgba(8,20,34,.55)}
.srcrow .si{width:28px;height:28px;flex:none;display:flex;align-items:center;justify-content:center;color:#7fd0e6;border:1px solid rgba(120,200,225,.25);border-radius:50%;background:rgba(10,40,60,.4)}
.srcrow .sx b{display:block;font-size:13.5px;font-weight:600;color:#dbe7f1;line-height:16px}
.srcrow .sx span{display:block;font-size:9.5px;letter-spacing:.9px;color:#7a90a3;text-transform:uppercase;line-height:12px}
.srcrow .sch{margin-left:auto;font-family:PTB;font-size:15px;color:#f1d08a}
.srcrow .pin{width:28px;height:28px;display:flex;align-items:center;justify-content:center;color:#8fb6c9;border:1px solid rgba(140,170,200,.16);margin-left:4px}
.flavor{position:absolute;left:40px;right:40px;top:772px;text-align:center;font-family:Fell,serif;font-style:italic;font-size:13px;line-height:17px;color:#93a6b8}
.actions{position:absolute;left:30px;right:30px;bottom:26px;display:flex;gap:8px}
.btn{height:50px;display:flex;align-items:center;justify-content:center;gap:9px;border:1px solid transparent;font-family:Cinzel,sans-serif;font-size:11px;letter-spacing:1.5px;text-transform:uppercase}
.btn.gold{flex:1;color:#ffe9b8;border-color:rgba(240,217,166,.85);background:linear-gradient(180deg,#8a5f22,#54350f);box-shadow:0 0 24px rgba(230,193,121,.22),inset 0 1px 0 rgba(255,234,190,.35)}
.btn.dark{width:142px;color:#c3d3df;border-color:rgba(150,180,210,.22);background:linear-gradient(180deg,rgba(20,38,58,.8),rgba(8,18,30,.9))}
.btn.star{width:50px;color:#e8c478;border-color:rgba(232,196,120,.35);background:rgba(30,22,10,.5);font-size:16px}
'''

s = s[:css_start] + NEW_CSS + s[css_end:]

html_start = s.index('    <div class="codex" id="codex">')
end_marker = "\n  </div>\n</div>\n\n<script>"
html_end = s.index(end_marker, html_start)

NEW_HTML = r'''    <div class="codex" id="codex">
      <div class="cframe"></div>
      <div class="chead"><span class="crest"></span><b>CÓDICE DA RELÍQUIA</b></div>

      <div class="hero">
        <div class="halo"></div>
        <div class="medal"><img src="icons/inv_helmet_69.jpg" alt=""></div>
      </div>
      <div class="iname">Capacete das<br>Dez Tempestades</div>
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
          <div class="si"><svg width="15" height="15"><use href="#i-pin"/></svg></div>
          <div class="sx"><b>Pântano Viscoso</b><span>Zona</span></div>
          <div class="pin"><svg width="14" height="14"><use href="#i-pin"/></svg></div>
        </div>
        <div class="srcrow">
          <div class="si"><svg width="15" height="15"><use href="#i-banner"/></svg></div>
          <div class="sx"><b>Covil da Onyxia</b><span>Raide · 40</span></div>
          <div class="pin"><svg width="14" height="14"><use href="#i-pin"/></svg></div>
        </div>
        <div class="srcrow" style="border-color:rgba(168,85,247,.3)">
          <div class="si" style="color:#c9a2ff;border-color:rgba(168,85,247,.4);background:rgba(70,25,110,.35)"><svg width="15" height="15"><use href="#i-skull"/></svg></div>
          <div class="sx"><b>Onyxia</b><span>Chefe · Fase 2</span></div>
          <div class="sch">11%</div>
        </div>
      </div>

      <div class="flavor">«O trovão ainda dorme sob o metal.»</div>

      <div class="actions">
        <div class="btn gold"><svg width="16" height="16"><use href="#i-cube"/></svg>Provador 3D</div>
        <div class="btn dark"><svg width="14" height="14"><use href="#i-link"/></svg>Chat</div>
        <div class="btn star">★</div>
      </div>
    </div>'''

s = s[:html_start] + NEW_HTML + s[html_end:]

# remove particle script (no #sparks anymore)
sp_start = s.index("// partículas do herói")
sp_end = s.index("sp.innerHTML = html;", sp_start) + len("sp.innerHTML = html;")
s = s[:sp_start] + "" + s[sp_end:]

io.open(path, "w", encoding="utf-8").write(s)
print("ok", len(s))
