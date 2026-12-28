import { existsSync, readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import process from "node:process";

const validStatuses = new Set([
  "needs-triage",
  "needs-info",
  "ready-for-agent",
  "ready-for-human",
  "wontfix",
  "claimed",
  "resolved",
]);

const scratchDir = ".scratch";

if (existsSync(scratchDir)) {
  const features = readdirSync(scratchDir, { withFileTypes: true })
    .filter((entry) => entry.isDirectory())
    .sort((a, b) => a.name.localeCompare(b.name));

  for (const feature of features) {
    const issuesDir = join(scratchDir, feature.name, "issues");
    if (!existsSync(issuesDir)) continue;

    const issueFiles = readdirSync(issuesDir, { withFileTypes: true })
      .filter((entry) => entry.isFile() && entry.name.endsWith(".md"))
      .sort((a, b) => a.name.localeCompare(b.name));

    for (const file of issueFiles) {
      const filePath = join(issuesDir, file.name);
      const lines = readFileSync(filePath, "utf8").split(/\r?\n/).slice(0, 10);
      const statusIndex = lines.findIndex((line) => /^Status:\s*/.test(line));

      if (statusIndex === -1) {
        console.error(`${filePath}: error: Missing Status: line in first 10 lines.`);
        process.exitCode = 1;
        continue;
      }

      const status = lines[statusIndex].replace(/^Status:\s*/, "").trim();
      if (!validStatuses.has(status)) {
        const expected = [...validStatuses].join(", ");
        console.error(
          `${filePath}:${statusIndex + 1}: error: Invalid Status "${status}". Expected one of: ${expected}.`
        );
        process.exitCode = 1;
      }
    }
  }
}
