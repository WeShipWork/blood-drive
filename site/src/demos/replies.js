// What each demo shows, as plain functions: the page is built with them, and the scripts of the demos call them again.
// The words of the driver come from words.json. «These marks» stand around the part that the reader should look at.
import list from "./words.json" with { type: "json" };

const texts = Object.fromEntries(list.words.map((one) => [one.name, one.text]));

/** A text of the driver with its holes filled. */
export function say(name, holes = {}) {
	return texts[name].replace(/\{(\w+)\}/g, (whole, hole) => holes[hole] ?? whole);
}

/** Text as HTML, with the marked parts in a <mark>. */
export const html = (text) =>
	text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"/g, "&quot;").replaceAll("«", "<mark>").replaceAll("»", "</mark>");

const inline = (value) => {
	if (Array.isArray(value)) return `[${value.map(inline).join(", ")}]`;
	if (value && typeof value === "object") return `{${Object.entries(value).map(([key, one]) => `${JSON.stringify(key)}: ${inline(one)}`).join(", ")}}`;
	return JSON.stringify(value);
};
/** An object with one member on each line. `marked` names the members to look at. */
function lines(object, marked = []) {
	const rows = Object.entries(object).filter(([, value]) => value !== undefined).map(([key, value]) => {
		const row = `${JSON.stringify(key)}: ${inline(value)}`;
		return `  ${marked.includes(key) ? `«${row}»` : row}`;
	});
	return `{\n${rows.join(",\n")}\n}`;
}
const read = { tool: "get_window_state", arguments: { pid: 412, window_id: 7 } };

/* ---- Work: four actions behind the letter ---- */
export const work = [
	{ set: { name: "Name", value: "Ada" } },
	{ click: { name: "Refrigerated" } },
	{ click: { name: "Save" } },
	{ expect: "Saved" },
];
const words = (action) => {
	const [verb, aim] = Object.entries(action)[0];
	return `${verb} "${aim.name ?? aim}"`;
};
/** A call of `computer`. `now` is the action that runs. */
export function call(actions, now = -1) {
	const rows = actions.map((one, at) => (at === now ? `    «${inline(one)}»` : `    ${inline(one)}`));
	return `{\n  "view": 1,\n  "actions": [\n${rows.join(",\n")}\n  ]\n}`;
}
const step = (actions, at) => `${at + 1}. ${words(actions[at])}`;
/** The lines of the reply to `work`, up to the action `done`. */
export const workReply = (done = work.length) =>
	done === 0 ? "…" : work.slice(0, done).map((one, at) => ("expect" in one ? say("seen", { step: step(work, at) }) : `${step(work, at)}: ${say(words(one).includes("Save") ? "sent" : "done")}`)).join("\n");

/* ---- Sent: one click, and what can be proven about it ---- */
export const aims = { box: 'AXCheckBox "Refrigerated"', button: 'AXButton "Save"', gray: 'AXButton "Print"' };
export function sent({ aim, deaf }) {
	const who = aims[aim];
	if (aim === "gray") return { reply: lines({ code: "element_disabled", message: say("disabled", { who }), hint: say("disabled_next") }, ["code"]), verdict: "The app has switched this button off. Blood Drive says so, and it sends nothing." };
	const proven = aim === "box" && !deaf;
	const reply = lines({
		effect: proven ? "confirmed" : "unverifiable",
		route: "accessibility",
		delivery: { mode: "background" },
		evidence: proven ? [{ kind: "value_readback", detail: say("is_now", { now: 1, old: 0 }) }] : undefined,
		summary: say("pressed_mac", { who }),
		hint: proven ? undefined : say("look"),
		next_call: proven ? undefined : read,
	}, proven ? ["effect", "evidence"] : ["effect", "next_call"]);
	const verdict = proven
		? "The box has a value. Blood Drive read it before and after, so it can prove the change."
		: aim === "box"
			? "The value did not change. Blood Drive does not claim a success, and it names the call that shows more."
			: deaf
				? "Nothing happened, and the reply is the same as before. The next call shows it: the window has no word “Saved”."
				: "It worked, but a button has no value to read back. So the agent looks at the window before it goes on.";
	return { reply, verdict };
}
export const sentCall = (aim) => lines({ element_token: { box: "s0000002a:4", button: "s0000002a:5", gray: "s0000002a:6" }[aim] });

/* ---- Steps: one call, and where it stops ---- */
export const three = [{ set: { name: "Name", value: "Ada" } }, { click: { name: "Save" } }, { expect: "Saved" }];
/** `ends` says how each step ended: done, failed or left. */
export function steps({ renamed, slow }) {
	const first = `${step(three, 0)}: ${say("done")}`;
	if (renamed) {
		const no = say("not_sent", { step: step(three, 1), why: say("not_exact", { names: '"Save as"' }) });
		return { ends: ["done", "failed", "left"], reply: `${first}\n«${no}»\n${say("not_run", { n: 3 })}.`, verdict: "“Save as” is not “Save”. The agent gets the near name, and nothing was pressed by guess." };
	}
	const second = `${step(three, 1)}: ${say("sent")}`;
	if (slow) return { ends: ["done", "done", "failed"], reply: `${first}\n${second}\n«${say("not_seen", { step: step(three, 2) })}»`, verdict: "The word did not come in time. The agent knows it, and can look again before it presses twice." };
	return { ends: ["done", "done", "done"], reply: `${first}\n${second}\n«${say("seen", { step: step(three, 2) })}»`, verdict: "Three actions, one call. The last one is the proof: the window shows “Saved”." };
}

/* ---- Limits: a list that only the person can change ---- */
export const place = "/Users/ada/limits.json";
export const apps = { "com.apple.Notes": "Notes", "com.apple.calculator": "Calculator", "com.apple.mail": "Mail" };
export const tools = ["list_windows", "click", "launch_app", "get_desktop_state"];
export const calls = {
	click: { label: "Click in Notes", tool: "click", app: "com.apple.Notes", input: { element_token: "s0000002a:4" } },
	mail: { label: "Start Mail", tool: "launch_app", app: "com.apple.mail", input: { bundle_id: "com.apple.mail" } },
	screen: { label: "Look at the whole screen", tool: "get_desktop_state", input: {} },
};
/** The file. `allowedTools` is null when the person limits no tool. */
export const limitsFile = ({ allowedApps, allowedTools }) => {
	return `{\n  "version": 1,\n  "apps": ${inline(allowedApps)}${allowedTools ? `,\n  "tools": ${inline(allowedTools)}` : ""}\n}`;
};
export function limits({ allowedApps, allowedTools, asks }) {
	const { tool, app, input } = calls[asks];
	const request = `${tool} ${inline(input)}`;
	const no = (code, message, hint) => ({ request, allowed: false, reply: lines({ code, message, hint }, ["code"]) });
	if (allowedTools && !allowedTools.includes(tool)) return no("permission_denied", say("no_tool", { tool: say("the_tool", { tool }) }), say("no_tool_next", { place }));
	const wrong = app
		? allowedApps.includes(app) ? "" : asks === "mail" ? say("none_of_them", { id: app }) : say("token")
		: allowedTools ? "" : say("reaches_more", { tool });
	if (wrong) return no("bounded_resource_outside_manifest", say("no_app", { wrong }), say("no_app_next", { place }));
	const good = {
		click: lines({ effect: "unverifiable", route: "accessibility", delivery: { mode: "background" }, summary: say("pressed_mac", { who: 'AXButton "New Note"' }), hint: say("look"), next_call: read }, ["effect"]),
		mail: say("started", { name: "Mail", pid: 530 }),
		screen: "(a picture of the whole screen)",
	};
	return { request, allowed: true, reply: good[asks] };
}

/* ---- Wait: a script that goes on when the text is gone ---- */
export const patience = 5;
export const script = [
	'const notes = await drive.getApp("Notes");',
	'await notes.click({ role: "button", name: "Export" });',
	'await notes.waitFor({ text: "Exporting" });',
	'await notes.waitFor({ text: "Exporting", gone: true, timeout_ms: 5000 });',
	'return "exported";',
];
export const scriptText = (line = 0) => script.map((one, at) => (at + 1 === line ? `«${one}»` : one)).join("\n");
/** What comes back when the export takes `seconds`. */
export function wait(seconds) {
	const good = seconds < patience;
	const ms = Math.min(seconds, patience) * 1000;
	const what = 'element with text "Exporting"';
	const list = (last) => `calls:\n  1. line 1 get_app ok (3 ms)\n  2. line 2 click ok (40 ms)\n  3. line 3 wait_for ok (57 ms)\n  4. line 4 wait_for ${last}`;
	if (good) return { good, reply: `«${say("script_ok", { ms: ms + 100, n: 4 })}»\n${say("script_value", { value: '"exported"' })}\n${list(`ok (${ms} ms): ${what}${say("is_gone")}`)}` };
	const why = say("did_not_hold", { check: what + say("is_gone"), why: say("still_shown", { what, where: 'Notes window 7 "Letters"', row: 'Text = "Exporting"' }) });
	return { good, reply: `«${say("script_error", { kind: "exception" })} at line 4, call 4 (wait_for)»: wait_for failed: ${why}\n${say("script_after", { ms: ms + 100, n: 4 })}\n${list(`ERROR (${ms} ms)`)}` };
}

/* ---- Systems: the same call, and what each desktop lets a program do ---- */
export const systems = {
	mac: { sign: "MAC", role: "AXButton", kinds: { any: "Every app" } },
	linux: { sign: "LINUX", role: "push button", kinds: { x11: "X11", kde: "KDE Plasma", gnome: "GNOME", cosmic: "COSMIC", sway: "Sway", labwc: "labwc" } },
	windows: { sign: "WINDOWS", role: "Button", kinds: { classic: "Classic app", wpf: "WPF app" } },
};
export function click({ system, kind, spot }) {
	const { role } = systems[system];
	const good = (route, summary, hint) => lines({ effect: "unverifiable", route, delivery: { mode: "background" }, summary, hint, next_call: read }, ["route"]);
	const no = (code, message, hint) => lines({ code, message, hint }, ["code"]);
	if (spot === "button") return { reply: good("accessibility", say("pressed", { who: `${role} "Save"` }), say("look")), verdict: "The call goes to the button itself. This works the same way on every system, also behind other windows.", good: true };
	if (["kde", "gnome", "cosmic"].includes(kind)) return { reply: no("background_unavailable", say("one_pointer"), say("one_pointer_next")), verdict: "This desktop has one pointer, and it is yours. So the agent has to ask you for it.", good: false };
	if (kind === "labwc") return { reply: no("window_place_unknown", say("no_place", { id: 7 }), say("no_place_next")), verdict: "labwc does not say where a window lies. The buttons still work.", good: false };
	if (kind === "wpf") return { reply: no("background_unavailable", say("own_pointer", { kit: "WPF", what: say("by_position") }), say("own_pointer_next")), verdict: "WPF listens only to your own pointer here. So the agent has to ask you for it.", good: false };
	const verdict = kind === "sway" ? "This works while no other window lies over the place. Over a covered place the call is refused." : "The window gets the click, and your pointer stays where it is.";
	return { reply: good("synthetic_events", `${say("clicked")} ${say("point", { app: "Donors", x: 310, y: 184, id: 7 })}`, say("point_next")), verdict, good: true };
}
export const clickCall = (spot) => (spot === "button" ? sentCall("button") : lines({ pid: 412, window_id: 7, x: 310, y: 184 }));
