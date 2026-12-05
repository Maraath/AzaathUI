// Valida os dados de rota (Nav*.lua): todo bloco compactado abre, os `counts` batem e os arquivos não
// passaram por conversão de texto (a corrupção que virou "DecompressString(): internal decompression error").
// Uso: node tools/Validar-Nav.js [--quiet]
// Sai com código 1 no primeiro problema encontrado; rode antes de commitar e no release.
"use strict";

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const ROOT = path.join(__dirname, "..");
const NAV = path.join(ROOT, "AzaathUI", "Modules", "Nav", "Nav");
const DATA_DIRS = [NAV, path.join(ROOT, "AzaathUI_Nav_EK"), path.join(ROOT, "AzaathUI_Nav_Kalimdor")];
const DATA_ADDONS = ["AzaathUI_Nav_EK", "AzaathUI_Nav_Kalimdor"];

const ASSIGN = /data\.packed\.(\w+)\[(\d+)\]\s*=\s*\{/g;
const MAP_ID = /PolestarPathData\[(\d+)\]/;
const COUNTS = /counts\s*=\s*\{([^}]*)\}/;
const ZLIB_BLOCKS = /blocks\s*=\s*"zlib"/;
const REPLACEMENT = "\u00ef\u00bf\u00bd"; // U+FFFD em latin1 = os três bytes da corrupção

const problems = [];
function fail(file, msg) {
	problems.push(`${path.relative(ROOT, file)}: ${msg}`);
}

// Lê o arquivo como latin1: 1 caractere = 1 byte, então os índices do parser são bytes de verdade.
function readBytes(file) {
	return fs.readFileSync(file).toString("latin1");
}

// Uma lista de strings Lua a partir do '{' em start: bytes crus com os escapes do gerador (\ddd, \n, \" ...).
function parseStringList(text, start) {
	const out = [];
	let i = start + 1;
	for (;;) {
		while (i < text.length) {
			const c = text.charCodeAt(i);
			if (c === 0x20 || c === 0x09 || c === 0x0d || c === 0x0a || c === 0x2c) i++;
			else break;
		}
		if (text.charCodeAt(i) === 0x7d) return { blocks: out, end: i + 1 };
		if (text.charCodeAt(i) !== 0x22) {
			throw new Error(`esperava aspas na posição ${i} (${JSON.stringify(text.slice(i, i + 16))})`);
		}
		i++;
		const bytes = [];
		for (;;) {
			if (i >= text.length) throw new Error("string sem fechar");
			const c = text.charCodeAt(i);
			if (c === 0x22) {
				i++;
				break;
			}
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
		out.push(Buffer.from(bytes));
	}
}

// Um bloco compactado do jeito que o PathGrid.lua descomprime: zlib cru (blocks = "zlib") ou base64.
function decompress(block, raw) {
	if (raw) return zlib.inflateSync(block);
	if (!/^[A-Za-z0-9+/]*={0,2}$/.test(block.toString("latin1"))) throw new Error("base64 com caractere inválido");
	return zlib.inflateSync(Buffer.from(block.toString("latin1"), "base64"));
}

function metadata() {
	const maps = new Map();
	for (const name of fs.readdirSync(NAV)) {
		if (!/^Nav\d+\.lua$/.test(name)) continue; // partes (Nav2991_1.lua) não são metadados
		const file = path.join(NAV, name);
		const text = readBytes(file);
		const id = MAP_ID.exec(text);
		const counts = COUNTS.exec(text);
		if (!id || !counts) continue;
		const fields = {};
		for (const pair of counts[1].split(",")) {
			const m = /(\w+)\s*=\s*(\d+)/.exec(pair);
			if (m) fields[m[1]] = Number(m[2]);
		}
		maps.set(Number(id[1]), { file, counts: fields, raw: ZLIB_BLOCKS.test(text) });
	}
	return maps;
}

// Arquivos com dados: as partes dentro do AzaathUI (Nav2991_1.lua...) e as pastas de rota carregadas sob demanda.
function dataFiles() {
	const files = [];
	for (const dir of DATA_DIRS) {
		if (!fs.existsSync(dir)) continue;
		for (const name of fs.readdirSync(dir)) {
			if (!/\.lua$/i.test(name)) continue;
			const file = path.join(dir, name);
			// um "data.packed." só em comentário não faz do arquivo uma parte
			if (/data\.packed\.\w+\[\d+\]\s*=\s*\{/.test(readBytes(file))) files.push(file);
		}
	}
	return files;
}

const maps = metadata();
const data = new Map(); // mapa -> { fields: Map(campo -> Set(chave)), blocks, files }

for (const file of dataFiles()) {
	const text = readBytes(file);
	const id = MAP_ID.exec(text);
	if (!id) {
		fail(file, "sem 'PolestarPathData[<mapa>]' no cabeçalho");
		continue;
	}
	const map = Number(id[1]);
	const meta = maps.get(map);
	if (!meta) {
		fail(file, `mapa ${map} sem metadados (Nav${map}.lua com counts)`);
		continue;
	}
	const ufffd = text.split(REPLACEMENT).length - 1;
	if (ufffd > Math.max(8, text.length / 10000)) {
		fail(file, `assinatura de conversão de texto (${ufffd} U+FFFD); arquivo de bytes crus salvo como UTF-8?`);
	}
	const entry = data.get(map) || { fields: new Map(), blocks: 0, files: 0 };
	ASSIGN.lastIndex = 0;
	let m;
	while ((m = ASSIGN.exec(text))) {
		const field = m[1];
		const cluster = Number(m[2]);
		let parsed;
		try {
			parsed = parseStringList(text, m.index + m[0].length - 1);
		} catch (e) {
			fail(file, `campo ${field}[${cluster}]: ${e.message}`);
			continue;
		}
		if (!entry.fields.has(field)) entry.fields.set(field, new Set());
		entry.fields.get(field).add(cluster);
		for (const block of parsed.blocks) {
			entry.blocks++;
			try {
				decompress(block, meta.raw);
			} catch (e) {
				fail(file, `campo ${field}[${cluster}]: bloco não descomprime (${e.message})`);
			}
		}
	}
	entry.files++;
	data.set(map, entry);
}

const quiet = process.argv.includes("--quiet");
for (const [map, meta] of [...maps.entries()].sort((a, b) => a[0] - b[0])) {
	const entry = data.get(map);
	if (!entry) {
		fail(meta.file, `mapa ${map} tem counts mas nenhum dado de rota (pasta de partes faltando?)`);
		continue;
	}
	const parts = [];
	for (const field of Object.keys(meta.counts).sort()) {
		const got = entry.fields.get(field) ? entry.fields.get(field).size : 0;
		const want = meta.counts[field];
		parts.push(`${field} ${got}/${want}`);
		if (got !== want) fail(meta.file, `mapa ${map}: o campo ${field} promete ${want} e tem ${got}`);
	}
	for (const field of entry.fields.keys()) {
		if (!(field in meta.counts)) parts.push(`${field} ${entry.fields.get(field).size} (fora dos counts)`);
	}
	if (!quiet) console.log(`  mapa ${String(map).padEnd(5)} ${meta.raw ? "zlib" : "b64 "} ${entry.files} arquivos, ${entry.blocks} blocos  ${parts.join(", ")}`);
}

if (problems.length) {
	console.error(`\n${problems.length} problema(s) nos dados de rota:`);
	for (const p of problems.slice(0, 40)) console.error("  - " + p);
	if (problems.length > 40) console.error(`  ... e mais ${problems.length - 40}`);
	process.exit(1);
}
if (!quiet) {
	const blocks = [...data.values()].reduce((n, e) => n + e.blocks, 0);
	console.log(`\nOK: ${maps.size} mapa(s) de rota, ${blocks} blocos, todos descomprimem e batem com os counts.`);
}
