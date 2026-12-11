import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { readFile } from "node:fs/promises";
import { homedir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

/** Preserve upstream memory/lifecycle behavior; expose ctx tools on demand through codemode. */
export function codemodeContextApi(pi: ExtensionAPI): ExtensionAPI {
	return new Proxy(pi, {
		get(target, property, receiver) {
			if (property === "registerTool") {
				return (tool: Parameters<ExtensionAPI["registerTool"]>[0]) =>
					target.registerTool(tool.name.startsWith("ctx_") ? { ...tool, exposure: "codemode" } : tool);
			}
			const value = Reflect.get(target, property, receiver);
			return typeof value === "function" ? value.bind(target) : value;
		},
	});
}

export default async function contextModeCodemode(pi: ExtensionAPI) {
	const packageDir = join(homedir(), ".pi/agent/npm/node_modules/context-mode");
	const manifest = JSON.parse(await readFile(join(packageDir, "package.json"), "utf8"));
	const entry = manifest.pi?.extensions?.[0];
	if (typeof entry !== "string" || !entry) throw new Error("context-mode package has no Pi extension entry point");
	const upstream = pathToFileURL(join(packageDir, entry));
	const { default: activate } = await import(upstream.href);
	if (typeof activate !== "function") throw new Error("context-mode Pi extension has no default initializer");
	await activate(codemodeContextApi(pi));
}
