class_name Heroes
## Описание героев. Чтобы поменять скорость, силу или цвета — правьте здесь.
## primary — основной цвет, secondary — второй, accent — третий, rim — цвет дисков колёс.

const ORDER := ["T", "X", "D", "Y", "Z", "Pi", "W", "H", "P", "L", "B", "E", "S", "A", "TW"]


static func data(id: String) -> Dictionary:
	match id:
		"T":
			return {
				"id": "T", "name": "Тобот T",
				"primary": Color("f2ac1c"), "secondary": Color("3f9a3c"), "accent": Color("3a3d44"), "dark": Color("2b2f36"),
				"glass": Color("8fd6ff"), "eye": Color("7dff6a"), "rim": Color("4caf48"),
				"car": "tractor", "rig": "t_heavy", "speed": 4.4, "power": 1.35, "hp": 130.0, "size": 1.12,
				"super_name": "Терра-зуб",
				"desc": "Силач-строитель. Медленный, но бьёт очень сильно.",
				"super_desc": "Достаёт посох с когтями, зелёная энергия хватает злодея и уничтожает его!",
			}
		"X":
			return {
				"id": "X", "name": "Тобот X",
				"primary": Color("ff8414"), "secondary": Color("f4ead8"), "accent": Color("3a3d44"), "dark": Color("3b2a22"),
				"glass": Color("9fe0ff"), "eye": Color("39d8ff"), "rim": Color("cfd4dc"),
				"car": "suv", "rig": "x_armor", "speed": 5.9, "power": 1.1, "hp": 105.0, "size": 1.0,
				"super_name": "Энергетический удар",
				"desc": "Сильный и ловкий. Хорошо прыгает.",
				"super_desc": "Прыгает, крутится и летит головой прямо в злодея — тот улетает далеко!",
			}
		"D":
			return {
				"id": "D", "name": "Тобот D",
				"primary": Color("cfdc3c"), "secondary": Color("f4f7ee"), "accent": Color("4a5a2a"), "dark": Color("3a4a2a"),
				"glass": Color("a8e3ff"), "eye": Color("ffd23a"), "rim": Color("eef0f2"),
				"car": "mini", "rig": "d_light", "speed": 6.6, "power": 0.85, "hp": 95.0, "size": 0.92,
				"super_name": "Щекотка и скорость",
				"desc": "Самый быстрый. Удары слабее, но очень частые.",
				"super_desc": "Забегает злодею за спину и щекочет! Злодей хохочет и не может драться.",
			}
		"Y":
			return {
				"id": "Y", "name": "Тобот Y",
				"primary": Color("1f9be0"), "secondary": Color("38c6f0"), "accent": Color("1d2026"), "dark": Color("dfe7f2"),
				"glass": Color("bfefff"), "eye": Color("ff4a4a"), "rim": Color("c9ced6"),
				"car": "sport", "rig": "x12_noshield", "speed": 5.6, "power": 1.05, "hp": 100.0, "size": 1.0,
				"super_name": "Скоростной пинок",
				"desc": "Мастер ударов ногами. Очень быстрый.",
				"super_desc": "Супербыстрый пинок — злодей улетает очень далеко и сбивает других!",
			}
		"Z":
			return {
				"id": "Z", "name": "Тобот Z",
				"primary": Color("e0262a"), "secondary": Color("f2f2f2"), "accent": Color("2a2c34"), "dark": Color("2a2c34"),
				"glass": Color("a8d8ff"), "eye": Color("ffd23a"), "rim": Color("3a3d44"),
				"car": "minivan", "rig": "z_bulky", "speed": 5.0, "power": 1.2, "hp": 120.0, "size": 1.06,
				"super_name": "Турбо-торнадо",
				"desc": "Крепкий и надёжный, как семейный минивэн. Держит удар.",
				"super_desc": "Раскручивается в красный вихрь, затягивает злодеев и подбрасывает их в небо!",
			}
		"Pi":
			return {
				"id": "Pi", "name": "Тобот Pi",
				"primary": Color("ff6ec4"), "secondary": Color("f6f2f8"), "accent": Color("d0359e"), "dark": Color("5a2a48"),
				"glass": Color("ffd0f0"), "eye": Color("7af0ff"), "rim": Color("c9ced6"),
				"car": "lambo", "rig": "pi_warrior", "speed": 6.0, "power": 0.95, "hp": 100.0, "size": 0.96,
				"super_name": "Пузырь-ловушка",
				"desc": "Ловкая и хитрая. Хороша против толпы.",
				"super_desc": "Выпускает большие розовые пузыри: злодеи застревают в них и улетают вверх!",
			}
		"W":
			return {
				"id": "W", "name": "Тобот W",
				"primary": Color("eef1f5"), "secondary": Color("2f8fe8"), "accent": Color("8f98a6"), "dark": Color("2a2e36"),
				"glass": Color("9fe0ff"), "eye": Color("39e8ff"), "rim": Color("3a3d44"),
				"car": "cross", "rig": "x12", "speed": 5.4, "power": 1.1, "hp": 110.0, "size": 1.02,
				"super_name": "Молния-разряд",
				"desc": "Умный и точный. Бьёт током.",
				"super_desc": "Поднимает руки — с неба бьют молнии по всем злодеям рядом!",
			}
		"P":
			return {
				"id": "P", "name": "Тобот P",
				"primary": Color("2a6cf0"), "secondary": Color("f4f6fa"), "accent": Color("ff3a3a"), "dark": Color("1d2436"),
				"glass": Color("9fd0ff"), "eye": Color("7df0ff"), "rim": Color("c9ced6"),
				"car": "moped", "rig": "patrol", "speed": 6.2, "power": 0.95, "hp": 100.0, "size": 0.98,
				"super_name": "Сирена-таран",
				"desc": "Патрульный. Самый шустрый, на мопеде догонит любого.",
				"super_desc": "Включает мигалку и на мопеде проносится сквозь всех злодеев!",
			}
		"L":
			return {
				"id": "L", "name": "Огнеборец L",
				"primary": Color("e0262a"), "secondary": Color("ffc21a"), "accent": Color("2e3238"), "dark": Color("3a1a1e"),
				"glass": Color("9fd0ff"), "eye": Color("ffd23a"), "rim": Color("c9ced6"),
				"car": "firetruck", "rig": "medic", "speed": 5.0, "power": 1.1, "hp": 125.0, "size": 1.06,
				"super_name": "Водяная пушка",
				"desc": "Пожарный. Превращается в пожарную машину и тушит любой огонь.",
				"super_desc": "Становится пожарной машиной и бьёт мощной струёй воды: злодеи улетают, пожары гаснут!",
			}
		"B":
			return {
				"id": "B", "name": "Тобот B",
				"primary": Color("8a5cf0"), "secondary": Color("2e3038"), "accent": Color("ffb020"), "dark": Color("23202e"),
				"glass": Color("9fd0ff"), "eye": Color("ff5a3a"), "rim": Color("6a6e78"),
				"car": "tank", "rig": "b_tank", "speed": 4.2, "power": 1.4, "hp": 150.0, "size": 1.1,
				"super_name": "Лазерный меч",
				"desc": "Броневой. Медленный, но очень крепкий — превращается в танк.",
				"super_desc": "Достаёт лазерный меч, крутится вихрем и пускает огненную волну!",
			}
		"E":
			return {
				"id": "E", "name": "Тобот E",
				"primary": Color("ff9a1a"), "secondary": Color("5a5cf0"), "accent": Color("2e3038"), "dark": Color("2a2030"),
				"glass": Color("9fd0ff"), "eye": Color("ffe14a"), "rim": Color("8a8e98"),
				"car": "train", "rig": "r_train", "speed": 4.8, "power": 1.25, "hp": 135.0, "size": 1.05,
				"super_name": "Экспресс",
				"desc": "Машинист. Превращается в скоростной поезд.",
				"super_desc": "Гудит и мчится поездом через весь экран, сбивая всех злодеев на пути!",
			}
		"S":
			return {
				"id": "S", "name": "Тобот S",
				"primary": Color("ffc81e"), "secondary": Color("2a2c34"), "accent": Color("e0303c"), "dark": Color("3a2a10"),
				"glass": Color("9fd0ff"), "eye": Color("7df0ff"), "rim": Color("c9ced6"),
				"car": "griffon", "rig": "cowgirl", "speed": 5.8, "power": 1.05, "hp": 110.0, "size": 1.0,
				"super_name": "Спасательное лассо",
				"desc": "Отважная спасательница. Превращается в жёлтый вертолёт.",
				"super_desc": "Взлетает вертолётом, ловит злодеев светящимся лассо, поднимает в небо и роняет!",
			}
		"A":
			return {
				"id": "A", "name": "Тобот A",
				"primary": Color("1c2f6e"), "secondary": Color("f2f5fa"), "accent": Color("39b8ff"), "dark": Color("121a36"),
				"glass": Color("9fd0ff"), "eye": Color("5ad8ff"), "rim": Color("c9ced6"),
				"car": "ioniq", "rig": "a_sleek", "speed": 6.0, "power": 1.05, "hp": 105.0, "size": 1.0,
				"super_name": "Электро-рывок",
				"desc": "Электромобиль Hyundai Ioniq 6. Быстрый и бесшумный, бьёт током.",
				"super_desc": "Заряжается и проносится синей молнией сквозь всех злодеев, а в конце — электро-волна!",
			}
		"TW", "TB":
			# Тобот Твинс: два брата. В меню — карточка «TW», в игре — синий брат TB и красный TR.
			return {
				"id": "TB" if id == "TB" else "TW", "name": "Тобот Твинс" if id == "TW" else "Твинс-синий",
				"primary": Color("1f6ff0"), "secondary": Color("e8f0ff"), "accent": Color("ff3a3a"), "dark": Color("16234a"),
				"glass": Color("9fd0ff"), "eye": Color("7df0ff"), "rim": Color("c9ced6"),
				"car": "mini", "rig": "twin_blue", "speed": 5.8, "power": 1.0, "hp": 100.0, "size": 0.98,
				"super_name": "Соединение братьев",
				"desc": "Два брата-робота! Оба превращаются в мини-купер: синий и красный. Back / P — сменить брата.",
				"super_desc": "Братья соединяются в огромного робота и бьют по земле сверхударом!",
				"twins": true,
			}
		"TR":
			return {
				"id": "TR", "name": "Твинс-красный",
				"primary": Color("e8262c"), "secondary": Color("f4f2ee"), "accent": Color("1f6ff0"), "dark": Color("3a1416"),
				"glass": Color("ffd0c8"), "eye": Color("ffd23a"), "rim": Color("3a3d44"),
				"car": "mini", "rig": "twin_red", "speed": 5.3, "power": 1.12, "hp": 115.0, "size": 1.04,
				"super_name": "Соединение братьев",
				"desc": "Красный брат-силач, превращается в красный мини-купер.",
				"super_desc": "Братья соединяются в огромного робота и бьют по земле сверхударом!",
				"twins": true,
			}
		_:
			return {
				"id": "H", "name": "Тобот H",
				"primary": Color("24407e"), "secondary": Color("e2383a"), "accent": Color("eef1f5"), "dark": Color("1d2436"),
				"glass": Color("9fd0ff"), "eye": Color("ffd23a"), "rim": Color("c9ced6"),
				"car": "heli", "rig": "h_winged", "speed": 5.2, "power": 1.1, "hp": 115.0, "size": 1.06,
				"super_name": "Ракетный залп",
				"desc": "Летает! Сверху видит всех злодеев.",
				"super_desc": "Взлетает на винте и выпускает ракеты по всем злодеям на экране!",
			}
