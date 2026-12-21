#include "Core/XMTTypes.h"

FLinearColor XMT::Hex(const TCHAR* Hex)
{
	return FLinearColor(FColor::FromHex(FString(Hex)));
}

const TArray<FXMTHeroDef>& XMT::Heroes()
{
	static TArray<FXMTHeroDef> List;
	if (List.Num() > 0)
	{
		return List;
	}

	auto Add = [](const TCHAR* Id, const TCHAR* Name, const TCHAR* Role, const TCHAR* P, const TCHAR* S, const TCHAR* E,
		const TCHAR* Rig, const TCHAR* Car, float Speed, float Power, float HP, float Size, EXMTSuper Super,
		const TCHAR* SuperName, const TCHAR* Desc, const TCHAR* SuperDesc)
	{
		FXMTHeroDef D;
		D.Id = FName(Id);
		D.Name = Name;
		D.Role = Role;
		D.Primary = XMT::Hex(P);
		D.Secondary = XMT::Hex(S);
		D.Eye = XMT::Hex(E);
		D.Rig = Rig;
		D.Car = Car;
		D.Speed = Speed;
		D.Power = Power;
		D.HP = HP;
		D.Size = Size;
		D.Super = Super;
		D.SuperName = SuperName;
		D.Desc = Desc;
		D.SuperDesc = SuperDesc;
		List.Add(D);
	};

	Add(TEXT("T"), TEXT("Тобот T"), TEXT("ТЯЖЁЛЫЙ ШТУРМОВИК"), TEXT("f2ac1c"), TEXT("3f9a3c"), TEXT("7dff6a"),
		TEXT("robots/t_heavy"), TEXT("cars/tractor"), 4.4f, 1.35f, 130.f, 1.12f, EXMTSuper::TerraTooth,
		TEXT("Терра-зуб"), TEXT("Силач-строитель. Медленный, но бьёт очень сильно."),
		TEXT("Посох с когтями выпускает зелёную энергию: она хватает злодея и уничтожает его."));
	Add(TEXT("X"), TEXT("Тобот X"), TEXT("УНИВЕРСАЛ"), TEXT("ff8414"), TEXT("f4ead8"), TEXT("39d8ff"),
		TEXT("robots/x_armor"), TEXT("cars/suv"), 5.9f, 1.1f, 105.f, 1.0f, EXMTSuper::SpinDash,
		TEXT("Энергетический удар"), TEXT("Сильный и ловкий. Хорошо прыгает."),
		TEXT("Прыгает, закручивается и летит головой прямо в злодея. Тот улетает далеко."));
	Add(TEXT("D"), TEXT("Тобот D"), TEXT("РАЗВЕДЧИК"), TEXT("cfdc3c"), TEXT("f4f7ee"), TEXT("ffd23a"),
		TEXT("robots/d_light"), TEXT("cars/mini"), 6.6f, 0.85f, 95.f, 0.92f, EXMTSuper::Tickle,
		TEXT("Щекотка и скорость"), TEXT("Самый быстрый. Удары слабее, но очень частые."),
		TEXT("Молнией забегает за спину и щекочет. Злодеи хохочут и не могут драться."));
	Add(TEXT("Y"), TEXT("Тобот Y"), TEXT("МАСТЕР УДАРОВ НОГАМИ"), TEXT("1f9be0"), TEXT("38c6f0"), TEXT("ff4a4a"),
		TEXT("x12_mech_noshield"), TEXT("cars/sport"), 5.6f, 1.05f, 100.f, 1.0f, EXMTSuper::SpeedKick,
		TEXT("Скоростной пинок"), TEXT("Очень быстрый, бьёт ногами."),
		TEXT("Сверхбыстрый пинок: злодей улетает и сбивает остальных, как кегли."));
	Add(TEXT("Z"), TEXT("Тобот Z"), TEXT("ЗАЩИТНИК"), TEXT("e0262a"), TEXT("f2f2f2"), TEXT("ffd23a"),
		TEXT("robots/z_bulky"), TEXT("cars/minivan"), 5.0f, 1.2f, 120.f, 1.06f, EXMTSuper::Shockwave,
		TEXT("Турбо-торнадо"), TEXT("Крепкий и надёжный. Держит удар."),
		TEXT("Красный вихрь затягивает злодеев и подбрасывает их в небо."));
	Add(TEXT("Pi"), TEXT("Тобот Pi"), TEXT("ЛОВКАЧ"), TEXT("ff6ec4"), TEXT("f6f2f8"), TEXT("7af0ff"),
		TEXT("robots/pi_warrior"), TEXT("cars/lambo"), 6.0f, 0.95f, 100.f, 0.96f, EXMTSuper::Shockwave,
		TEXT("Пузырь-ловушка"), TEXT("Ловкая и хитрая. Хороша против толпы."),
		TEXT("Большие пузыри ловят злодеев и уносят вверх."));
	Add(TEXT("W"), TEXT("Тобот W"), TEXT("ИНЖЕНЕР"), TEXT("eef1f5"), TEXT("2f8fe8"), TEXT("39e8ff"),
		TEXT("x12_mech"), TEXT("cars/cross"), 5.4f, 1.1f, 110.f, 1.02f, EXMTSuper::Shockwave,
		TEXT("Молния-разряд"), TEXT("Умный и точный. Бьёт током."),
		TEXT("С неба бьют молнии по всем злодеям рядом."));
	Add(TEXT("H"), TEXT("Тобот H"), TEXT("ПИЛОТ"), TEXT("23336e"), TEXT("e0303c"), TEXT("7df0ff"),
		TEXT("robots/h_winged"), TEXT("cars/heli"), 5.2f, 1.1f, 112.f, 1.02f, EXMTSuper::Shockwave,
		TEXT("Ракетный залп"), TEXT("Пилот вертолёта. Бьёт с воздуха."),
		TEXT("Взлетает на винте и выпускает ракеты по всем злодеям."));
	Add(TEXT("P"), TEXT("Тобот P"), TEXT("ПАТРУЛЬ"), TEXT("2a6cf0"), TEXT("f4f6fa"), TEXT("7df0ff"),
		TEXT("robots/patrol"), TEXT("cars/moped"), 6.2f, 0.95f, 100.f, 0.98f, EXMTSuper::Shockwave,
		TEXT("Сирена-таран"), TEXT("Патрульный. Самый шустрый."),
		TEXT("Включает мигалку и проносится сквозь всех злодеев."));
	Add(TEXT("L"), TEXT("Огнеборец L"), TEXT("ПОЖАРНЫЙ"), TEXT("e0262a"), TEXT("ffc21a"), TEXT("ffd23a"),
		TEXT("robots/medic"), TEXT("cars/firetruck"), 5.0f, 1.1f, 125.f, 1.06f, EXMTSuper::Shockwave,
		TEXT("Водяная пушка"), TEXT("Пожарный. Превращается в пожарную машину."),
		TEXT("Мощная струя воды: злодеи улетают, пожары гаснут."));
	Add(TEXT("B"), TEXT("Тобот B"), TEXT("БРОНЕХОД"), TEXT("8a5cf0"), TEXT("2e3038"), TEXT("ff5a3a"),
		TEXT("robots/b_tank"), TEXT("cars/tank"), 4.2f, 1.4f, 150.f, 1.1f, EXMTSuper::Shockwave,
		TEXT("Лазерный меч"), TEXT("Медленный, но очень крепкий. Превращается в танк."),
		TEXT("Лазерный меч, вихрь и огненная волна."));
	Add(TEXT("E"), TEXT("Тобот E"), TEXT("МАШИНИСТ"), TEXT("ff9a1a"), TEXT("5a5cf0"), TEXT("ffe14a"),
		TEXT("robots/r_train"), TEXT("cars/train"), 4.8f, 1.25f, 135.f, 1.05f, EXMTSuper::Shockwave,
		TEXT("Экспресс"), TEXT("Превращается в скоростной поезд."),
		TEXT("Мчится поездом через весь экран и сбивает всех на пути."));
	Add(TEXT("S"), TEXT("Тобот S"), TEXT("СПАСАТЕЛЬ"), TEXT("ffc81e"), TEXT("2a2c34"), TEXT("7df0ff"),
		TEXT("robots/cowgirl"), TEXT("cars/griffon"), 5.8f, 1.05f, 110.f, 1.0f, EXMTSuper::Shockwave,
		TEXT("Спасательное лассо"), TEXT("Отважная спасательница. Превращается в вертолёт."),
		TEXT("Ловит злодеев светящимся лассо, поднимает в небо и роняет."));
	Add(TEXT("A"), TEXT("Тобот A"), TEXT("ЭЛЕКТРО"), TEXT("1c2f6e"), TEXT("f2f5fa"), TEXT("5ad8ff"),
		TEXT("robots/a_sleek"), TEXT("cars/ioniq"), 6.0f, 1.05f, 105.f, 1.0f, EXMTSuper::Shockwave,
		TEXT("Электро-рывок"), TEXT("Быстрый и бесшумный электромобиль."),
		TEXT("Проносится синей молнией сквозь злодеев, в конце — электроволна."));
	Add(TEXT("TW"), TEXT("Тобот Твинс"), TEXT("БРАТЬЯ"), TEXT("1f6ff0"), TEXT("e8262c"), TEXT("7df0ff"),
		TEXT("robots/twin"), TEXT("cars/mini"), 5.6f, 1.05f, 108.f, 1.0f, EXMTSuper::Shockwave,
		TEXT("Соединение братьев"), TEXT("Два брата-робота. Превращаются в мини-купер."),
		TEXT("Братья соединяются в огромного робота и бьют по земле сверхударом."));

	// бластеры: у каждого героя свой вид и своя модель (assets/models/blasters/<id>.glb)
	struct FGun { const TCHAR* Id; EXMTBlaster Kind; };
	static const FGun Guns[] = {
		{ TEXT("T"), EXMTBlaster::Cannon }, { TEXT("X"), EXMTBlaster::Rifle }, { TEXT("D"), EXMTBlaster::Pistol },
		{ TEXT("Y"), EXMTBlaster::Pistol }, { TEXT("Z"), EXMTBlaster::Shotgun }, { TEXT("Pi"), EXMTBlaster::Rifle },
		{ TEXT("W"), EXMTBlaster::Pistol }, { TEXT("H"), EXMTBlaster::Cannon }, { TEXT("P"), EXMTBlaster::Pistol },
		{ TEXT("L"), EXMTBlaster::Shotgun }, { TEXT("B"), EXMTBlaster::Cannon }, { TEXT("E"), EXMTBlaster::Rifle },
		{ TEXT("S"), EXMTBlaster::Pistol }, { TEXT("A"), EXMTBlaster::Rifle }, { TEXT("TW"), EXMTBlaster::Shotgun },
	};
	for (FXMTHeroDef& D : List)
	{
		D.BlasterModel = TEXT("blasters/") + D.Id.ToString().ToLower();
		for (const FGun& G : Guns)
		{
			if (D.Id == FName(G.Id))
			{
				D.Blaster = G.Kind;
			}
		}
	}
	return List;
}

const FXMTHeroDef& XMT::Hero(int32 Index)
{
	const TArray<FXMTHeroDef>& L = Heroes();
	return L[FMath::Clamp(Index, 0, L.Num() - 1)];
}

const TArray<FString>& XMT::LevelNames()
{
	static TArray<FString> Names = {
		TEXT("Космическая платформа"),
		TEXT("Шахта Бабуинов"),
		TEXT("Огненная планета"),
		TEXT("Звёздная погоня"),
		TEXT("Ледяная Антарктида"),
		TEXT("Город Искроград"),
		TEXT("Подводный мир"),
	};
	return Names;
}
