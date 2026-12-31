(() => {
	const button = document.getElementById("cast-button");
	const catchBox = document.getElementById("catch");
	const hero = document.querySelector(".hero");
	if (!button || !catchBox || !hero) return;

	const CATCHES = [
		{
			name: "una botella con mensaje",
			note: "«La pesca todavía está en desarrollo. Volvé pronto.»",
		},
		{
			name: "una bota desparejada",
			note: "«Paciencia: los cimientos ya están puestos.»",
		},
		{
			name: "un pez curioso",
			note: "«¿Ya viste la hoja de ruta? Ahí abajo está todo.»",
		},
		{
			name: "una estrella de mar",
			note: "«El código está en GitHub, por si querés espiar.»",
		},
		{
			name: "un anzuelo sin suerte",
			note: "«Hoy no picó nada… probá otra vez.»",
		},
	];

	const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
	let lastIndex = -1;
	let busy = false;

	button.hidden = false;

	function pickCatch() {
		let index = Math.floor(Math.random() * CATCHES.length);
		if (index === lastIndex) index = (index + 1) % CATCHES.length;
		lastIndex = index;
		return CATCHES[index];
	}

	button.addEventListener("click", () => {
		if (busy) return;
		busy = true;

		const caught = pickCatch();
		const instant = reduceMotion.matches;

		button.disabled = true;
		button.textContent = instant ? "Lanzar de nuevo" : "Esperando el pique…";
		catchBox.hidden = true;

		hero.classList.remove("is-casting");
		void hero.offsetWidth;
		hero.classList.add("is-casting");

		window.setTimeout(
			() => {
				const label = document.createElement("strong");
				label.textContent = "Pescaste " + caught.name + ". ";
				const note = document.createElement("span");
				note.textContent = caught.note;

				catchBox.replaceChildren(label, note);
				catchBox.hidden = false;
				button.disabled = false;
				button.textContent = "Lanzar de nuevo";
				busy = false;
			},
			instant ? 0 : 950,
		);

		window.setTimeout(
			() => {
				hero.classList.remove("is-casting");
			},
			instant ? 0 : 1000,
		);
	});
})();
