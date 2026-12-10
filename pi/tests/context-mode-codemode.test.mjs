import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { codemodeContextApi } from "../.pi/agent/extensions/context-mode-codemode.ts";

function fixture() {
	const registered = [];
	const hooks = new Map();
	const pi = {
		registerTool(tool) { assert.equal(this, pi); registered.push(tool); },
		on(name, callback) { assert.equal(this, pi); hooks.set(name, callback); },
		marker: "preserved",
	};
	return { api: codemodeContextApi(pi), registered, hooks };
}

test("ctx tools retain handlers, schemas, and descriptions but become codemode-only", () => {
	const { api, registered } = fixture();
	const execute = async () => "result";
	const tool = { name: "ctx_execute", description: "Full upstream schema documentation", parameters: { type: "object" }, execute, exposure: "direct" };
	api.registerTool(tool);
	assert.deepEqual(registered[0], { ...tool, exposure: "codemode" });
	assert.equal(registered[0].execute, execute);
	assert.equal(registered[0].parameters, tool.parameters);
	assert.equal(tool.exposure, "direct", "upstream definition is not mutated");
});

test("lazy registrations and lifecycle hooks survive without rebinding their context", async () => {
	const { api, hooks, registered } = fixture();
	let shutdown = false;
	api.on("before_agent_start", async () => api.registerTool({ name: "ctx_search" }));
	api.on("context", () => ({ messages: [{ role: "user", content: "memory" }] }));
	api.on("session_shutdown", () => { shutdown = true; });
	assert.equal(registered.length, 0);
	await hooks.get("before_agent_start")();
	assert.equal(registered[0].exposure, "codemode");
	assert.equal(hooks.get("context")().messages[0].content, "memory");
	hooks.get("session_shutdown")();
	assert.equal(shutdown, true);
	assert.equal(api.marker, "preserved");
});

test("unrelated tool exposure stays untouched", () => {
	const { api, registered } = fixture();
	const tool = { name: "unrelated", exposure: "direct" };
	api.registerTool(tool);
	assert.equal(registered[0], tool);
});

const settings = JSON.parse(readFileSync(new URL("../.pi/agent/settings.json", import.meta.url), "utf8"));
const mcp = JSON.parse(readFileSync(new URL("../.pi/agent/mcp.json", import.meta.url), "utf8"));
const lead = readFileSync(new URL("../.pi/agent/agents/lead.md", import.meta.url), "utf8");

test("one context-mode provider preserves packaged skills without duplicate MCP exposure", () => {
	const providers = settings.packages.filter(value => (typeof value === "string" ? value : value.source) === "npm:context-mode");
	assert.equal(providers.length, 1);
	assert.deepEqual(providers[0].extensions, []);
	assert.equal(providers[0].skills, undefined, "upstream skills still load");
	assert.equal(mcp.mcpServers["context-mode"], undefined);
});

test("child allowlists name the tools and load their provider; review stays shell-free", () => {
	const overrides = settings.subagents.agentOverrides;
	for (const role of ["scout", "worker", "lead"]) {
		assert.deepEqual(overrides[role].subagentOnlyExtensions, ["~/.pi/agent/extensions/context-mode-codemode.ts"]);
		const tools = role === "lead" ? lead.match(/^tools: (.*)$/m)[1].split(", ") : overrides[role].tools;
		for (const name of ["codemode", "ctx_execute", "ctx_execute_file", "ctx_search", "ctx_index"]) assert.ok(tools.includes(name), `${role}: ${name}`);
		if (role !== "lead") assert.ok(!tools.includes("subagent"));
	}
	assert.equal(overrides.reviewer.tools, undefined, "retain the bundled read-only allowlist");
	assert.equal(overrides.scout.thinking, "low");
	assert.equal(overrides.worker.thinking, "medium");
	assert.equal(overrides.lead.thinking, "medium");
	assert.equal(overrides.reviewer.thinking, "high");
});
