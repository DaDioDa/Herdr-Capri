import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { packageApp } from "../../scripts/package-app.mjs";

test("packageApp assembles a valid LSUIElement .app bundle with binary, resources, and codesign", () => {
  const workDir = mkdtempSync(join(tmpdir(), "herdr-notch-pkg-"));
  try {
    const binDir = join(workDir, "release-bin");
    const outputDir = join(workDir, "dist");
    const resourceDir = join(binDir, "HerdrNotch_HerdrNotchApp.bundle", "Resources");
    mkdirSync(resourceDir, { recursive: true });
    writeFileSync(join(binDir, "herdr-notch"), "#!/bin/sh\necho ok\n");
    chmodSync(join(binDir, "herdr-notch"), 0o755);
    writeFileSync(join(resourceDir, "blocked-sheet-2048x576.png"), "png-bytes");

    const commands = [];
    const runCommand = (cmd, args) => {
      commands.push({ cmd, args });
      if (cmd === "swift" && args.includes("--show-bin-path")) {
        return `${binDir}\n`;
      }
      return "";
    };

    const result = packageApp({
      repoRoot: workDir,
      outputDir,
      runCommand,
    });

    assert.equal(result.appPath, join(outputDir, "Herdr Notch.app"));
    assert.ok(existsSync(result.executablePath));
    assert.ok((statSync(result.executablePath).mode & 0o111) !== 0);
    assert.ok(existsSync(join(result.resourceBundlePath, "Resources", "blocked-sheet-2048x576.png")));

    const plistRaw = readFileSync(result.plistPath, "utf8");
    const plistJson = JSON.parse(
      execFileSync("plutil", ["-convert", "json", "-o", "-", result.plistPath], { encoding: "utf8" }),
    );
    assert.ok(plistRaw.includes("<key>LSUIElement</key>"));
    assert.equal(plistJson.LSUIElement, true);
    assert.equal(plistJson.CFBundleIdentifier, "com.herdr.notch");
    assert.equal(plistJson.CFBundleExecutable, "herdr-notch");
    assert.equal(plistJson.CFBundleName, "Herdr Notch");
    assert.equal(plistJson.CFBundlePackageType, "APPL");

    assert.deepEqual(commands[0], { cmd: "swift", args: ["build", "-c", "release", "--product", "herdr-notch"] });
    assert.deepEqual(commands[1], { cmd: "swift", args: ["build", "-c", "release", "--show-bin-path"] });
    assert.deepEqual(commands[2], {
      cmd: "codesign",
      args: ["--force", "--deep", "--sign", "-", result.appPath],
    });
  } finally {
    rmSync(workDir, { recursive: true, force: true });
  }
});

test("packageApp fails cleanly when release binary or resource bundle is missing", () => {
  const workDir = mkdtempSync(join(tmpdir(), "herdr-notch-pkg-missing-"));
  try {
    const binDir = join(workDir, "empty-bin");
    mkdirSync(binDir, { recursive: true });
    const runCommand = (cmd, args) => (cmd === "swift" && args.includes("--show-bin-path") ? `${binDir}\n` : "");

    assert.throws(
      () => packageApp({ repoRoot: workDir, outputDir: join(workDir, "dist"), runCommand }),
      /Release binary not found/,
    );

    writeFileSync(join(binDir, "herdr-notch"), "#!/bin/sh\n");
    assert.throws(
      () => packageApp({ repoRoot: workDir, outputDir: join(workDir, "dist"), runCommand }),
      /Resource bundle not found/,
    );
  } finally {
    rmSync(workDir, { recursive: true, force: true });
  }
});
