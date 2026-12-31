import { parts, print } from "./kit.js";
import { limits, limitsFile } from "./replies.js";

const { root, find } = parts("limits");
const ticked = (name) => [...root.querySelectorAll(`input[name="${name}"]:checked`)].map((one) => one.value);
let asks = "mail";

function draw() {
	const some = find("some").checked;
	find("tools").toggleAttribute("data-off", !some);
	for (const one of root.querySelectorAll('input[name="limits-tool"]')) one.disabled = !some;
	const list = { allowedApps: ticked("limits-app"), allowedTools: some ? ticked("limits-tool") : null };
	const { request, reply, allowed } = limits({ ...list, asks });
	print(find("file"), limitsFile(list));
	print(find("call"), request);
	print(find("reply"), reply);
	find("verdict").textContent = allowed ? "Allowed. The call goes through." : "Refused. Nothing was sent.";
	find("verdict").dataset.good = allowed;
	for (const key of find("tries").querySelectorAll("button")) key.setAttribute("aria-pressed", key.value === asks);
}
root.addEventListener("change", draw);
find("tries").addEventListener("click", ({ target }) => {
	const key = target.closest("button");
	if (key) { asks = key.value; draw(); }
});
