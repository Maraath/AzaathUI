/* Monta as três opções de topo sem identidade e sem poder de item.
   Uso: <div data-kind="f|p|r" data-active="MASMORRAS"></div> */
(function () {
  const TABS = ["SANTUÁRIO", "GRIMÓRIO", "TALENTOS", "OFÍCIOS", "DROPS", "MASMORRAS",
    "REPUTAÇÃO", "PERÍCIAS", "GLADIADOR", "TESOURO", "CRÔNICAS"];

  const ICO = {
    win: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.15" stroke-linecap="round" stroke-linejoin="round"><rect x="5.7" y="3.1" width="7.2" height="7.2" rx="0.8"/><path d="M3.1 6.1v5.5a1.2 1.2 0 0 0 1.2 1.2h5.5"/></svg>',
    close: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.15" stroke-linecap="round"><path d="M3.5 3.5l9 9M12.5 3.5l-9 9"/></svg>'
  };

  const RUNE = `<svg class="rune" viewBox="0 0 32 32" fill="none">
    <path d="M16 2 L20.2 11.8 L30 16 L20.2 20.2 L16 30 L11.8 20.2 L2 16 L11.8 11.8 Z"
      stroke="#c9ae78" stroke-width="1.1" fill="rgba(8,13,18,.55)"/>
    <circle cx="16" cy="16" r="3.2" stroke="#8fe6ff" stroke-opacity=".65" stroke-width="1"/>
  </svg>`;

  const CTL = `<div class="ctl"><span class="sep"></span>
    <button class="wbtn" title="Janela">${ICO.win}</button>
    <button class="wbtn" title="Fechar">${ICO.close}</button></div>`;

  const tab = (t, active) =>
    `<button class="tab${t === active ? " active" : ""}">${t}${t === active ? '<span class="gem"></span>' : ""}</button>`;
  const cell = (t, active) =>
    `<button class="cell${t === active ? " active" : ""}">${t}${t === active ? '<span class="gem"></span>' : ""}</button>`;

  const f = (active) => `
<div class="hd hdF">
  <div class="veil"></div>
  <div class="fio-line"><i class="fend l"></i><i class="fend r"></i></div>
  <nav class="nav">${TABS.map((t) => tab(t, active)).join("")}</nav>
  ${CTL}
</div>`;

  const p = (active) => `
<div class="hd hdP">
  <div class="veil"></div>
  <div class="plaque"><div class="plaque-fill">
    <i class="porn l"></i><i class="porn r"></i>
    <nav class="nav">${TABS.map((t) => tab(t, active)).join("")}</nav>
  </div></div>
  ${CTL}
</div>`;

  const r = (active) => `
<div class="hd hdR">
  <div class="veil"></div>
  <div class="frieze">
    <div class="fcap l">${RUNE}</div>
    <div class="fdiv l"></div>
    <div class="fcells">${TABS.map((t) => cell(t, active)).join("")}</div>
    <div class="fdiv r"></div>
    <div class="fcap r">${CTL}</div>
  </div>
</div>`;

  window.buildHeader = (kind, active) => (kind === "p" ? p(active) : kind === "r" ? r(active) : f(active));

  function mount() {
    document.querySelectorAll("[data-kind]").forEach((el) => {
      el.innerHTML = window.buildHeader(el.dataset.kind, el.dataset.active || "MASMORRAS");
    });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", mount);
  else mount();
})();
