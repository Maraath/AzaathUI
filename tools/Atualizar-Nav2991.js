// Refaz os dados de rota do mapa 2991 (Zephras Isle) a partir do Polestar_Nav instalado: os campos `packed` das
// partes e o `floor` das páginas de região (Region2991_*.lua), que é onde o Polestar 0.4.4.2 o guarda. O resultado
// são os dois arquivos Nav2991_1/2.lua do AzaathUI com bytes zlib crus, iguais ao que o `forge nav pack` gerava.
//
// Ferramenta de MANUTENÇÃO: o usuário final não precisa do Polestar instalado nem roda isto — os arquivos prontos
// vão dentro do zip do AzaathUI. Rode quando o pack de navegação do servidor for atualizado e depois
// `node tools/Validar-Nav.js`.
//
// Uso: node tools/Atualizar-Nav2991.js [--polestar "<pasta Nav do Polestar_Nav>"] [--check]
const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const NAV = path.join(ROOT, "AzaathUI", "Modules", "Nav", "Nav");
const META = path.join(NAV, "Nav2991.lua");
const PARTS = ["Nav2991_1.lua", "Nav2991_2.lua"];
const DEFAULT_POLESTAR = "C:\\Program Files (x86)\\World of Warcraft\\_forever_\\Interface\\AddOns\\Polestar_Nav\\Nav";
const HEADER_END = "data.packed.";

const args = process.argv.slice(2);
const check = args.includes("--check");
const polestarArg = args.indexOf("--polestar");
const POLESTAR = polestarArg >= 0 ? args[polestarArg + 1] : DEFAULT_POLESTAR;
if (!fs.existsSync(path.join(POLESTAR, "Nav2991_1.lua"))) {
	console.error(`Polestar_Nav não encontrado em "${POLESTAR}".`);
	console.error("Sem a instalação do Polestar não dá para saber se o pack de navegação mudou nem de onde copiar o floor.");
	process.exit(2);
}

function readBytes(file) {
	return fs.readFileSync(file).toString("latin1");
}

// String Lua a partir da aspas em i (bytes crus com os escapes do gerador).
function luaString(text, i) {
	if (text[i] !== '"') throw new Error(`esperava aspas na posição ${i}`);
	i++;
	const bytes = [];
	for (;;) {
		if (i >= text.length) throw new Error("string sem fechar");
		const c = text.charCodeAt(i);
		if (c === 0x22) return { value: Buffer.from(bytes), end: i + 1 };
		if (c !== 0x5c) {
			bytes.push(c);
			i++;
			continue;
		}
		const n = text.charCodeAt(i + 1);
		const simple = { 110: 10, 114: 13, 116: 9, 97: 7, 98: 8, 102: 12, 118: 11, 92: 92, 34: 34, 39: 39, 10: 10 }[n];
		if (simple !== undefined) {
			bytes.push(simple);
			i += 2;
		} else if (n === 120) {
			bytes.push(parseInt(text.slice(i + 2, i + 4), 16));
			i += 4;
		} else if (n >= 48 && n <= 57) {
			const digits = /^\d{1,3}/.exec(text.slice(i + 1, i + 4))[0];
			bytes.push(parseInt(digits, 10) & 0xff);
			i += 1 + digits.length;
		} else if (n === 122) {
			i += 2;
			while (i < text.length && [32, 9, 13, 10].includes(text.charCodeAt(i))) i++;
		} else {
			bytes.push(n);
			i += 2;
		}
	}
}

// Um Buffer como literal Lua: só o que o parser não lê cru vira \ddd (os bytes >= 128 ficam crus, como o gerador).
function literal(buf) {
	let out = '"';
	for (const byte of buf) {
		out += byte < 32 || byte === 34 || byte === 92 ? "\\" + String(byte).padStart(3, "0") : String.fromCharCode(byte);
	}
	return out + '"';
}

// Fim da lista { ... } que começa em brace, pulando strings.
function listEnd(text, brace) {
	let depth = 0;
	for (let i = brace; i < text.length; i++) {
		const c = text.charCodeAt(i);
		if (c === 0x22) {
			i = luaString(text, i).end - 1;
		} else if (c === 0x7b) {
			depth++;
		} else if (c === 0x7d) {
			depth--;
			if (depth === 0) return i + 1;
		}
	}
	throw new Error("lista { ... } sem fechar");
}

function assignments(text) {
	const out = [];
	const re = /data\.packed\.(\w+)\[(\d+)\]\s*=\s*\{/g;
	let m;
	while ((m = re.exec(text))) {
		const brace = m.index + m[0].length - 1;
		out.push({ field: m[1], key: Number(m[2]), start: m.index, end: listEnd(text, brace) });
	}
	return out;
}

// Um campo do metadado: "nx = 8" etc.
function field(text, name) {
	const m = new RegExp(`\\b${name}\\s*=\\s*("[^"]*"|-?[\\d.]+)`).exec(text);
	if (!m) throw new Error(`metadado sem "${name}"`);
	return m[1].replace(/"/g, "");
}

function counts(text) {
	const m = /counts\s*=\s*\{([^}]*)\}/.exec(text);
	if (!m) throw new Error("metadado sem counts");
	const order = [];
	const values = {};
	for (const pair of m[1].split(",")) {
		const p = /(\w+)\s*=\s*(\d+)/.exec(pair);
		if (p) {
			order.push(p[1]);
			values[p[1]] = Number(p[2]);
		}
	}
	return { order, values };
}

// As páginas de região: d.regions[<id>] = "<blob>" e, dentro do blob, campo/nº do cluster/blocos.
function pages(dir) {
	const blobs = new Map();
	for (const name of fs.readdirSync(dir)) {
		if (!/^Region2991_.*\.lua$/.test(name)) continue;
		const text = readBytes(path.join(dir, name));
		const re = /d\.regions\[(\d+)\]\s*=\s*"/g;
		let m;
		while ((m = re.exec(text))) {
			const { value } = luaString(text, m.index + m[0].length - 1);
			blobs.set(Number(m[1]), value);
		}
	}
	const floor = new Map();
	for (const [id, blob] of blobs) {
		const colon = blob.indexOf(0x3a);
		if (colon < 0) throw new Error(`página ${id}: sem ':' no cabeçalho`);
		const names = blob.slice(0, colon).toString("latin1").split(",").map((s) => s.trim());
		let pos = colon + 1;
		while (pos < blob.length) {
			const f = blob[pos];
			const key = (blob[pos + 1] << 16) | (blob[pos + 2] << 8) | blob[pos + 3];
			const n = blob[pos + 4];
			pos += 5;
			const blocks = [];
			for (let i = 0; i < (n || 1); i++) {
				const len = (blob[pos] << 16) | (blob[pos + 1] << 8) | blob[pos + 2];
				blocks.push(blob.slice(pos + 3, pos + 3 + len));
				pos += 3 + len;
			}
			if (names[f - 1] !== "packed.floor") continue;
			if (!floor.has(key)) floor.set(key, blocks);
		}
	}
	return floor;
}

// 1) O mesmo mapa? Se a geometria mudou, o pack é outro: este script não sabe refazer o metadado.
const metaText = readBytes(META);
const theirs = readBytes(path.join(POLESTAR, "Nav2991.lua"));
for (const name of ["nx", "ny", "cells", "cx0", "cy0", "format", "blocks"]) {
	const a = field(metaText, name);
	const b = field(theirs, name);
	if (a !== b) throw new Error(`geometria do mapa mudou (${name}: nosso ${a}, Polestar ${b}); gere um pack novo, este script só refaz os blocos`);
}

// 2) Campos das partes do Polestar + quais clusters de cada parte têm floor.
const floorBlocks = pages(POLESTAR);
const sources = PARTS.map((name) => {
	const text = readBytes(path.join(POLESTAR, name));
	const map = /PolestarPathData\[(\d+)\]/.exec(text);
	if (!map || Number(map[1]) !== 2991) throw new Error(`${name}: não é do mapa 2991`);
	const list = assignments(text).filter((a) => a.field !== "floor");
	const floorKeys = [];
	const re = /data\.packed\.floor\[(\d+)\]\s*=\s*(\d+)/g;
	let m;
	while ((m = re.exec(text))) floorKeys.push({ key: Number(m[1]), page: Number(m[2]) });
	return { name, text, list, floorKeys };
});

// 3) floor de cada cluster, conferindo se a página prometida realmente tem a entrada.
for (const source of sources) {
	for (const { key, page } of source.floorKeys) {
		if (!floorBlocks.has(key)) throw new Error(`${source.name}: cluster ${key} aponta a página ${page}, que não trouxe floor`);
	}
}

// 4) Escreve as partes: cabeçalho atual + blocos das partes + floor.
const written = { order: [], values: {} };
const outputs = sources.map((source) => {
	const lines = [];
	for (const a of source.list) {
		lines.push(source.text.slice(a.start, a.end));
		written.values[a.field] = (written.values[a.field] || 0) + 1;
		if (!written.order.includes(a.field)) written.order.push(a.field);
	}
	for (const { key } of source.floorKeys) {
		lines.push(`data.packed.floor[${key}] = {${floorBlocks.get(key).map(literal).join(", ")}}`);
	}
	written.values.floor = (written.values.floor || 0) + source.floorKeys.length;
	if (!written.order.includes("floor")) written.order.push("floor");
	const existing = readBytes(path.join(NAV, source.name));
	const content = existing.slice(0, existing.indexOf(HEADER_END)) + lines.join("\n") + "\n";
	return { name: source.name, content };
});

// 5) counts do metadado, na mesma ordem da linha atual.
const countOrder = counts(metaText);
const order = countOrder.order.concat(written.order.filter((f) => !countOrder.order.includes(f))).filter((f, i, a) => a.indexOf(f) === i);
const line = "counts = { " + order.filter((f) => written.values[f] !== undefined).map((f) => `${f} = ${written.values[f]}`).join(", ") + " },";
const patched = metaText.replace(/^([ \t]*)counts\s*=\s*\{[^}]*\},?/m, (m, indent) => indent + line);

const summary = order.filter((f) => written.values[f] !== undefined).map((f) => `${f} ${written.values[f]}`).join(", ");
const partHeader = readBytes(path.join(POLESTAR, PARTS[0]));
const packDate = /navigation maps on (\d{4}-\d{2}-\d{2})/.exec(partHeader);
const toc = path.join(POLESTAR, "..", "Polestar_Nav.toc");
const packVersion = fs.existsSync(toc) ? /## Version:\s*(.+)/.exec(readBytes(toc)) : null;
console.log(`Polestar: ${POLESTAR}`);
console.log(`pack: ${packDate ? packDate[1] : "data desconhecida"}${packVersion ? " (Polestar_Nav " + packVersion[1].trim() + ")" : ""}`);
console.log(`campos: ${summary}`);

// O pack mudou? Os arquivos em disco são exatamente o que este script geraria com o pack instalado?
if (check) {
	const stale = [];
	for (const out of outputs) {
		if (readBytes(path.join(NAV, out.name)) !== out.content) stale.push(out.name);
	}
	if (patched !== metaText) stale.push("Nav2991.lua (counts)");
	if (stale.length) {
		console.log(`\nMUDOU: ${stale.join(", ")}. O pack instalado não é mais o que está no addon.`);
		console.log("Rode sem --check, depois node tools/Validar-Nav.js e o Sync-Jogo.ps1.");
		process.exit(1);
	}
	console.log("\nEM DIA: o pack instalado é o mesmo que está no addon.");
	process.exit(0);
}
for (const out of outputs) {
	fs.writeFileSync(path.join(NAV, out.name), Buffer.from(out.content, "latin1"));
	console.log(`escrito ${out.name}`);
}
if (patched !== metaText) {
	fs.writeFileSync(META, Buffer.from(patched, "latin1"));
	console.log("counts atualizados em Nav2991.lua");
}
console.log("agora rode: node tools/Validar-Nav.js");
