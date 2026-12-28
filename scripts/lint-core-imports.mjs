import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import process from "node:process";

const coreDir = "Sources/HerdrNotchCore";
const forbiddenModules = new Set([
  "AppKit",
  "SwiftUI",
  "ServiceManagement",
  "HerdrNotchApp",
]);
const importPattern =
  /^\s*(?:@\w+(?:\([^)]*\))?\s+)?import\s+(?:(?:typealias|struct|class|enum|protocol|let|var|func)\s+)?([A-Za-z_][A-Za-z0-9_]*)/;

const collectSwiftFiles = (dir) => {
  const results = [];
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const fullPath = join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...collectSwiftFiles(fullPath));
    } else if (entry.isFile() && entry.name.endsWith(".swift")) {
      results.push(fullPath);
    }
  }
  return results.sort((a, b) => a.localeCompare(b));
};

for (const filePath of collectSwiftFiles(coreDir)) {
  const lines = readFileSync(filePath, "utf8").split(/\r?\n/);
  lines.forEach((line, index) => {
    const match = line.match(importPattern);
    if (!match) return;
    const moduleName = match[1];
    if (forbiddenModules.has(moduleName)) {
      console.error(
        `${filePath}:${index + 1}: error: HerdrNotchCore must not import ${moduleName}. Move UI and macOS integration code to Sources/HerdrNotchApp/.`
      );
      process.exitCode = 1;
    }
  });
}
