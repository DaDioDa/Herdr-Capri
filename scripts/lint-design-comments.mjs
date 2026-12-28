import { readFileSync, readdirSync } from "node:fs";
import { createRequire } from "node:module";
import { extname, join } from "node:path";
import process from "node:process";
import Parser from "web-tree-sitter";

const require = createRequire(import.meta.url);
const extensions = new Map([[".py", "python"], [".css", "css"]]);

await Parser.init();
const parsers = new Map();
for (const [extension, language] of extensions) {
  const parser = new Parser();
  const grammar = require.resolve(`tree-sitter-wasms/out/tree-sitter-${language}.wasm`);
  parser.setLanguage(await Parser.Language.load(grammar));
  parsers.set(extension, parser);
}

for (const entry of readdirSync("design", { recursive: true, withFileTypes: true })) {
  const path = join(entry.parentPath, entry.name);
  if (!entry.isFile() || path.startsWith("design/pages/")) continue;
  const parser = parsers.get(extname(path));
  if (!parser) continue;
  const tree = parser.parse(readFileSync(path, "utf8"));
  for (const comment of tree.rootNode.descendantsOfType("comment")) {
    console.error(`${path}:${comment.startPosition.row + 1}: error: Comments are not allowed.`);
    process.exitCode = 1;
  }
  tree.delete();
}

for (const parser of parsers.values()) parser.delete();
