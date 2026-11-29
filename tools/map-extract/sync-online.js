// Baixa e mantém em cache local (tools/.cache/ e tools/map-extract/thirdparty/) todos os dados
// online necessários para gerar os bancos do AzaathUI sem depender de nenhum outro addon instalado:
//   1) fitzforge/polestar (release): Polestar_QuestDB, Polestar_ItemDB, Polestar_ptBR e Polestar_Guides*
//   2) fitzforge/polestar (main/forever-db/data): item.jsonl, item_source.jsonl, npc, object, quest, spawn
//   3) Questie/QuestieDB (master, GPL-3.0): data/Forever, data/Classic e l10n/Forever pt-BR
//   4) wago.tools: tabelas DB2 do cliente Forever (build lido de .build.info) e Classic Era (fallback)
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const CACHE_DIR = path.join(__dirname, "../.cache");
const WOW_BUILD_INFO = process.env.WOW_DIR
  ? path.join(process.env.WOW_DIR, ".build.info")
  : "C:/Program Files (x86)/World of Warcraft/.build.info";
const UA = { "User-Agent": "AzaathUI-Updater" };

async function fetchJson(url) {
  const res = await fetch(url, { headers: UA });
  if (!res.ok) throw new Error(`HTTP ${res.status} (${url})`);
  return res.json();
}

async function downloadTo(url, dest, { optional = false } = {}) {
  const res = await fetch(url, { headers: UA });
  if (!res.ok) {
    if (optional && res.status === 404) return false;
    throw new Error(`HTTP ${res.status} (${url})`);
  }
  const buf = Buffer.from(await res.arrayBuffer());
  fs.mkdirSync(path.dirname(dest), { recursive: true });
  fs.writeFileSync(dest, buf);
  return true;
}

function readTxt(fp) {
  return fs.existsSync(fp) ? fs.readFileSync(fp, "utf8").trim() : "";
}

function writeTxt(fp, val) {
  fs.mkdirSync(path.dirname(fp), { recursive: true });
  fs.writeFileSync(fp, val, "utf8");
}

function detectWowfBuild() {
  try {
    if (fs.existsSync(WOW_BUILD_INFO)) {
      const lines = fs.readFileSync(WOW_BUILD_INFO, "utf8").split(/\r?\n/).filter(Boolean);
      const head = lines[0].split("|").map((h) => h.split("!")[0]);
      const vIdx = head.indexOf("Version");
      const pIdx = head.indexOf("Product");
      for (const l of lines.slice(1)) {
        const cols = l.split("|");
        if (cols[pIdx] === "wowf" && cols[vIdx]) return cols[vIdx].trim();
      }
    }
  } catch {}
  return "1.60.1.71139";
}

// 1) Release do fitzforge/polestar -> tools/.cache/polestar/
async function syncPolestarRelease() {
  const tagFile = path.join(CACHE_DIR, "polestar-tag.txt");
  const zipFile = path.join(CACHE_DIR, "polestar-latest.zip");
  const extractDir = path.join(CACHE_DIR, "polestar");
  const currentTag = readTxt(tagFile);

  const rel = await fetchJson("https://api.github.com/repos/fitzforge/polestar/releases/latest");
  const tag = rel.tag_name || "";
  const hasQdb = fs.existsSync(path.join(extractDir, "Polestar_QuestDB", "Quests.lua"));
  if (tag && tag === currentTag && hasQdb) {
    console.log("[Azaath] Polestar release ja atualizada (" + tag + ").");
    return;
  }

  const asset = (rel.assets || []).find((a) => /^Polestar-[\d.]+\.zip$/i.test(a.name));
  if (!asset) {
    console.warn("[Azaath] Asset zip nao encontrado na release", tag);
    return;
  }

  console.log("[Azaath] Baixando Polestar:", tag, "(" + Math.round(asset.size / 1024) + " KB)...");
  await downloadTo(asset.browser_download_url, zipFile);

  // Lista pastas no zip para extrair apenas os dados e ptBR (sem destruir forever-db/)
  const listing = execFileSync("tar", ["-tf", zipFile], { encoding: "utf8" });
  const topDirs = new Set();
  for (const line of listing.split(/\r?\n/)) {
    const top = line.split("/")[0];
    if (/^Polestar_(QuestDB|ItemDB|ptBR)$/i.test(top)) topDirs.add(top);
  }
  const targets = [...topDirs];
  for (const d of targets) {
    const dst = path.join(extractDir, d);
    if (fs.existsSync(dst)) fs.rmSync(dst, { recursive: true, force: true });
  }
  fs.mkdirSync(extractDir, { recursive: true });
  execFileSync("tar", ["-xf", zipFile, "-C", extractDir, ...targets], { stdio: "inherit" });

  fs.unlinkSync(zipFile);
  writeTxt(tagFile, tag);
  console.log("[Azaath] Cache Polestar release atualizado para", tag, "(" + targets.length + " pastas)");
}

// 2) Polestar forever-db/data e codex/recorded.json -> tools/.cache/polestar/
async function syncPolestarForeverDb() {
  const shaFile = path.join(CACHE_DIR, "polestar-fdb-sha.txt");
  const outDir = path.join(CACHE_DIR, "polestar", "forever-db");
  const commits = await fetchJson("https://api.github.com/repos/fitzforge/polestar/commits?path=forever-db/data&per_page=1");
  const sha = commits && commits[0] && commits[0].sha ? commits[0].sha : "";
  const files = [
    "data/item.jsonl", "data/item_source.jsonl", "data/npc.jsonl", "data/object.jsonl",
    "data/quest.jsonl", "data/quest_start.jsonl", "data/quest_end.jsonl",
    "data/quest_prereq.jsonl", "data/quest_reward.jsonl", "data/spawn.jsonl", "data/ui_map.jsonl",
  ];
  const allExist = files.every((f) => fs.existsSync(path.join(outDir, path.basename(f))));
  if (sha && sha === readTxt(shaFile) && allExist) {
    console.log("[Azaath] Polestar forever-db ja atualizado (" + sha.slice(0, 7) + ").");
  } else {
    console.log("[Azaath] Baixando Polestar forever-db (" + (sha ? sha.slice(0, 7) : "main") + ")...");
    const base = "https://raw.githubusercontent.com/fitzforge/polestar/main/forever-db/";
    for (const f of files) {
      await downloadTo(base + f, path.join(outDir, path.basename(f)));
    }
    await downloadTo(base + "LICENSE-CC-BY-4.0.txt", path.join(outDir, "LICENSE-CC-BY-4.0.txt"), { optional: true });
    await downloadTo(base + "NOTICE.md", path.join(outDir, "NOTICE.md"), { optional: true });
    if (sha) writeTxt(shaFile, sha);
    console.log("[Azaath] Polestar forever-db atualizado.");
  }

  const recShaFile = path.join(CACHE_DIR, "polestar-recorded-sha.txt");
  const recDst = path.join(CACHE_DIR, "polestar", "recorded.json");
  const recCommits = await fetchJson("https://api.github.com/repos/fitzforge/polestar/commits?path=data/codex/recorded.json&per_page=1");
  const recSha = recCommits && recCommits[0] && recCommits[0].sha ? recCommits[0].sha : "";
  if (recSha && recSha === readTxt(recShaFile) && fs.existsSync(recDst)) {
    console.log("[Azaath] Polestar recorded.json ja atualizado (" + recSha.slice(0, 7) + ").");
  } else {
    console.log("[Azaath] Baixando Polestar recorded.json (" + (recSha ? recSha.slice(0, 7) : "main") + ")...");
    await downloadTo("https://raw.githubusercontent.com/fitzforge/polestar/main/data/codex/recorded.json", recDst);
    if (recSha) writeTxt(recShaFile, recSha);
    console.log("[Azaath] Polestar recorded.json atualizado.");
  }
}

// 3) Questie/QuestieDB (GPL-3.0) -> tools/map-extract/thirdparty/questiedb/
async function syncQuestieDB() {
  const shaFile = path.join(CACHE_DIR, "questiedb-sha.txt");
  const qDir = path.join(__dirname, "thirdparty/questiedb");
  const commits = await fetchJson("https://api.github.com/repos/Questie/QuestieDB/commits?path=data/Forever&per_page=1");
  const sha = commits && commits[0] && commits[0].sha ? commits[0].sha : "";

  const pairs = [
    ["data/Forever/foreverItemDB.lua", "foreverItemDB.lua"],
    ["data/Forever/foreverNpcDB.lua", "foreverNpcDB.lua"],
    ["data/Forever/foreverObjectDB.lua", "foreverObjectDB.lua"],
    ["data/Forever/foreverQuestDB.lua", "foreverQuestDB.lua"],
    ["data/Classic/classicNpcDB.lua", "classicNpcDB.lua"],
    ["data/Classic/classicObjectDB.lua", "classicObjectDB.lua"],
    ["data/Classic/classicQuestDB.lua", "classicQuestDB.lua"],
    ["l10n/Forever/lookupItems/ptBR.lua", "l10n/Forever-lookupItems-ptBR.lua"],
    ["l10n/Forever/lookupNpcs/ptBR.lua", "l10n/Forever-lookupNpcs-ptBR.lua"],
    ["l10n/Forever/lookupObjects/ptBR.lua", "l10n/Forever-lookupObjects-ptBR.lua"],
    ["l10n/Forever/lookupQuests/ptBR.lua", "l10n/Forever-lookupQuests-ptBR.lua"],
    ["l10n/Forever/traces/lookupNpcs/ptBR.lua", "l10n/Forever-traces-lookupNpcs-ptBR.lua"],
    ["l10n/Forever/traces/lookupObjects/ptBR.lua", "l10n/Forever-traces-lookupObjects-ptBR.lua"],
    ["l10n/Forever/traces/lookupQuests/ptBR.lua", "l10n/Forever-traces-lookupQuests-ptBR.lua"],
  ];
  const allExist = pairs.every(([, dst]) => fs.existsSync(path.join(qDir, dst)));
  if (sha && sha === readTxt(shaFile) && allExist) {
    console.log("[Azaath] QuestieDB ja atualizado (" + sha.slice(0, 7) + ").");
    return;
  }
  console.log("[Azaath] Baixando QuestieDB Forever/Classic (" + (sha ? sha.slice(0, 7) : "master") + ")...");
  const base = "https://raw.githubusercontent.com/Questie/QuestieDB/master/";
  for (const [src, dst] of pairs) {
    await downloadTo(base + src, path.join(qDir, dst), { optional: src.includes("/traces/") });
  }
  if (sha) writeTxt(shaFile, sha);
  console.log("[Azaath] QuestieDB atualizado.");
}

// 4) wago.tools CSVs -> tools/.cache/wago/
async function syncWago() {
  const wDir = path.join(CACHE_DIR, "wago");
  const buildFile = path.join(wDir, "build.txt");
  const build = detectWowfBuild();
  const tables = [
    ["Item", "enUS", "Item-enUS.csv"],
    ["ItemSparse", "enUS", "ItemSparse-enUS.csv"],
    ["ItemSparse", "ptBR", "ItemSparse-ptBR.csv"],
    ["ItemEffect", "enUS", "ItemEffect-enUS.csv"],
    ["ItemXItemEffect", "enUS", "ItemXItemEffect-enUS.csv"],
    ["Spell", "enUS", "Spell-enUS.csv"],
    ["Spell", "ptBR", "Spell-ptBR.csv"],
    ["Map", "enUS", "Map-enUS.csv"],
    ["DungeonEncounter", "enUS", "DungeonEncounter-enUS.csv"],
    ["AreaTable", "enUS", "AreaTable-enUS.csv"],
    ["AreaTable", "ptBR", "AreaTable-ptBR.csv"],
  ];
  const allExist = tables.every(([, , f]) => fs.existsSync(path.join(wDir, f)));
  if (build === readTxt(buildFile) && allExist) {
    console.log("[Azaath] Tabelas wago.tools ja atualizadas (build " + build + ").");
    return;
  }
  console.log("[Azaath] Baixando tabelas wago.tools (build " + build + ")...");
  for (const [tbl, loc, file] of tables) {
    const url = `https://wago.tools/db2/${tbl}/csv?build=${encodeURIComponent(build)}&locale=${loc}`;
    await downloadTo(url, path.join(wDir, file));
  }
  writeTxt(buildFile, build);
  console.log("[Azaath] Tabelas wago.tools atualizadas.");
}

async function main() {
  fs.mkdirSync(CACHE_DIR, { recursive: true });
  const tasks = [
    ["Polestar release", syncPolestarRelease],
    ["Polestar forever-db", syncPolestarForeverDb],
    ["QuestieDB", syncQuestieDB],
    ["wago.tools", syncWago],
  ];
  let hadErr = false;
  for (const [label, fn] of tasks) {
    try {
      await fn();
    } catch (err) {
      hadErr = true;
      console.warn(`[Azaath] Aviso em ${label}: ${err.message}; mantendo cache local.`);
    }
  }
  if (hadErr) process.exitCode = 1;
}

main().catch((e) => {
  console.error("[Azaath] Erro em sync-online:", e.message);
  process.exitCode = 1;
});
