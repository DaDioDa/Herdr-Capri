import { execFileSync } from "node:child_process";
import { chmodSync, copyFileSync, cpSync, existsSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import process from "node:process";
import { fileURLToPath, pathToFileURL } from "node:url";

const DEFAULT_APP_NAME = "Herdr Notch";
const DEFAULT_EXECUTABLE_NAME = "herdr-notch";
const DEFAULT_BUNDLE_IDENTIFIER = "com.herdr.notch";
const DEFAULT_VERSION = "0.1.0";
const DEFAULT_BUILD_NUMBER = "1";
const RESOURCE_BUNDLE_NAME = "HerdrNotch_HerdrNotchApp.bundle";

const defaultRunCommand = (cmd, args, cwd) =>
  execFileSync(cmd, args, { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });

const escapeXml = (value) =>
  String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&apos;");

const buildInfoPlist = ({ appName, bundleIdentifier, executableName, version, buildNumber }) => `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>${escapeXml(appName)}</string>
  <key>CFBundleExecutable</key>
  <string>${escapeXml(executableName)}</string>
  <key>CFBundleIdentifier</key>
  <string>${escapeXml(bundleIdentifier)}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${escapeXml(appName)}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${escapeXml(version)}</string>
  <key>CFBundleVersion</key>
  <string>${escapeXml(buildNumber)}</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
`;

export function packageApp({
  repoRoot = resolve(dirname(fileURLToPath(import.meta.url)), ".."),
  outputDir = join(repoRoot, "dist"),
  appName = DEFAULT_APP_NAME,
  executableName = DEFAULT_EXECUTABLE_NAME,
  bundleIdentifier = DEFAULT_BUNDLE_IDENTIFIER,
  version = DEFAULT_VERSION,
  buildNumber = DEFAULT_BUILD_NUMBER,
  runCommand = defaultRunCommand,
} = {}) {
  runCommand("swift", ["build", "-c", "release", "--product", executableName], repoRoot);
  const binDir = runCommand("swift", ["build", "-c", "release", "--show-bin-path"], repoRoot).trim();

  const sourceExecutable = join(binDir, executableName);
  if (!existsSync(sourceExecutable)) {
    throw new Error(`Release binary not found at ${sourceExecutable}`);
  }
  const sourceResourceBundle = join(binDir, RESOURCE_BUNDLE_NAME);
  if (!existsSync(sourceResourceBundle)) {
    throw new Error(`Resource bundle not found at ${sourceResourceBundle}`);
  }

  const appPath = join(outputDir, `${appName}.app`);
  const contentsDir = join(appPath, "Contents");
  const macOSDir = join(contentsDir, "MacOS");
  const resourcesDir = join(contentsDir, "Resources");
  const executablePath = join(macOSDir, executableName);
  const resourceBundlePath = join(resourcesDir, RESOURCE_BUNDLE_NAME);
  const plistPath = join(contentsDir, "Info.plist");

  rmSync(appPath, { recursive: true, force: true });
  mkdirSync(macOSDir, { recursive: true });
  mkdirSync(resourcesDir, { recursive: true });

  copyFileSync(sourceExecutable, executablePath);
  chmodSync(executablePath, 0o755);
  cpSync(sourceResourceBundle, resourceBundlePath, { recursive: true });
  writeFileSync(
    plistPath,
    buildInfoPlist({ appName, bundleIdentifier, executableName, version, buildNumber }),
    "utf8",
  );

  runCommand("codesign", ["--force", "--deep", "--sign", "-", appPath], repoRoot);

  return { appPath, plistPath, executablePath, resourceBundlePath };
}

const isEntrypoint =
  process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href;

if (isEntrypoint) {
  const result = packageApp();
  console.log(`Packaged ${result.appPath}`);
}
