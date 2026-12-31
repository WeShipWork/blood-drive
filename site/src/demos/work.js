import { aim, calm, parts, pause, print, tap } from "./kit.js";
import { call, work, workReply } from "./replies.js";

const { find } = parts("work");
const [start, drop, letter, name, cold, save, saved, verdict] = ["start", "drop", "letter", "name", "cold", "save", "saved", "verdict"].map(find);
let typed = 0;
let runs = false;

letter.addEventListener("input", () => { if (runs) typed += 1; });

const acts = [
	{ at: name, does: async () => { for (const n of [1, 2, 3]) { name.textContent = "Ada".slice(0, n); await pause(150); } } },
	{ at: cold, does: () => cold.classList.add("on") },
	{ at: save, does: () => save.classList.add("down") },
	{ at: saved, does: () => { save.classList.remove("down"); saved.classList.remove("off"); } },
];

start.addEventListener("click", async () => {
	letter.focus({ preventScroll: true });
	letter.setSelectionRange(letter.value.length, letter.value.length);
	if (runs) return;
	runs = true;
	typed = 0;
	name.textContent = "\u00a0";
	cold.classList.remove("on");
	saved.classList.add("off");
	print(find("reply"), workReply(0));
	verdict.textContent = "The agent works. Go on with your letter.";
	for (const [at, act] of acts.entries()) {
		print(find("call"), call(work, at));
		if (act.at !== saved) aim(drop, act.at);
		await pause(calm() ? 900 : 1100);
		if (act.at !== saved) tap(drop);
		await act.does();
		await pause(500);
	}
	print(find("call"), call(work));
	print(find("reply"), workReply());
	verdict.textContent = typed
		? `The agent saved the form. Meanwhile your letter took ${typed} ${typed === 1 ? "change" : "changes"} from you, and it never lost the keyboard.`
		: "The agent saved the form. You typed nothing. It did not mind.";
	runs = false;
});

aim(drop, save);
new ResizeObserver(() => { if (!runs) aim(drop, save); }).observe(find("stage"));
