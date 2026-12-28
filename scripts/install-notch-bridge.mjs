import { execFileSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join, resolve } from "node:path";
import process from "node:process";
import { fileURLToPath, pathToFileURL } from "node:url";

const EXCLUDED_FILES = new Set(["gpui-kit.d.ts", "jsconfig.json"]);

const ZERO_FOOTPRINT_BLOCK = JSON.stringify(
  {
    id: "notch-bridge",
    type: "block",
    content: { mod: "notch-bridge" },
    size: { px: 0 },
  },
  null,
  2,
);

const defaultRunCommand = (cmd, args) =>
  execFileSync(cmd, args, { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });

const inspectLayouts = (herdrConfigDir) => {
  const layoutsDir = join(herdrConfigDir, "layouts");
  if (!existsSync(layoutsDir)) {
    return { clonedLayouts: [], mountedInLayouts: [] };
  }

  const clonedLayouts = [];
  const mountedInLayouts = [];
  for (const entry of readdirSync(layoutsDir, { withFileTypes: true })) {
    if (!entry.isFile() || !entry.name.endsWith(".json")) continue;
    const layoutPath = join(layoutsDir, entry.name);
    let parsed;
    try {
      parsed = JSON.parse(readFileSync(layoutPath, "utf8"));
    } catch {
      continue;
    }
    if (parsed && typeof parsed === "object" && "cloned_from" in parsed) {
      clonedLayouts.push(layoutPath);
    }
    if (JSON.stringify(parsed).includes('"mod":"notch-bridge"')) {
      mountedInLayouts.push(layoutPath);
    }
  }
  return { clonedLayouts, mountedInLayouts };
};

const formatInstructions = ({ targetModDir, clonedLayouts, mountedInLayouts }) => {
  if (mountedInLayouts.length > 0) {
    const names = mountedInLayouts.map((p) => basename(p)).join(", ");
    return `Installed notch-bridge to ${targetModDir}.\nAlready mounted in: ${names}.`;
  }

  const targetHint =
    clonedLayouts.length > 0
      ? `Add this zero-footprint block to your cloned layout (${clonedLayouts.join(", ")}):`
      : "Add this zero-footprint block to your Herdr layout JSON:";

  return [
    `Installed and verified notch-bridge at ${targetModDir}.`,
    targetHint,
    "",
    ZERO_FOOTPRINT_BLOCK,
  ].join("\n");
};

export function installNotchBridge({
  sourceModDir = resolve(dirname(fileURLToPath(import.meta.url)), "..", "mods", "notch-bridge"),
  herdrConfigDir = join(homedir(), ".config", "herdr-app"),
  herdrAppBin = join(homedir(), ".local", "bin", "herdr-app"),
  runCommand = defaultRunCommand,
} = {}) {
  if (!existsSync(sourceModDir)) {
    throw new Error(`Source mod directory not found at ${sourceModDir}`);
  }

  const targetModDir = join(herdrConfigDir, "mods", "notch-bridge");
  rmSync(targetModDir, { recursive: true, force: true });
  mkdirSync(targetModDir, { recursive: true });

  cpSync(sourceModDir, targetModDir, {
    recursive: true,
    filter: (sourcePath) => !EXCLUDED_FILES.has(basename(sourcePath)),
  });

  runCommand(herdrAppBin, ["check", targetModDir]);

  const { clonedLayouts, mountedInLayouts } = inspectLayouts(herdrConfigDir);
  const instructions = formatInstructions({ targetModDir, clonedLayouts, mountedInLayouts });

  return { targetModDir, clonedLayouts, mountedInLayouts, instructions };
}

const isEntrypoint =
  process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href;

if (isEntrypoint) {
  const result = installNotchBridge();
  console.log(result.instructions);
}
