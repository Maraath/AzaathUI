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

function deriveFaction(races, rawFaction) {
  if (rawFaction === 1 || rawFaction === 2) return rawFaction;
  if (!races) return 0;
  const a = (races & ALLIANCE_RACES) !== 0;
  const h = (races & HORDE_RACES) !== 0;
  if (a && !h) return 1;
  if (h && !a) return 2;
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
  const readJsonl = (name, fn) => {
    const fp = path.join(FDB_DIR, name);
    if (!fs.existsSync(fp)) return;
    for (const line of fs.readFileSync(fp, "utf8").split(/\r?\n/)) {
      if (!line) continue;
      try { fn(JSON.parse(line)); } catch {}
    }
  };
  readJsonl("quest_start.jsonl", (r) => {
    if (!starts.has(r.quest) && (r.kind === "npc" || r.kind === "object")) {
      starts.set(r.quest, r.kind === "object" ? -r.id : r.id);
    }
  });
  readJsonl("quest_end.jsonl", (r) => {
    if (!ends.has(r.quest) && (r.kind === "npc" || r.kind === "object")) {
      ends.set(r.quest, r.kind === "object" ? -r.id : r.id);
    }
  });
  readJsonl("quest_prereq.jsonl", (r) => {
    const map = r.mode === "all" ? preAll : preAny;
    if (!map.has(r.quest)) map.set(r.quest, []);
    const arr = map.get(r.quest);
    if (!arr.includes(r.pre)) arr.push(r.pre);
  });
  return { starts, ends, preAll, preAny };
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

  const coordFor = (refId) => {
    if (!refId) return [0, 0, 0];
    if (refId < 0) return firstSpawn(objects.get(-refId));
    return firstSpawn(npcs.get(refId));
  };

  const rows = [];
  let skipped = 0;

  for (const [qid, f] of quests) {
    const nameEn = String(f[0] || "").replace(/[\t\r\n]+/g, " ").trim();
    if (!nameEn || /^\s*[<[]|\(123\)|UNUSED|DEPRECATED|\bTEST\b/i.test(nameEn)) {
      skipped++;
      continue;
    }
    const level = Number(f[1]) || 0;
    const minLevel = Number(f[2]) || 0;
    const races = Number(f[3]) || 0;
    const classes = Number(f[4]) || 0;
    const faction = deriveFaction(races, Number(f[5]) || 0);
    const startRef = f[6] != null ? Number(f[6]) : (fdb.starts.get(qid) || 0);
    const endRef = f[7] != null ? Number(f[7]) : (fdb.ends.get(qid) || 0);
    const startId = Math.abs(startRef) || 0;
    const endId = Math.abs(endRef) || 0;
    const preAnyStr = listStr(f[9]) || (fdb.preAny.get(qid) || []).join(",");
    const exclStr = listStr(f[10]);
    const zone = Number(f[12]) || 0;
    const event = Number(f[13]) || 0;
    const preAllStr = listStr(f[16]) || (fdb.preAll.get(qid) || []).join(",");
    const raceHigh = Number(f[17]) || 0;

    const [sMap, sX, sY] = coordFor(startRef);
    const [eMap, eX, eY] = coordFor(endRef);

    const meta = qmeta.get(qid);
    let qflags = "";
    if (meta && meta.rep) qflags += "R";
    if ((meta && meta.evt) || event > 0) qflags += "E";

    const wq = wdb.quests.get(qid);
    const title = ((wq && wq.title) || ptPolestar.get(qid) || ptQuestie.get(qid) || nameEn)
      .replace(/[\t\r\n]+/g, " ")
      .replace(/\]\]/g, "] ]");

    const qs = meta && meta.skill;
    const skillStr = qs ? qs[0] + ":" + qs[1] : (Number(f[14]) > 0 ? String(f[14]) : "");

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
    ].join("\t"));
  }

  rows.sort((a, b) => Number(a.split("\t")[0]) - Number(b.split("\t")[0]));
  console.log(`${rows.length} quests (${skipped} ignoradas)`);

  const header = `-- GERADO por tools/map-extract/questdb.js. Não edite à mão.
-- Fonte: Polestar_QuestDB + forever-db + Polestar_ptBR + QuestieDB (GPL-3.0) + cache WDB
-- Gerado em: ${new Date().toISOString().slice(0, 10)}
-- ${rows.length} quests
-- Colunas (TAB): id level minLevel races raceHigh classes faction zone sMap sX sY eMap eX eY preAll preAny excl startId endId title skill qflags

local _, Azaath = ...
Azaath.QuestDBRaw = [=[
`;
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT, header + rows.join("\n") + "\n]=]\n", "utf8");
  console.log(`Escrito: ${OUT} (${(fs.statSync(OUT).size / 1024).toFixed(1)} KB)`);
}

main();
