import { readFileSync } from "node:fs";
import process from "node:process";

const pairs = [
  {
    name: "Bridge port",
    swift: {
      file: "Sources/HerdrNotchCore/NotchBridgeServer.swift",
      symbol: "NotchBridgeServer.defaultPort",
      pattern: /\bstatic\s+let\s+defaultPort\s*:\s*UInt16\s*=\s*(\d+)/,
    },
    js: {
      file: "mods/notch-bridge/main.js",
      symbol: "BRIDGE_PORT",
      pattern: /\bconst\s+BRIDGE_PORT\s*=\s*(\d+)\s*;/,
    },
  },
  {
    name: "Resource bundle name",
    swift: {
      file: "Sources/HerdrNotchApp/CapriSprites.swift",
      symbol: "CapriSprites.resourceBundleName",
      pattern: /\bstatic\s+let\s+resourceBundleName\s*=\s*"([^"]+)"/,
    },
    js: {
      file: "scripts/package-app.mjs",
      symbol: "RESOURCE_BUNDLE_NAME",
      pattern: /\bconst\s+RESOURCE_BUNDLE_NAME\s*=\s*"([^"]+)"\s*;/,
    },
  },
];

const extract = ({ file, symbol, pattern }) => {
  const source = readFileSync(file, "utf8");
  const match = source.match(pattern);
  if (!match) {
    console.error(`${file}: error: Missing ${symbol} declaration.`);
    process.exitCode = 1;
    return null;
  }
  return match[1];
};

for (const pair of pairs) {
  const swiftValue = extract(pair.swift);
  const jsValue = extract(pair.js);
  if (swiftValue === null || jsValue === null) continue;
  if (swiftValue !== jsValue) {
    console.error(
      `error: Shared constant "${pair.name}" diverged: ${pair.swift.file} (${pair.swift.symbol}=${swiftValue}) != ${pair.js.file} (${pair.js.symbol}=${jsValue}). Keep both files synchronized.`
    );
    process.exitCode = 1;
  }
}
