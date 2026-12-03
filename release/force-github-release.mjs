// Create the GitHub Release for an existing patch tag that the release run
// skipped (ADR 0009). Run by .github/workflows/force-github-release.yml.
//
//   node release/force-github-release.mjs vX.Y.Z [--dry-run]
//
// Needs GITHUB_TOKEN (contents: write) unless --dry-run. Notes cover the
// commits since the previous X.Y.0 tag, the same as the release run uses.
import { readFileSync } from "node:fs";
import * as github from "@semantic-release/github";
import { generateNotes } from "@semantic-release/release-notes-generator";
import semver from "semver";
import { findPrevMinorTag, getCommits, git, stripReleaseMarker } from "./github-no-patch.mjs";

const WRAPPER = "./release/github-no-patch.mjs";
const cwd = process.cwd();
const args = process.argv.slice(2);
const dryRun = args.includes("--dry-run");
const tag = args.find((a) => !a.startsWith("--"));

const die = (msg) => {
  console.error(`✘ ${msg}`);
  process.exit(1);
};

const config = JSON.parse(readFileSync(`${cwd}/.releaserc.json`, "utf8"));
const tagFormat = config.tagFormat ?? "v${version}";
const [prefix, suffix] = tagFormat.split("${version}");
const versionOf = (t) =>
  t.startsWith(prefix) && t.endsWith(suffix) ? t.slice(prefix.length, t.length - suffix.length) : null;

if (!tag) die("usage: force-github-release.mjs <tag> [--dry-run]");
const version = versionOf(tag);
if (!version || !semver.valid(version) || semver.prerelease(version)) {
  die(`${tag} is not a stable version tag in the format ${tagFormat}`);
}
if (semver.patch(version) === 0) {
  die(`${tag} is a minor or major version: the release run already creates its GitHub Release`);
}
if (!git(["tag", "--list", tag], cwd)) die(`tag ${tag} does not exist (fetch tags first)`);

const entry = config.plugins.find((p) => Array.isArray(p) && p[0] === WRAPPER);
if (!entry) die(`${WRAPPER} is not configured in .releaserc.json`);
const { notes: notesConfig = {}, ...githubConfig } = entry[1] ?? {};

// github.publish derives prerelease and make_latest from the branch. A main
// "release" branch gives prerelease=false, make_latest=true; a "maintenance"
// branch gives prerelease=false, make_latest=false, so an older patch does not
// take "Latest" from a newer version.
const stableVersions = git(["tag", "--list"], cwd)
  .split("\n")
  .map(versionOf)
  .filter((v) => v && semver.valid(v) && !semver.prerelease(v));
const isNewest = stableVersions.every((v) => semver.lte(v, version));
const branch = isNewest
  ? { name: "main", type: "release", main: true }
  : { name: "main", type: "maintenance", main: false };

const logger = { log: console.log, info: console.log, success: console.log, warn: console.warn, error: console.error };
const repositoryUrl = config.repositoryUrl ?? git(["remote", "get-url", "origin"], cwd);
const gitHead = git(["rev-list", "-1", tag], cwd);
const nextRelease = { type: "patch", version, gitTag: tag, gitHead, name: tag, channel: null };
const ctx = { cwd, env: process.env, logger, branch, options: { ...config, tagFormat, repositoryUrl }, nextRelease };

const prev = findPrevMinorTag(ctx);
const prevHead = prev && git(["rev-list", "-1", prev.tag], cwd);
const lastRelease = prev ? { version: prev.version, gitTag: prev.tag, gitHead: prevHead } : {};
const commits = await getCommits(prevHead, gitHead, cwd);
nextRelease.notes = stripReleaseMarker(await generateNotes(notesConfig, { ...ctx, lastRelease, commits }));

console.log(`GitHub Release for ${tag}: notes from ${prev?.tag ?? "the first commit"}, make_latest=${isNewest}`);
if (dryRun) {
  console.log(`--dry-run: not publishing. Notes:\n\n${nextRelease.notes}`);
  process.exit(0);
}

await github.verifyConditions(githubConfig, ctx);
const result = await github.publish(githubConfig, ctx);
console.log(`Published ${result?.url ?? tag}`);
