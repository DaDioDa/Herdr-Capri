import test from "node:test";
import assert from "node:assert/strict";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { installNotchBridge } from "../../scripts/install-notch-bridge.mjs";

test("installNotchBridge deploys mod files, runs herdr-app check, and prints non-destructive layout instructions", () => {
  const workDir = mkdtempSync(join(tmpdir(), "herdr-notch-install-"));
  try {
    const sourceModDir = join(workDir, "repo", "mods", "notch-bridge");
    const herdrConfigDir = join(workDir, "herdr-config");
    const layoutsDir = join(herdrConfigDir, "layouts");
    mkdirSync(sourceModDir, { recursive: true });
    mkdirSync(layoutsDir, { recursive: true });

    writeFileSync(join(sourceModDir, "mod.json"), '{ "place": "none" }\n');
    writeFileSync(join(sourceModDir, "main.js"), "export default class NotchBridge {}\n");
    writeFileSync(join(sourceModDir, "publisher.js"), "export function createPublisher() {}\n");
    writeFileSync(join(sourceModDir, "gpui-kit.d.ts"), "declare module 'gpui-kit' {}\n");
    writeFileSync(join(sourceModDir, "jsconfig.json"), "{}\n");

    const layoutPath = join(layoutsDir, "my-main.json");
    const originalLayout = JSON.stringify({ id: "root", cloned_from: { name: "main" }, children: [] }, null, 2);
    writeFileSync(layoutPath, originalLayout);

    const commands = [];
    const runCommand = (cmd, args) => {
      commands.push({ cmd, args });
      return "";
    };

    const result = installNotchBridge({
      sourceModDir,
      herdrConfigDir,
      herdrAppBin: "/tmp/fake-herdr-app",
      runCommand,
    });

    const targetDir = join(herdrConfigDir, "mods", "notch-bridge");
    assert.equal(result.targetModDir, targetDir);
    assert.ok(existsSync(join(targetDir, "mod.json")));
    assert.ok(existsSync(join(targetDir, "main.js")));
    assert.ok(existsSync(join(targetDir, "publisher.js")));
    assert.equal(existsSync(join(targetDir, "gpui-kit.d.ts")), false);
    assert.equal(existsSync(join(targetDir, "jsconfig.json")), false);

    assert.deepEqual(commands, [{ cmd: "/tmp/fake-herdr-app", args: ["check", targetDir] }]);
    assert.equal(readFileSync(layoutPath, "utf8"), originalLayout);
    assert.equal(result.mountedInLayouts.length, 0);
    assert.ok(result.instructions.includes("my-main.json"));
    assert.ok(result.instructions.includes('"mod": "notch-bridge"'));
  } finally {
    rmSync(workDir, { recursive: true, force: true });
  }
});

test("installNotchBridge recognizes an already-mounted layout and propagates herdr-app check failures", () => {
  const workDir = mkdtempSync(join(tmpdir(), "herdr-notch-install-mounted-"));
  try {
    const sourceModDir = join(workDir, "repo", "mods", "notch-bridge");
    const herdrConfigDir = join(workDir, "herdr-config");
    const layoutsDir = join(herdrConfigDir, "layouts");
    mkdirSync(sourceModDir, { recursive: true });
    mkdirSync(layoutsDir, { recursive: true });

    writeFileSync(join(sourceModDir, "mod.json"), '{ "place": "none" }\n');
    writeFileSync(join(sourceModDir, "main.js"), "export default class NotchBridge {}\n");

    const layoutPath = join(layoutsDir, "my-main.json");
    writeFileSync(
      layoutPath,
      JSON.stringify({
        id: "root",
        cloned_from: { name: "main" },
        children: [{ id: "notch-bridge", type: "block", content: { mod: "notch-bridge" }, size: { px: 0 } }],
      }),
    );

    const mountedResult = installNotchBridge({
      sourceModDir,
      herdrConfigDir,
      herdrAppBin: "/tmp/fake-herdr-app",
      runCommand: () => "",
    });

    assert.deepEqual(mountedResult.mountedInLayouts, [layoutPath]);
    assert.ok(mountedResult.instructions.includes("Already mounted in: my-main.json"));

    const targetDir = join(herdrConfigDir, "mods", "notch-bridge");
    writeFileSync(join(targetDir, "main.js"), "export default class PreviousBridge {}\n");

    assert.throws(
      () =>
        installNotchBridge({
          sourceModDir,
          herdrConfigDir,
          herdrAppBin: "/tmp/fake-herdr-app",
          runCommand: () => {
            throw new Error("herdr-app check failed");
          },
        }),
      /herdr-app check failed/,
    );

    assert.equal(readFileSync(join(targetDir, "main.js"), "utf8"), "export default class PreviousBridge {}\n");
  } finally {
    rmSync(workDir, { recursive: true, force: true });
  }
});
