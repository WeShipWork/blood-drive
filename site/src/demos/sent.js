import { aim, chosen, parts, print, tap } from "./kit.js";
import { sent, sentCall } from "./replies.js";

const { root, find } = parts("sent");
const [drop, box, saved, deaf, verdict] = ["drop", "box", "saved", "deaf", "verdict"].map(find);
const place = () => aim(drop, find(chosen(root, "sent-aim")));

root.querySelector(".hands").addEventListener("change", () => {
	const now = { aim: chosen(root, "sent-aim"), deaf: deaf.checked };
	const { reply, verdict: words } = sent(now);
	place();
	if (now.aim !== "gray") tap(drop);
	box.classList.toggle("on", now.aim === "box" && !now.deaf);
	saved.classList.toggle("off", now.aim !== "button" || now.deaf);
	print(find("call"), sentCall(now.aim));
	print(find("reply"), reply);
	verdict.textContent = words;
});
place();
new ResizeObserver(place).observe(find("stage"));
