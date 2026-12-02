// Nível mínimo de profissão das missões (autorizado pelo usuário em 2026-11-18): o banco do Polestar/pfQuest só
// diz QUAL profissão a missão exige; o QuestieDB (github.com/Questie/QuestieDB, GPL-3.0) traz também o nível
// ("requiredSkill" = { profissão, nível }). O arquivo fica só nas ferramentas
// (tools/map-extract/thirdparty/questiedb/classicQuestDB.lua, baixado de data/Classic/classicQuestDB.lua);
// daqui sai apenas o par profissão/nível de cada missão, com crédito em Data/Quests/QuestDB-NOTICE.txt.
// O arquivo é só LIDO como dados (um leitor de tabelas Lua mínimo), nunca executado.
"use strict";
const fs = require("fs");
const path = require("path");

const FILES = [
  path.join(__dirname, "thirdparty/questiedb/classicQuestDB.lua"),
  path.join(__dirname, "thirdparty/questiedb/foreverQuestDB.lua"),
];
const STARTED_BY = 2;                // QuestieDB.questKeys.startedBy ({ creatureStart, objectStart, itemStart })
const REQUIRED_LEVEL = 4;            // QuestieDB.questKeys.requiredLevel
const REQUIRED_RACES = 6;            // QuestieDB.questKeys.requiredRaces
const REQUIRED_CLASSES = 7;          // QuestieDB.questKeys.requiredClasses
const PRE_QUEST_GROUP = 12;          // QuestieDB.questKeys.preQuestGroup
const PRE_QUEST_SINGLE = 13;         // QuestieDB.questKeys.preQuestSingle
const EXCLUSIVE_TO = 16;             // QuestieDB.questKeys.exclusiveTo
const ZONE_OR_SORT = 17;             // QuestieDB.questKeys.zoneOrSort
const REQUIRED_SKILL = 18;           // QuestieDB.questKeys.requiredSkill
const REQUIRED_MIN_REP = 19;         // QuestieDB.questKeys.requiredMinRep
const REQUIRED_MAX_REP = 20;         // QuestieDB.questKeys.requiredMaxRep
const NEXT_QUEST_IN_CHAIN = 22;      // QuestieDB.questKeys.nextQuestInChain
const SPECIAL_FLAGS = 24;            // QuestieDB.questKeys.specialFlags (1=Repeatable, 2=Needs event)
const PARENT_QUEST = 25;             // QuestieDB.questKeys.parentQuest
const REQUIRED_SPEC = 31;            // QuestieDB.questKeys.requiredSpecialization

// lê um literal de tabela Lua (números, textos, nil, true/false, { ... } com ou sem [chave] =)
function parseLua(src, i) {
  const ws = () => { while (i < src.length && /\s/.test(src[i])) i++; };
  function value() {
    ws();
    const ch = src[i];
    if (ch === "{") {
      i++;
      const arr = [];
      let n = 1;
      for (;;) {
        ws();
        if (src[i] === "}") { i++; return arr; }
        let key = null;
        if (src[i] === "[") {
          i++;
          key = value();
          ws(); i++;            // ]
          ws(); i++;            // =
        } else {
          const m = /^[A-Za-z_]\w*\s*=(?!=)/.exec(src.slice(i, i + 64));
          if (m) { key = m[0].replace(/\s*=$/, ""); i += m[0].length; }
        }
        const v = value();
        if (key === null) arr[n++ - 1] = v; else arr[key] = v;
        ws();
        if (src[i] === "," || src[i] === ";") i++;
      }
    }
    if (ch === '"' || ch === "'") {
      const q = ch;
      i++;
      let s = "";
      while (i < src.length && src[i] !== q) {
        if (src[i] === "\\") { s += src[i + 1]; i += 2; } else s += src[i++];
      }
      i++;
      return s;
    }
    const m = /^(nil|true|false|-?[\d.]+(?:e-?\d+)?)/.exec(src.slice(i, i + 32));
    if (!m) throw new Error("literal Lua inesperado em " + i + ": " + src.slice(i, i + 20));
    i += m[0].length;
    if (m[0] === "nil") return null;
    if (m[0] === "true") return true;
    if (m[0] === "false") return false;
    return Number(m[0]);
  }
  const v = value();
  return [v, i];
}

// Map questID -> { skill: [SkillLine, nível]|null, rep: boolean, event: boolean, sort: number }
function readQuestieMeta() {
  const out = new Map();
  let anyFile = false;
  for (const file of FILES) {
    if (!fs.existsSync(file)) continue;
    anyFile = true;
    const src = fs.readFileSync(file, "utf8");
    const re = /^\[(\d+)\] = (?=\{)/gm;
    let m, bad = 0;
    while ((m = re.exec(src))) {
      try {
        const [rec] = parseLua(src, m.index + m[0].length);
        const sk = rec[REQUIRED_SKILL - 1];
        const sf = rec[SPECIAL_FLAGS - 1] || 0;
        const zs = rec[ZONE_OR_SORT - 1] || 0;
        const sb = rec[STARTED_BY - 1];
        const skill = (Array.isArray(sk) && sk[0]) ? [sk[0], sk[1] || 0] : null;
        const rep = (sf & 1) !== 0;
        const evt = (sf & 2) !== 0;
        const minLevel = Number(rec[REQUIRED_LEVEL - 1]) || 0;
        const racesRaw = Number(rec[REQUIRED_RACES - 1]) || 0;
        const races = racesRaw ? (racesRaw >>> 0) : 0;
        const raceHigh = racesRaw >= 4294967296 ? Math.floor(racesRaw / 4294967296) : 0;
        const classes = Number(rec[REQUIRED_CLASSES - 1]) || 0;
        const preAll = Array.isArray(rec[PRE_QUEST_GROUP - 1]) ? rec[PRE_QUEST_GROUP - 1].filter(Boolean) : null;
        const preAny = Array.isArray(rec[PRE_QUEST_SINGLE - 1]) ? rec[PRE_QUEST_SINGLE - 1].filter(Boolean) : null;
        const excl = Array.isArray(rec[EXCLUSIVE_TO - 1]) ? rec[EXCLUSIVE_TO - 1].filter(Boolean) : null;
        const minRepArr = rec[REQUIRED_MIN_REP - 1];
        const maxRepArr = rec[REQUIRED_MAX_REP - 1];
        const minRep = (Array.isArray(minRepArr) && minRepArr[0]) ? [minRepArr[0], Number(minRepArr[1]) || 0] : null;
        const maxRep = (Array.isArray(maxRepArr) && maxRepArr[0]) ? [maxRepArr[0], Number(maxRepArr[1]) || 0] : null;
        const nextChain = Number(rec[NEXT_QUEST_IN_CHAIN - 1]) || 0;
        const parent = Number(rec[PARENT_QUEST - 1]) || 0;
        const spec = Number(rec[REQUIRED_SPEC - 1]) || 0;
        const itemOnly = !!(sb && !sb[0] && !sb[1] && sb[2]);
        out.set(Number(m[1]), {
          skill, rep, evt, sort: zs, minLevel, races, raceHigh, classes,
          preAll: preAll && preAll.length ? preAll : null,
          preAny: preAny && preAny.length ? preAny : null,
          excl: excl && excl.length ? excl : null,
          minRep, maxRep, nextChain, parent, spec, itemOnly,
        });
      } catch (e) { bad++; }
    }
    if (bad) console.warn("questdb: QuestieDB", path.basename(file), "-", bad, "registros não lidos");
  }
  if (!anyFile) console.warn("questdb: QuestieDB não encontrado em thirdparty/questiedb/ - sem metadados");
  return out;
}

function readQuestieSkills() {
  const out = new Map();
  for (const [id, meta] of readQuestieMeta()) {
    if (meta.skill) out.set(id, meta.skill);
  }
  return out;
}

module.exports = { readQuestieSkills, readQuestieMeta };
