import { aim, parts, pause, print, tap } from "./kit.js";
import { call, steps, three } from "./replies.js";

const { root, find } = parts("steps");
const [drop, name, save, saved] = ["drop", "name", "save", "saved"].map(find);
const points = [...find("line").children];
let run = 0;

async function send() {
	const mine = ++run;
	const { ends, reply, verdict } = steps({ renamed: find("renamed").checked, slow: find("slow").checked });
	for (const point of points) point.dataset.is = "waits";
	name.textContent = "\u00a0";
	save.textContent = find("renamed").checked ? "Save as" : "Save";
	saved.classList.add("off");
	aim(drop, name);
	print(find("reply"), "…");
	find("verdict").textContent = "The call runs.";
	for (const [at, end] of ends.entries()) {
		if (end !== "left") {
			points[at].dataset.is = "runs";
			print(find("call"), call(three, at));
			await pause(at === 2 && end === "failed" ? 1500 : 650);
			if (mine !== run) return;
			if (at === 0) { tap(drop); name.textContent = "Ada"; if (ends[1] === "done") aim(drop, save); }
			if (at === 1 && end === "done") tap(drop);
			if (at === 2 && end === "done") saved.classList.remove("off");
		}
		points[at].dataset.is = end;
	}
	print(find("call"), call(three));
	print(find("reply"), reply);
	find("verdict").textContent = verdict;
}
find("start").addEventListener("click", send);
root.querySelector(".hands").addEventListener("change", send);
aim(drop, save);
new ResizeObserver(() => aim(drop, save)).observe(find("stage"));
