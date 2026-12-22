#pragma once

#include "CoreMinimal.h"

/** Вид суперудара героя. */
enum class EXMTSuper : uint8
{
	TerraTooth,   // T: зелёная энергия хватает злодея
	SpinDash,     // X: летит головой и крутится
	Tickle,       // D: щекотка, злодеи хохочут и не дерутся
	SpeedKick,    // Y: скоростной пинок, злодей сбивает других как кегли
	Shockwave     // остальные: ударная волна цвета героя
};

/** Вид бластера героя: у каждого свой характер стрельбы. */
enum class EXMTBlaster : uint8
{
	Pistol,    // частые лёгкие выстрелы
	Rifle,     // быстрые дальние выстрелы, пробивают насквозь
	Shotgun,   // три заряда веером
	Cannon     // медленный тяжёлый заряд со взрывом
};

/** Описание одного героя. Чтобы поменять скорость или силу — правьте XMTTypes.cpp. */
struct FXMTHeroDef
{
	FName Id;
	FString Name;
	FString Role;            // короткая подпись на экране выбора
	FLinearColor Primary;
	FLinearColor Secondary;
	FLinearColor Eye;
	FString Rig;             // папка модели робота внутри /Game/XMT/Models
	FString Car;             // папка модели машины внутри /Game/XMT/Models
	float Speed = 5.f;       // м/с, как в версии на Godot
	float Power = 1.f;
	float HP = 100.f;
	float Size = 1.f;
	EXMTSuper Super = EXMTSuper::Shockwave;
	FString SuperName;
	FString Desc;
	FString SuperDesc;
	EXMTBlaster Blaster = EXMTBlaster::Pistol;
	FString BlasterModel;     // папка модели бластера внутри /Game/XMT/Models (если нет — простая модель из форм)
};

enum class EXMTMonkeyKind : uint8
{
	Small,
	Big,
	Boss
};

namespace XMT
{
	const TArray<FXMTHeroDef>& Heroes();
	const FXMTHeroDef& Hero(int32 Index);

	FLinearColor Hex(const TCHAR* Hex);

	/** Названия уровней для меню. Сейчас играбелен только первый. */
	const TArray<FString>& LevelNames();

	/** Размеры игрового мира (сантиметры). Камера смотрит из +Y в сторону -Y, вправо по экрану — это +X. */
	constexpr float LaneBack = -430.f;
	constexpr float LaneFront = 330.f;
}
