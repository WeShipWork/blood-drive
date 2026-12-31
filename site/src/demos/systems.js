import { chosen, parts, print } from "./kit.js";
import { click, clickCall } from "./replies.js";

const { root, find } = parts("systems");
root.addEventListener("change", () => {
	const system = chosen(root, "system");
	const spot = chosen(root, "spot");
	for (const one of root.querySelectorAll("[data-of]")) one.hidden = one.dataset.of !== system;
	const { reply, verdict, good } = click({ system, spot, kind: chosen(root, `kind-${system}`) ?? "any" });
	print(find("call"), clickCall(spot));
	print(find("reply"), reply);
	find("verdict").textContent = verdict;
	find("verdict").dataset.good = good;
});
