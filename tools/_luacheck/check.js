// Verifica sintaxe Lua 5.1 e conta declarações locais por arquivo.
// Uso: node tools/_luacheck/check.js <arquivos...>
const fs = require("fs");
const luaparse = require("luaparse");

let bad = 0;
for (const file of process.argv.slice(2)) {
  const src = fs.readFileSync(file, "utf8");
  let locals = 0;
  try {
    const ast = luaparse.parse(src, { luaVersion: "5.1", comments: false, locations: true });
    (function walk(node, fn) {
      fn(node);
      for (const k in node) {
        const v = node[k];
        if (Array.isArray(v)) v.forEach((x) => x && typeof x.type === "string" && walk(x, fn));
        else if (v && typeof v.type === "string") walk(v, fn);
      }
    })(ast, (node) => {
      if (node.type === "LocalStatement") locals += node.variables.length;
    });
    console.log("OK   ", file, "locais:", locals);
  } catch (e) {
    bad++;
    console.log("ERRO ", file, "-", e.message, "linha", e.line);
  }
}
process.exit(bad ? 1 : 0);
