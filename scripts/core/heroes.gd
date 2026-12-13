class_name Heroes
## Описание четырёх героев. Чтобы поменять скорость, силу или цвета — правьте здесь.

const ORDER := ["T", "X", "D", "Y", "Z", "Pi"]


static func data(id: String) -> Dictionary:
	match id:
		"T":
			return {
				"id": "T", "name": "Тобот T",
				"primary": Color("f2c230"), "secondary": Color("3e9e44"), "dark": Color("2b2f36"),
				"glass": Color("8fd6ff"), "eye": Color("7dff6a"),
				"car": "tractor", "speed": 4.4, "power": 1.35, "hp": 130.0, "size": 1.12,
				"super_name": "Терра-зуб",
				"desc": "Силач-строитель. Медленный, но бьёт очень сильно.",
				"super_desc": "Достаёт посох с когтями, зелёная энергия хватает злодея и уничтожает его!",
			}
		"X":
			return {
				"id": "X", "name": "Тобот X",
				"primary": Color("ff8a1f"), "secondary": Color("f6e3c0"), "dark": Color("3b2a22"),
				"glass": Color("9fe0ff"), "eye": Color("39d8ff"),
				"car": "suv", "speed": 5.9, "power": 1.1, "hp": 105.0, "size": 1.0,
				"super_name": "Энергетический удар",
				"desc": "Сильный и ловкий. Хорошо прыгает.",
				"super_desc": "Прыгает, крутится и летит головой прямо в злодея — тот улетает далеко!",
			}
		"D":
			return {
				"id": "D", "name": "Тобот D",
				"primary": Color("9fd83a"), "secondary": Color("f4f7ee"), "dark": Color("3a4a2a"),
				"glass": Color("a8e3ff"), "eye": Color("ffd23a"),
				"car": "mini", "speed": 6.6, "power": 0.85, "hp": 95.0, "size": 0.92,
				"super_name": "Щекотка и скорость",
				"desc": "Самый быстрый. Удары слабее, но очень частые.",
				"super_desc": "Забегает злодею за спину и щекочет! Злодей хохочет и не может драться.",
			}
		"Z":
			return {
				"id": "Z", "name": "Тобот Z",
				"primary": Color("e02a2a"), "secondary": Color("f2f2f2"), "dark": Color("2a2c34"),
				"glass": Color("a8d8ff"), "eye": Color("ffd23a"),
				"car": "minivan", "speed": 5.0, "power": 1.2, "hp": 120.0, "size": 1.06,
				"super_name": "Турбо-торнадо",
				"desc": "Крепкий и надёжный, как семейный минивэн. Держит удар.",
				"super_desc": "Раскручивается в красный вихрь, затягивает злодеев и подбрасывает их в небо!",
			}
		"Pi":
			return {
				"id": "Pi", "name": "Тобот Pi",
				"primary": Color("ff6fb4"), "secondary": Color("fff0f8"), "dark": Color("5a2a48"),
				"glass": Color("ffd0f0"), "eye": Color("7af0ff"),
				"car": "coupe", "speed": 6.0, "power": 0.95, "hp": 100.0, "size": 0.96,
				"super_name": "Пузырь-ловушка",
				"desc": "Ловкая и хитрая. Хороша против толпы.",
				"super_desc": "Выпускает большие розовые пузыри: злодеи застревают в них и улетают вверх!",
			}
		_:
			return {
				"id": "Y", "name": "Тобот Y",
				"primary": Color("2a63d8"), "secondary": Color("38c6f0"), "dark": Color("dfe7f2"),
				"glass": Color("bfefff"), "eye": Color("ff4a4a"),
				"car": "sport", "speed": 5.6, "power": 1.05, "hp": 100.0, "size": 1.0,
				"super_name": "Скоростной пинок",
				"desc": "Мастер ударов ногами. Очень быстрый.",
				"super_desc": "Супербыстрый пинок — злодей улетает очень далеко и сбивает других!",
			}
