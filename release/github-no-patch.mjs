// semantic-release plugin: wraps @semantic-release/github so that only minor and
// major versions get a GitHub Release (ADR 0009). Patch versions are tag only,
// unless a commit in the release contains RELEASE_MARKER (e.g. the PR title
// "fix: patch CVE [release]"). For an existing patch tag, see
// force-github-release.mjs.
import * as github from "@semantic-release/github";
import { generateNotes } from "@semantic-release/release-notes-generator";
import gitLogParser from "git-log-parser";
import semver from "semver";
import { execFileSync } from "node:child_process";

export const RELEASE_MARKER = "[release]";

// Same commit fields semantic-release core uses
Object.assign(gitLogParser.fields, {
  hash: "H",
  message: "B",
  gitTags: "d",
  committerDate: { key: "ci", type: Date },
});

export const git = (args, cwd) =>
  execFileSync("git", args, { cwd, encoding: "utf8" }).trim();

// Decide by version, not commit type: a fix on a prerelease branch has type "patch"
// but produces e.g. 1.1.0-beta.2, which is a prerelease of a minor, not a patch version.
const isPatch = (ctx) => !!ctx.nextRelease && semver.patch(ctx.nextRelease.version) > 0;

// A commit in this release asked for a GitHub Release even though it is a patch
const isForced = (ctx) =>
  (ctx.commits ?? []).some((c) => c.message?.toLowerCase().includes(RELEASE_MARKER));

const skipRelease = (ctx) => isPatch(ctx) && !isForced(ctx);

// Remove the marker from notes, including later minor/major notes that list the same commit
export const stripReleaseMarker = (notes) =>
  notes?.replace(/[ \t]*\[release\]/gi, "");

// Latest stable X.Y.0 tag reachable from the release commit that is older than the version
export function findPrevMinorTag(ctx) {
  const [prefix, suffix] = ctx.options.tagFormat.split("${version}");
  const next = ctx.nextRelease.version;
  return git(["tag", "--merged", ctx.nextRelease.gitHead], ctx.cwd)
    .split("\n")
    .filter((t) => t.startsWith(prefix) && t.endsWith(suffix))
    .map((tag) => ({ tag, version: tag.slice(prefix.length, tag.length - suffix.length) }))
    .filter(({ version }) =>
      semver.valid(version) &&
      !semver.prerelease(version) &&
      semver.patch(version) === 0 &&
      semver.lt(version, next))
    .sort((a, b) => semver.rcompare(a.version, b.version))[0];
}

// git-log-parser returns an old-style stream (not async iterable), so collect it via events.
// Without `from`, returns all commits up to `to`.
export function getCommits(from, to, cwd) {
  return new Promise((resolve, reject) => {
    const commits = [];
    gitLogParser
      .parse({ _: from ? `${from}..${to}` : to }, { cwd })
      .on("data", (c) => commits.push({ ...c, message: c.message.trim(), gitTags: c.gitTags.trim() }))
      .on("error", reject)
      .on("end", () => resolve(commits));
  });
}

async function notesSinceLastMinor(notesConfig, ctx) {
  if (semver.prerelease(ctx.nextRelease.version)) return ctx.nextRelease.notes;
  const prev = findPrevMinorTag(ctx);
  if (!prev || prev.tag === ctx.lastRelease.gitTag) return ctx.nextRelease.notes; // no patches in between

  const gitHead = git(["rev-list", "-1", prev.tag], ctx.cwd);
  ctx.logger.log(`GitHub Release notes: generating from ${prev.tag} instead of ${ctx.lastRelease.gitTag}`);
  return generateNotes(notesConfig, {
    ...ctx,
    lastRelease: { ...ctx.lastRelease, version: prev.version, gitTag: prev.tag, gitHead },
    commits: await getCommits(gitHead, ctx.nextRelease.gitHead, ctx.cwd),
  });
}

export const verifyConditions = ({ notes, ...cfg }, ctx) => github.verifyConditions(cfg, ctx);
export const fail = ({ notes, ...cfg }, ctx) => github.fail(cfg, ctx);

export async function publish({ notes: notesConfig = {}, ...cfg }, ctx) {
  if (skipRelease(ctx)) {
    ctx.logger.log(`Patch release: skipping GitHub Release (add ${RELEASE_MARKER} to the PR title to force one)`);
    return false;
  }
  if (isPatch(ctx)) ctx.logger.log(`Patch release with ${RELEASE_MARKER}: creating GitHub Release`);
  const notes = stripReleaseMarker(await notesSinceLastMinor(notesConfig, ctx));
  return github.publish(cfg, { ...ctx, nextRelease: { ...ctx.nextRelease, notes } });
}

// semantic-release only promotes the newest version on a channel branch (e.g. next -> main).
// If that is a patch, promote its X.Y.0 GitHub Release instead: otherwise the X.Y.0 release
// stays marked as a pre-release, and github.addChannel would create a release for the patch.
export async function addChannel({ notes, ...cfg }, ctx) {
  if (!isPatch(ctx)) return github.addChannel(cfg, ctx);

  const { major, minor } = semver.parse(ctx.nextRelease.version);
  const version = `${major}.${minor}.0`;
  const gitTag = ctx.options.tagFormat.replace("${version}", version);
  if (!git(["tag", "--list", gitTag], ctx.cwd)) {
    ctx.logger.log(`Patch ${ctx.nextRelease.version} promoted, no ${gitTag} tag: skipping GitHub Release`);
    return false;
  }
  ctx.logger.log(`Patch ${ctx.nextRelease.version} promoted: updating GitHub Release ${gitTag} instead`);
  return github.addChannel(cfg, {
    ...ctx,
    nextRelease: { ...ctx.nextRelease, version, gitTag, name: gitTag, notes: "" },
  });
}

export async function success({ notes, ...cfg }, ctx) {
  if (skipRelease(ctx)) return;
  return github.success(cfg, ctx);
}
