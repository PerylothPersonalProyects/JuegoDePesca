(() => {
	const buttons = Array.from(document.querySelectorAll(".cast-button"));
	const hero = document.querySelector(".hero");
	const bucketList = document.getElementById("bucket");
	const counter = document.getElementById("bucket-count");
	if (buttons.length === 0 || !hero || !bucketList || !counter) return;

	const ITEMS = [
		{
			id: "botella",
			name: "Botella con mensaje",
			say: "una botella con mensaje",
			icon: "🍾",
			weight: 2,
			text: "«La pesca todavía está en desarrollo. Volvé pronto.»",
		},
		{
			id: "bota",
			name: "Bota desparejada",
			say: "una bota desparejada",
			icon: "🥾",
			weight: 2,
			text: "«Paciencia: los cimientos ya están puestos.»",
		},
		{
			id: "pez",
			name: "Pez curioso",
			say: "un pez curioso",
			icon: "🐟",
			weight: 2,
			text: "«Dicen que viene una pesca de lo más divertida.»",
		},
		{
			id: "globo",
			name: "Pez globo",
			say: "un pez globo",
			icon: "🐡",
			weight: 2,
			text: "«Se infló de orgullo cuando le contaron del proyecto.»",
		},
		{
			id: "cangrejo",
			name: "Cangrejo gruñón",
			say: "un cangrejo gruñón",
			icon: "🦀",
			weight: 2,
			text: "«Dice que vuelvas cuando la caña esté lista.»",
		},
		{
			id: "calamar",
			name: "Calamar tímido",
			say: "un calamar tímido",
			icon: "🦑",
			weight: 2,
			text: "«Se escondió apenas vio la cámara.»",
		},
		{
			id: "estrella",
			name: "Estrella de mar",
			say: "una estrella de mar",
			icon: "⭐",
			weight: 2,
			text: "«Brilla más cuando la gente juega en equipo.»",
		},
		{
			id: "dorado",
			name: "Pez dorado",
			say: "un pez dorado",
			icon: "🐠",
			weight: 2,
			rare: true,
			text: "«¡Pique legendario! Dicen que trae buena suerte para el lanzamiento.»",
		},
	];

	const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
	const slots = new Map();
	const caught = new Set();
	const catchBoxes = Array.from(document.querySelectorAll(".catch"));
	let lastIndex = -1;
	let busy = false;

	ITEMS.forEach((item) => {
		const li = document.createElement("li");
		li.className = "bucket__slot" + (item.rare ? " is-rare" : "");
		li.dataset.item = item.id;

		const icon = document.createElement("span");
		icon.className = "bucket__icon";
		icon.setAttribute("aria-hidden", "true");
		icon.textContent = "?";

		const name = document.createElement("span");
		name.className = "bucket__name";
		name.textContent = "Por pescar";

		li.append(icon, name);
		bucketList.append(li);
		slots.set(item.id, { li, icon, name });
	});

	buttons.forEach((button) => {
		button.hidden = false;
	});

	function updateCount() {
		const total = ITEMS.length;
		const found = caught.size;
		counter.textContent =
			found === total ? "¡Balde completo! " + found + " de " + total : "Tu balde: " + found + " de " + total;
	}

	function pickItem() {
		const totalWeight = ITEMS.reduce((sum, item) => sum + item.weight, 0);
		let roll = Math.random() * totalWeight;
		let index = 0;
		for (let i = 0; i < ITEMS.length; i++) {
			roll -= ITEMS[i].weight;
			if (roll < 0) {
				index = i;
				break;
			}
		}
		if (index === lastIndex) index = (index + 1) % ITEMS.length;
		lastIndex = index;
		return ITEMS[index];
	}

	function showCatch(target, item) {
		if (!target) return;
		const label = document.createElement("strong");
		label.textContent = "¡Pescaste " + item.say + "! ";
		const note = document.createElement("span");
		note.textContent = item.text;
		target.replaceChildren(label, note);
		target.classList.toggle("catch--rare", Boolean(item.rare));
		target.hidden = false;
	}

	function collect(item) {
		const slot = slots.get(item.id);
		if (!slot) return;
		const firstTime = !caught.has(item.id);
		caught.add(item.id);
		slot.icon.textContent = item.icon;
		slot.name.textContent = item.name;
		slot.li.classList.add("is-caught");
		if (firstTime) {
			slot.li.classList.remove("is-new");
			void slot.li.offsetWidth;
			slot.li.classList.add("is-new");
		}
	}

	function cast(trigger) {
		if (busy) return;
		busy = true;

		const item = pickItem();
		const instant = reduceMotion.matches;
		const target = document.getElementById("catch-" + (trigger.dataset.catch || "hero"));

		buttons.forEach((button) => {
			button.disabled = true;
			if (button === trigger) {
				button.textContent = instant ? "Lanzar de nuevo" : "Esperando el pique…";
			}
		});
		catchBoxes.forEach((box) => {
			box.hidden = true;
		});

		hero.classList.remove("is-casting");
		void hero.offsetWidth;
		hero.classList.add("is-casting");

		window.setTimeout(
			() => {
				hero.classList.remove("is-casting");
				collect(item);
				updateCount();
				showCatch(target, item);
				buttons.forEach((button) => {
					button.disabled = false;
					button.textContent = "Lanzar de nuevo";
				});
				busy = false;
			},
			instant ? 0 : 950,
		);
	}

	buttons.forEach((button) => {
		button.addEventListener("click", () => cast(button));
	});

	updateCount();
})();
