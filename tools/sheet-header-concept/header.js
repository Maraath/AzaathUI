/* Monta os dois conceitos de menu superior em HTML.
   Uso: <div data-kind="a" data-active="MASMORRAS"></div>  */
(function () {
  const TABS = ["SANTUÁRIO", "GRIMÓRIO", "TALENTOS", "OFÍCIOS", "DROPS", "MASMORRAS",
    "REPUTAÇÃO", "PERÍCIAS", "GLADIADOR", "TESOURO", "CRÔNICAS"];

  const ICO = {
    win: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.15" stroke-linecap="round" stroke-linejoin="round"><rect x="5.7" y="3.1" width="7.2" height="7.2" rx="0.8"/><path d="M3.1 6.1v5.5a1.2 1.2 0 0 0 1.2 1.2h5.5"/></svg>',
    close: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.15" stroke-linecap="round"><path d="M3.5 3.5l9 9M12.5 3.5l-9 9"/></svg>'
  };

  const ID = `
    <div class="zid">
      <div class="portrait"><div class="pimg"></div><div class="pring"></div><div class="pgem"></div></div>
      <div class="who">
        <div class="name">SIR</div>
        <div class="meta">NÍVEL <b>11</b><span class="dot">·</span>HUMANO<span class="dot">·</span>PALADINO</div>
      </div>
    </div>`;

  const ID_ARCH = `
    <div class="zid">
      <div class="arch"><div class="pimg"></div><div class="finial"></div></div>
      <div class="who">
        <div class="name">SIR</div>
        <div class="meta">NÍVEL <b>11</b><span class="dot">·</span>HUMANO<span class="dot">·</span>PALADINO</div>
      </div>
    </div>`;

  const WIN = `
    <div class="zwin">
      <button class="wbtn" title="Janela">${ICO.win}</button>
      <button class="wbtn" title="Fechar">${ICO.close}</button>
    </div>`;

  function tabsA(active) {
    return TABS.map((t) => `<button class="tab${t === active ? " active" : ""}">${t}${t === active ? '<span class="gem"></span>' : ""}</button>`).join("");
  }
  function tabsB(active) {
    return TABS.map((t) => {
      if (t !== active) return `<button class="tab">${t}<span class="pin"></span></button>`;
      return `<button class="tab active">${t}<span class="pin"></span>` +
        `<span class="spark" style="left:6%;top:-9px"></span>` +
        `<span class="spark" style="right:2%;top:-4px"></span>` +
        `<span class="spark" style="left:16%;top:18px"></span></button>`;
    }).join("");
  }

  function a(active) {
    return `
<div class="hd hdA">
  <div class="veil"></div>
  <div class="beam"><div class="beam-fill">
    <div class="orn l"></div><div class="orn r"></div>
    ${ID}
    <div class="div" style="left:297px"></div>
    <div class="ztabs"><div class="tabs">${tabsA(active)}</div></div>
    <div class="div" style="right:310px"></div>
    <div class="zpow"><div class="seal">
      <svg viewBox="0 0 64 64">
        <path class="s-star" d="M32 1.5 L37.8 26.2 L62.5 32 L37.8 37.8 L32 62.5 L26.2 37.8 L1.5 32 L26.2 26.2 Z"/>
        <rect class="s-sq" x="13.5" y="13.5" width="37" height="37" transform="rotate(45 32 32)"/>
        <circle class="s-ring" cx="32" cy="32" r="21"/>
      </svg>
      <div class="disc"><span>4</span></div>
    </div></div>
    <div class="div" style="right:132px"></div>
    ${WIN}
  </div></div>
  <div class="power-label">PODER DE ITEM</div>
  <div class="band-line"></div>
</div>`;
  }

  function b(active) {
    return `
<div class="hd hdB">
  <div class="veil"></div>
  <div class="horizon"></div>
  ${ID_ARCH}
  <div class="ztabs"><div class="tabs">${tabsB(active)}</div></div>
  <div class="zpow"><div class="seal">
    <div class="rings"></div>
    <div class="points"><i></i><i></i><i></i><i></i></div>
    <div class="core"><span>4</span></div>
  </div></div>
  <div class="power-label">PODER DE ITEM</div>
  ${WIN}
</div>`;
  }

  window.buildHeader = (kind, active) => (kind === "b" ? b(active) : a(active));

  function mount() {
    document.querySelectorAll("[data-kind]").forEach((el) => {
      el.innerHTML = window.buildHeader(el.dataset.kind, el.dataset.active || "MASMORRAS");
    });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", mount);
  else mount();
})();
