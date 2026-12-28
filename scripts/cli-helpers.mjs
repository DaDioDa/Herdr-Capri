import { execFileSync } from "node:child_process";
import { resolve } from "node:path";
import process from "node:process";
import { pathToFileURL } from "node:url";

export const defaultRunCommand = (cmd, args, cwd) =>
  execFileSync(cmd, args, {
    ...(cwd ? { cwd } : {}),
    encoding: "utf8",
    stdio: ["ignore", "pipe", "pipe"],
  });

export const isEntrypoint = (moduleUrl) =>
  Boolean(process.argv[1]) && moduleUrl === pathToFileURL(resolve(process.argv[1])).href;
