#!/usr/bin/env node
// tools/map-extract/questdb.js
// Gera AzaathUI/Data/Quests/QuestDB.lua a partir dos dados em cache dentro do próprio projeto:
//   * tools/.cache/polestar/Polestar_QuestDB (Quests.lua, Npcs.lua, Objects.lua)
//   * tools/.cache/polestar/Polestar_ptBR/Names.lua + QuestieDB l10n/Forever + WDB ptBR
//   * tools/map-extract/thirdparty/questiedb (profissão, flags R/E via questie-skills.js)
//
// Uso: node tools/map-extract/questdb.js
// Formato de saída (colunas separadas por TAB):
// id  level  minLevel  races  raceHigh  classes  faction  zone
// sMap  sX  sY  eMap  eX  eY  preAll  preAny  excl  startId  endId
// title  skill  qflags

"use strict";
const fs = require("fs");
const path = require("path");
const { readQuestieMeta } = require("./questie-skills.js");
const { readPtNames } = require("./names-ptbr.js");
const { readCache } = require("./wdb-cache.js");

const CACHE_DIR = path.join(__dirname, "../.cache");
const PQ_DIR = process.env.POLESTAR_DB || path.join(CACHE_DIR, "polestar/Polestar_QuestDB");
const FDB_DIR = path.join(CACHE_DIR, "polestar/forever-db");
const L10N_DIR = path.join(__dirname, "thirdparty/questiedb/l10n");
const OUT = path.resolve(__dirname, "../../AzaathUI/Data/Quests/QuestDB.lua");

const ALLIANCE_RACES = 1 + 4 + 8 + 64 + 1024;
const HORDE_RACES = 2 + 16 + 32 + 128 + 512;

function decodeField(f) {
  if (f === "") return null;
  if (f[0] === "'") return f.slice(1).replace(/%([0-9a-fA-F]{2})/g, (_, h) => String.fromCharCode(parseInt(h, 16)));
  if (f[0] === "{") return f.slice(1).split(",").map((e) => (e === "" ? null : Number(e))).filter((n) => n != null);
  return Number(f);
}

function readPolestarKind(file, kind) {
  const fp = path.join(PQ_DIR, file);
  if (!fs.existsSync(fp)) throw new Error("Polestar_QuestDB: faltou " + fp);
  const src = fs.readFileSync(fp, "utf8");
  const out = new Map();
  const re = new RegExp('R\\("' + kind + '",[^\\[]*\\[\\[([\\s\\S]*?)\\]\\]', "g");
  let m;
  while ((m = re.exec(src))) {
    for (const line of m[1].split(/\r?\n/)) {
      const t = line.indexOf("\t");
      if (t <= 0) continue;
      out.set(Number(line.slice(0, t)), line.slice(t + 1).split(";").map(decodeField));
    }
  }
  return out;
}

function firstSpawn(entity) {
  if (!entity) return [0, 0, 0];
  let i = 1;
  while (i < entity.length) {
    const map = entity[i], n = entity[i + 2];
    if (map == null || n == null) break;
    if (n > 0) {
      const x = entity[i + 3], y = entity[i + 4];
      if (x != null && y != null) return [map, x, y];
    }
    i += 3 + 3 * n;
  }
  return [0, 0, 0];
}

function deriveFaction(races, raceHigh, rawFaction) {
  if (rawFaction === 1 || rawFaction === 2) return rawFaction;
  if (!races && !raceHigh) return 0;
  const a = (races & ALLIANCE_RACES) !== 0 || (raceHigh & 1) !== 0;
  const h = (races & HORDE_RACES) !== 0 || (raceHigh & 2) !== 0;
  if (a && !h) return 1;
  if (h && !a) return 2;
  return 0;
}

const CLASS_SORT = new Map([
  [-81, 1], [-141, 2], [-261, 4], [-162, 8], [-262, 16],
  [-82, 64], [-161, 128], [-61, 256], [-263, 1024],
]);

function holidayGroup(hol, meta, nameEn) {
  const sort = meta ? meta.sort : 0;
  if (hol === 1 || sort === -369) return 1; // Solstício / Midsummer
  if (hol === 2 || hol === 21 || /Winter Veil|Metzen|Great-?father Winter/i.test(nameEn)) return 2; // Véu de Inverno
  if (hol === 4 || hol === 5 || sort === -364) return 3; // Feira de Negraluna
  if (hol === 7 || sort === -366) return 4; // Festival da Lua
  if (hol === 8 || hol === 110 || sort === -376 || /Colara|Elenia|Dangerous Love|Fenstad|Zinge|Gift Giving|Tracing the Source|Source Revealed|Aristan|Morgan's Discovery|Bubbling Cauldron/i.test(nameEn)) return 5; // O Amor Está no Ar
  if (hol === 10 || sort === -284) return 6; // Semana das Crianças
  if (hol === 11 || /Honoring a Hero/i.test(nameEn)) return 7; // Festival da Colheita
  if (hol === 12 || /Hallow's End|Wickerman|Southshore|Rotten Eggs|Ruined Kegs|Chicken Clucking|Incoming Gumdrop|Flexing for Nougat|Dancing for Marzipan|Power of Pine/i.test(nameEn)) return 8; // Noturnália
  if (hol === 14 || hol === 15 || hol === 40 || sort === -101) return 9; // Festerê de Pesca
  if (hol === 34 || /New Year Celebrations/i.test(nameEn)) return 10; // Ano-Novo
  if (sort === -370) return 11; // CervaFest
  if (sort === -374 || sort === -375) return 12; // Jardinova / Peregrino
  if ([17, 22, 62, 63, 64, 85, 86, 99].includes(hol) || sort === -365 || sort === -368) return 13; // Eventos mundiais únicos (AQ / Flagelo)
  if (hol === 52 || sort === -367) return 14; // Campos de batalha / Sinetes
  if ((hol && hol > 0) || sort === -22) return -1;
  return 0;
}

function readQuestiePtQuests() {
  const out = new Map();
  const unq = (s) => s.replace(/\\(.)/g, "$1");
  for (const f of ["Forever-lookupQuests-ptBR.lua", "Forever-traces-lookupQuests-ptBR.lua"]) {
    const fp = path.join(L10N_DIR, f);
    if (!fs.existsSync(fp)) continue;
    for (const m of fs.readFileSync(fp, "utf8").matchAll(/^\[(\d+)\] = \{"((?:\\.|[^"\\])*)"/gm)) {
      if (m[2]) out.set(Number(m[1]), unq(m[2]));
    }
  }
  return out;
}

function readForeverDbMaps() {
  const starts = new Map(), ends = new Map(), preAll = new Map(), preAny = new Map();
  const hasNpcObjStart = new Set(), repeatSet = new Set(), bcNext = new Map();
  const readJsonl = (name, fn) => {
    const fp = path.join(FDB_DIR, name);
    if (!fs.existsSync(fp)) return;
    for (const line of fs.readFileSync(fp, "utf8").split(/\r?\n/)) {
      if (!line) continue;
      try { fn(JSON.parse(line)); } catch {}
    }
  };
  readJsonl("quest.jsonl", (r) => {
    if (r.repeatable) repeatSet.add(r.id);
  });
  readJsonl("quest_start.jsonl", (r) => {
    if (r.kind === "npc" || r.kind === "object") {
      hasNpcObjStart.add(r.quest);
      if (!starts.has(r.quest)) starts.set(r.quest, []);
      starts.get(r.quest).push(r.kind === "object" ? -r.id : r.id);
    }
  });
  readJsonl("quest_end.jsonl", (r) => {
    if (r.kind === "npc" || r.kind === "object") {
      if (!ends.has(r.quest)) ends.set(r.quest, []);
      ends.get(r.quest).push(r.kind === "object" ? -r.id : r.id);
    }
  });
  readJsonl("quest_prereq.jsonl", (r) => {
    if (r.breadcrumb) {
      if (!bcNext.has(r.pre)) bcNext.set(r.pre, r.quest);
      return;
    }
    const map = r.mode === "all" ? preAll : preAny;
    if (!map.has(r.quest)) map.set(r.quest, []);
    const arr = map.get(r.quest);
    if (!arr.includes(r.pre)) arr.push(r.pre);
  });
  return { starts, ends, preAll, preAny, hasNpcObjStart, repeatSet, bcNext };
}

const listStr = (v) => {
  if (Array.isArray(v)) return v.join(",");
  if (typeof v === "number" && v > 0) return String(v);
  return "";
};

function main() {
  const qmeta = readQuestieMeta();
  const ptNames = readPtNames();
  const ptPolestar = ptNames.quest || new Map();
  const ptQuestie = readQuestiePtQuests();
  const wdb = readCache("ptBR");
  const fdb = readForeverDbMaps();

  const quests = readPolestarKind("Quests.lua", "quests");
  const npcs = readPolestarKind("Npcs.lua", "npcs");
  const objects = readPolestarKind("Objects.lua", "objects");

  const coordFor = (rawRef, fallbackList) => {
    const list = [];
    if (Array.isArray(rawRef)) list.push(...rawRef);
    else if (rawRef != null && Number(rawRef) !== 0) list.push(Number(rawRef));
    if (Array.isArray(fallbackList)) {
      for (const id of fallbackList) {
        if (!list.includes(id)) list.push(id);
      }
    }
    let firstId = 0;
    for (const refId of list) {
      if (!refId || Number.isNaN(refId)) continue;
      if (!firstId) firstId = Math.abs(refId);
      const [m, x, y] = refId < 0 ? firstSpawn(objects.get(-refId)) : firstSpawn(npcs.get(refId));
      if (m > 0 && (x > 0 || y > 0)) return [Math.abs(refId), m, x, y];
    }
    return [firstId, 0, 0, 0];
  };

  const rows = [];
  let skipped = 0;

  for (const [qid, f] of quests) {
    const nameEn = String(f[0] || "").replace(/[\t\r\n]+/g, " ").trim();
    if (!nameEn || /^\s*[<[]|\(123\)|UNUSED|DEPRECATED|\bTEST\b|\breuse\b|iCoke|Your Reward has Arrived|A Special Gift|^Legacy Reward:/i.test(nameEn)) {
      skipped++;
      continue;
    }
    const meta = qmeta.get(qid);
    const level = Number(f[1]) || 0;
    const rawMin = Number(f[2]) || 0;
    const minLevel = meta && meta.minLevel > rawMin ? meta.minLevel : rawMin;

    let races = Number(f[3]) || 0;
    let raceHigh = Number(f[17]) || 0;
    const rawFaction = Number(f[5]) || 0;
    if (races === 0 && raceHigh === 0 && rawFaction === 0 && meta && (meta.races > 0 || meta.raceHigh > 0)) {
      races = meta.races;
      raceHigh = meta.raceHigh;
    }
    let classes = Number(f[4]) || 0;
    if (classes === 0 && meta) {
      classes = meta.classes || CLASS_SORT.get(meta.sort) || 0;
    }
    const faction = deriveFaction(races, raceHigh, rawFaction);

    const [startId, sMap, sX, sY] = coordFor(f[6], fdb.starts.get(qid));
    const [endId, eMap, eX, eY] = coordFor(f[7], fdb.ends.get(qid));

    const preAnyStr = listStr(f[9]) || (meta && meta.preAny ? meta.preAny.join(",") : "") || (fdb.preAny.get(qid) || []).join(",");
    const preAllStr = listStr(f[16]) || (meta && meta.preAll ? meta.preAll.join(",") : "") || (fdb.preAll.get(qid) || []).join(",");
    const exclStr = listStr(f[10]) || (meta && meta.excl ? meta.excl.join(",") : "");
    const zone = Number(f[12]) || 0;
    const holiday = Number(f[15]) || 0;

    const holGrp = holidayGroup(holiday, meta, nameEn);
    const itemStarted = (meta && meta.itemOnly)
      || (f[8] != null && f[8] !== 0 && !fdb.hasNpcObjStart.has(qid))
      || /^(?:Craftsman's Writ:|Shipping Label\b)/i.test(nameEn);

    let qflags = "";
    if ((meta && meta.rep) || fdb.repeatSet.has(qid)) qflags += "R";
    if (itemStarted) qflags += "I";
    if (holGrp > 0) qflags += "E" + holGrp;
    else if (holGrp < 0) qflags += "E";

    const wq = wdb.quests.get(qid);
    const title = ((wq && wq.title) || ptPolestar.get(qid) || ptQuestie.get(qid) || nameEn)
      .replace(/[\t\r\n]+/g, " ")
      .replace(/\]\]/g, "] ]");

    const qs = meta && meta.skill;
    let skillStr = qs ? qs[0] + ":" + qs[1] : (Number(f[14]) > 0 ? String(f[14]) : "");
    if (!skillStr && (qid === 85712 || qid === 85713)) skillStr = "164:200";
    const nextChain = (meta && meta.nextChain) || fdb.bcNext.get(qid) || "";
    const parent = (meta && meta.parent) || "";
    const minRep = meta && meta.minRep ? meta.minRep[0] + ":" + meta.minRep[1] : "";
    const maxRep = meta && meta.maxRep ? meta.maxRep[0] + ":" + meta.maxRep[1] : "";
    const spec = (meta && meta.spec) || "";

    rows.push([
      qid, level, minLevel,
      races, raceHigh, classes, faction, zone,
      sMap, sX, sY,
      eMap, eX, eY,
      preAllStr, preAnyStr, exclStr,
      startId, endId,
      title,
      skillStr,
      qflags,
      nextChain,
      parent,
      minRep,
      maxRep,
      spec,
    ].join("\t"));
  }

  rows.sort((a, b) => Number(a.split("\t")[0]) - Number(b.split("\t")[0]));
  console.log(`${rows.length} quests (${skipped} ignoradas)`);

  const header = `-- GERADO por tools/map-extract/questdb.js. Não edite à mão.
-- Fonte: Polestar_QuestDB + forever-db + Polestar_ptBR + QuestieDB (GPL-3.0) + cache WDB
-- Gerado em: ${new Date().toISOString().slice(0, 10)}
-- ${rows.length} quests
-- Colunas (TAB): id level minLevel races raceHigh classes faction zone sMap sX sY eMap eX eY preAll preAny excl startId endId title skill qflags nextChain parent minRep maxRep spec

local _, Azaath = ...
Azaath.QuestDBRaw = [=[
`;
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT, header + rows.join("\n") + "\n]=]\n", "utf8");
  console.log(`Escrito: ${OUT} (${(fs.statSync(OUT).size / 1024).toFixed(1)} KB)`);
}

main();
