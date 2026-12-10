import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, readlinkSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { test } from "node:test";

const repository = fileURLToPath(new URL("../../", import.meta.url));
const leadResource = ".pi/agent/agents/lead.md";
const instructionLinks = [".pi/agent/AGENTS.md", ".codex/AGENTS.md"];
const instructions = "# Shared instructions\nOwned by the separate agents repository.\n";
const personalSkill = "---\nname: personal-example\ndescription: Fixture skill.\n---\n";

// Relocate HOME, dotfiles, and the separate agents checkout; never read live config.
function fixture(t) {
	const directory = mkdtempSync(join(tmpdir(), "pi-worktree-workflow-"));
	t.after(() => rmSync(directory, { recursive: true, force: true }));
	const home = join(directory, "test home");
	const checkout = join(directory, "dotfiles checkout");
	mkdirSync(home);
	mkdirSync(checkout);
	for (const entry of ["setup.sh", "bashrc", "tmux", "pi", "codex"]) {
		cpSync(join(repository, entry), join(checkout, entry), { recursive: true, verbatimSymlinks: true });
	}
	mkdirSync(join(home, ".agents/skills/personal-example"), { recursive: true });
	writeFileSync(join(home, ".agents/AGENTS.md"), instructions);
	writeFileSync(join(home, ".agents/skills/personal-example/SKILL.md"), personalSkill);
	return { home, checkout };
}

function setup({ home, checkout }) {
	return spawnSync("bash", [join(checkout, "setup.sh"), "config"], {
		cwd: home,
		env: { ...process.env, HOME: home, DOTFILES: checkout },
		encoding: "utf8",
		timeout: 10_000,
	});
}

function assertSharedFilesUnchanged(home) {
	assert.ok(lstatSync(join(home, ".agents/AGENTS.md")).isFile());
	assert.equal(readFileSync(join(home, ".agents/AGENTS.md"), "utf8"), instructions);
	assert.equal(readFileSync(join(home, ".agents/skills/personal-example/SKILL.md"), "utf8"), personalSkill);
}

function assertInstructionLinks(home) {
	for (const resource of instructionLinks) {
		const installed = join(home, resource);
		assert.ok(lstatSync(installed).isSymbolicLink(), resource);
		assert.equal(realpathSync(installed), realpathSync(join(home, ".agents/AGENTS.md")));
	}
}

test("fresh and repeated setup links shared instructions without owning personal skills", t => {
	const f = fixture(t);
	for (let attempt = 0; attempt < 2; attempt++) {
		const result = setup(f);
		assert.equal(result.status, 0, result.error?.message ?? result.stderr);
		const installed = join(f.home, leadResource);
		assert.ok(lstatSync(installed).isSymbolicLink());
		assert.equal(realpathSync(installed), realpathSync(join(f.checkout, "pi", leadResource)));
		assertInstructionLinks(f.home);
		assertSharedFilesUnchanged(f.home);
		assert.equal(existsSync(join(f.home, ".agents/skills/git-worktree")), false);
	}
});

test("setup migrates legacy dotfiles instruction links, including dangling links", t => {
	const f = fixture(t);
	for (const [resource, source] of [
		[".pi/agent/AGENTS.md", "pi/.pi/agent/AGENTS.md"],
		[".codex/AGENTS.md", "codex/.codex/AGENTS.md"],
	]) {
		const installed = join(f.home, resource);
		mkdirSync(dirname(installed), { recursive: true });
		symlinkSync(join(f.checkout, source), installed);
	}
	const result = setup(f);
	assert.equal(result.status, 0, result.error?.message ?? result.stderr);
	assertInstructionLinks(f.home);
	assertSharedFilesUnchanged(f.home);
});

test("missing shared instructions stop setup before deploying configuration", t => {
	const f = fixture(t);
	rmSync(join(f.home, ".agents/AGENTS.md"));
	const result = setup(f);
	assert.ifError(result.error);
	assert.notEqual(result.status, 0);
	assert.match(result.stderr, /Shared instructions not found/);
	assert.equal(existsSync(join(f.home, leadResource)), false);
	assert.equal(existsSync(join(f.home, ".agents/AGENTS.md")), false);
});

for (const resource of instructionLinks) {
	for (const kind of ["file", "directory", "unrelated link"]) {
		test(`setup preserves an existing ${kind} at ${resource}`, t => {
			const f = fixture(t);
			const existing = join(f.home, resource);
			mkdirSync(dirname(existing), { recursive: true });
			if (kind === "file") writeFileSync(existing, "Operator-owned instructions.\n");
			if (kind === "directory") mkdirSync(existing);
			if (kind === "unrelated link") symlinkSync("missing-operator-file", existing);
			const result = setup(f);
			assert.ifError(result.error);
			assert.notEqual(result.status, 0);
			assert.match(result.stderr, /Refusing to replace/);
			if (kind === "file") assert.equal(readFileSync(existing, "utf8"), "Operator-owned instructions.\n");
			if (kind === "directory") assert.ok(lstatSync(existing).isDirectory());
			if (kind === "unrelated link") assert.equal(readlinkSync(existing), "missing-operator-file");
			assert.equal(existsSync(join(f.home, leadResource)), false);
			assertSharedFilesUnchanged(f.home);
		});
	}
}

test("Stow preserves an operator-owned lead definition", t => {
	const f = fixture(t);
	const existing = join(f.home, leadResource);
	mkdirSync(dirname(existing), { recursive: true });
	writeFileSync(existing, "Operator-owned agent; do not overwrite.\n");
	const source = join(f.checkout, "pi", leadResource);
	const originalSource = readFileSync(source, "utf8");
	const result = setup(f);
	assert.ifError(result.error);
	assert.notEqual(result.status, 0);
	assert.ok(lstatSync(existing).isFile());
	assert.equal(readFileSync(existing, "utf8"), "Operator-owned agent; do not overwrite.\n");
	assert.equal(readFileSync(source, "utf8"), originalSource);
	assertSharedFilesUnchanged(f.home);
});

test("dotfiles carries no shared instruction or personal skill copies", () => {
	for (const resource of ["pi/.agents", "pi/.pi/agent/AGENTS.md", "codex/.codex/AGENTS.md"]) {
		assert.throws(() => lstatSync(join(repository, resource)), { code: "ENOENT" });
	}
});

test("lead retains scoped activation and forwards shared worktree policy to children", () => {
	const lead = readFileSync(join(repository, "pi", leadResource), "utf8");
	assert.doesNotMatch(lead, /\/home\/nnofly\//);
	assert.match(lead, /Ordinary Git work[^\n]*without worktree context[^\n]*does not activate/);
	assert.match(lead, /Coordinators read the full skill/);
	assert.match(lead, /non-delegating leaves read its verified `references\/leaf\.md` execution contract before acting/);
	assert.match(lead, /mode-aware settlement/);
	assert.match(lead, /^allowedAgents: scout, worker, reviewer$/m);
	assert.match(lead, /^maxSubagentDepth: 2$/m);
});
