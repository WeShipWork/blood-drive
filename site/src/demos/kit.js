// Small helpers that the scripts of the demos share.
import { html } from "./replies.js";

export const calm = () => matchMedia("(prefers-reduced-motion: reduce)").matches;
export const pause = (ms) => new Promise((go) => setTimeout(go, ms));

/** Finds the parts of one demo by the name in their `data-part`. */
export function parts(id) {
	const root = document.getElementById(id);
	const find = (name) => root.querySelector(`[data-part="${name}"]`);
	return { root, find };
}

/** Puts text into a sheet. Only a real change is drawn again. */
export function print(sheet, text) {
	const code = sheet.querySelector("[data-now]");
	const next = html(text);
	if (code.innerHTML === next) return;
	code.innerHTML = next;
	sheet.dataset.new = sheet.dataset.new === "a" ? "b" : "a";
}

/** Moves the drop of the agent so that its tip lies on `target`. */
export function aim(drop, target) {
	const stage = drop.offsetParent.getBoundingClientRect();
	const at = target.getBoundingClientRect();
	const x = at.left - stage.left + (target.classList.contains("tick") ? 13 : Math.min(at.width * 0.6, 60));
	const y = at.top - stage.top + at.height * 0.6;
	drop.style.inset = "0 auto auto 0";
	drop.style.translate = `${Math.round(x)}px ${Math.round(y)}px`;
}

/** The drop makes a ring where it clicks. */
export function tap(drop) {
	drop.classList.remove("taps");
	void drop.offsetWidth;
	drop.classList.add("taps");
}

export const chosen = (root, name) => root.querySelector(`input[name="${name}"]:checked`)?.value;
