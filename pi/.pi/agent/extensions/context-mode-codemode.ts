import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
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
	// Load only this wrapper, not the package extension as well. No installed package is modified.
	const upstream = pathToFileURL(join(homedir(), ".pi/agent/npm/node_modules/context-mode/build/adapters/pi/extension.js"));
	const { default: activate } = await import(upstream.href);
	if (typeof activate !== "function") throw new Error("context-mode Pi extension has no default initializer");
	await activate(codemodeContextApi(pi));
}
