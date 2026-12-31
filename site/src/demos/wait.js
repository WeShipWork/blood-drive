import { parts, pause, print } from "./kit.js";
import { patience, scriptText, wait } from "./replies.js";

const { find } = parts("wait");
const [slider, works, level, verdict, press] = ["slider", "works", "level", "verdict", "export"].map(find);
const label = (n) => `${n} ${n === 1 ? "second" : "seconds"}`;
let run = 0;

slider.addEventListener("input", () => { find("seconds").textContent = label(Number(slider.value)); });

find("start").addEventListener("click", async () => {
	const mine = ++run;
	const seconds = Number(slider.value);
	const { good, reply } = wait(seconds);
	const line = async (n, ms) => { print(find("call"), scriptText(n)); await pause(ms); return mine === run; };
	print(find("reply"), "…");
	works.classList.add("off");
	verdict.textContent = "The script runs.";
	if (!(await line(1, 400))) return;
	press.classList.add("down");
	if (!(await line(2, 400))) return;
	press.classList.remove("down");
	level.style.scale = "0 1";
	works.classList.remove("off");
	if (!(await line(3, 300))) return;
	for (let tenth = 0; tenth < Math.min(seconds, patience) * 10; tenth += 1) {
		level.style.scale = `${(tenth + 1) / (seconds * 10)} 1`;
		if (!(await line(4, 100))) return;
	}
	if (good) {
		works.classList.add("off");
		if (!(await line(5, 300))) return;
	}
	print(find("call"), scriptText(good ? 0 : 4));
	print(find("reply"), reply);
	verdict.textContent = good ? `The text was gone after ${label(seconds)}, and the script went on.` : `The text was still there after ${label(patience)}. The script stopped, and did not pretend.`;
});
