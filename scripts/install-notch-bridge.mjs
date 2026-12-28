import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join, resolve } from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";
import { defaultRunCommand, isEntrypoint } from "./cli-helpers.mjs";

const MOD_NAME = "notch-bridge";
const EXCLUDED_FILES = new Set(["gpui-kit.d.ts", "jsconfig.json"]);

const ZERO_FOOTPRINT_BLOCK = JSON.stringify(
  {
    id: MOD_NAME,
    type: "block",
    content: { mod: MOD_NAME },
    size: { px: 0 },
  },
  null,
  2,
);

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
    if (JSON.stringify(parsed).includes(`"mod":"${MOD_NAME}"`)) {
      mountedInLayouts.push(layoutPath);
    }
  }
  return { clonedLayouts, mountedInLayouts };
};

const formatInstructions = ({ targetModDir, clonedLayouts, mountedInLayouts }) => {
  if (mountedInLayouts.length > 0) {
    const names = mountedInLayouts.map((p) => basename(p)).join(", ");
    return `Installed ${MOD_NAME} to ${targetModDir}.\nAlready mounted in: ${names}.`;
  }

  const targetHint =
    clonedLayouts.length > 0
      ? `Add this zero-footprint block to your cloned layout (${clonedLayouts.join(", ")}):`
      : "Add this zero-footprint block to your Herdr layout JSON:";

  return [
    `Installed and verified ${MOD_NAME} at ${targetModDir}.`,
    targetHint,
    "",
    ZERO_FOOTPRINT_BLOCK,
  ].join("\n");
};

export function installNotchBridge({
  sourceModDir = resolve(dirname(fileURLToPath(import.meta.url)), "..", "mods", MOD_NAME),
  herdrConfigDir = join(homedir(), ".config", "herdr-app"),
  herdrAppBin = join(homedir(), ".local", "bin", "herdr-app"),
  runCommand = defaultRunCommand,
} = {}) {
  if (!existsSync(sourceModDir)) {
    throw new Error(`Source mod directory not found at ${sourceModDir}`);
  }
  if (runCommand === defaultRunCommand && !existsSync(herdrAppBin)) {
    throw new Error(`herdr-app binary not found at ${herdrAppBin}`);
  }

  const modsDir = join(herdrConfigDir, "mods");
  const targetModDir = join(modsDir, MOD_NAME);
  const backupModDir = join(modsDir, `.${MOD_NAME}.backup-${process.pid}`);
  mkdirSync(modsDir, { recursive: true });

  const hadExisting = existsSync(targetModDir);
  if (hadExisting) {
    rmSync(backupModDir, { recursive: true, force: true });
    renameSync(targetModDir, backupModDir);
  }

  try {
    mkdirSync(targetModDir, { recursive: true });
    cpSync(sourceModDir, targetModDir, {
      recursive: true,
      filter: (sourcePath) => !EXCLUDED_FILES.has(basename(sourcePath)),
    });
    runCommand(herdrAppBin, ["check", targetModDir]);
  } catch (error) {
    rmSync(targetModDir, { recursive: true, force: true });
    if (hadExisting && existsSync(backupModDir)) {
      renameSync(backupModDir, targetModDir);
    }
    throw error;
  }

  if (hadExisting) {
    rmSync(backupModDir, { recursive: true, force: true });
  }

  const { clonedLayouts, mountedInLayouts } = inspectLayouts(herdrConfigDir);
  const instructions = formatInstructions({ targetModDir, clonedLayouts, mountedInLayouts });

  return { targetModDir, clonedLayouts, mountedInLayouts, instructions };
}

if (isEntrypoint(import.meta.url)) {
  const result = installNotchBridge();
  console.log(result.instructions);
}
