const fs=require("fs");
const luaparse=require("D:/ProjectAzaath/tools/_luacheck/node_modules/luaparse");
const p="D:/ProjectAzaath/AzaathUI/Modules/SheetDrops.lua";
try{ luaparse.parse(fs.readFileSync(p,"utf8"),{luaVersion:"5.1"}); console.log("OK"); }
catch(e){ console.log("ERRO:", e.message, "linha", e.line); process.exit(1); }
