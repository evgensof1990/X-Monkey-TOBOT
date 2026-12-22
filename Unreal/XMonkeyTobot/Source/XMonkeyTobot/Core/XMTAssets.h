#pragma once

#include "CoreMinimal.h"
#include "Fonts/SlateFontInfo.h"

class UMaterialInterface;
class UMaterialInstanceDynamic;
class UStaticMesh;
class USkeletalMesh;
class USkeletalMeshComponent;
class UAnimSequence;
class USoundBase;
struct FSlateBrush;

enum class EXMTShape : uint8 { Cube, Sphere, Cylinder, Cone, Plane };

/**
 * Доступ ко всем ресурсам игры. Модели, звуки и материалы создаёт скрипт
 * Content/Python/init_unreal.py при первом открытии проекта. Если чего-то нет,
 * функции возвращают запасной вариант (простые формы движка), и игра всё равно работает.
 */
namespace XMTAssets
{
	UStaticMesh* Shape(EXMTShape Shape);

	UMaterialInterface* SurfaceMaterial();
	UMaterialInterface* GlowMaterial();
	UMaterialInterface* TranslucentMaterial();

	/** Металл/пластик с цветом. Emissive — собственное свечение (для полосок, ламп). */
	UMaterialInstanceDynamic* Surface(UObject* Outer, const FLinearColor& Color, float Metallic, float Roughness,
		const FLinearColor& Emissive = FLinearColor::Black);
	/** Яркое свечение без освещения (эффекты, неоновые полосы, звёзды). */
	UMaterialInstanceDynamic* Glow(UObject* Outer, const FLinearColor& Color, float Intensity);
	/** Полупрозрачное свечение (предупреждающие круги, щиты). */
	UMaterialInstanceDynamic* Translucent(UObject* Outer, const FLinearColor& Color, float Intensity, float Opacity);

	/** Модель со скелетом из папки /Game/XMT/Models/<Folder>. */
	USkeletalMesh* SkeletalMesh(const FString& Folder);
	/** Движение по имени: idle, walk, run, punch, punch2, kick, jump, hurt, down, getup, cheer. */
	UAnimSequence* Anim(const FString& Folder, const FString& Name, bool bReport = true);
	/**
	 * Подгонка модели по позе, которую реально показывает движение. У некоторых ригов
	 * (Character Creator со scaleCompensation, Тобот A) вершины хранятся в другом масштабе,
	 * чем кости, и после включения движения модель становится в сотни раз больше.
	 * Меряет кости в текущей позе; если рост по костям сильно расходится с ростом сетки,
	 * пересчитывает масштаб и высоту так, чтобы ноги стояли на GroundZ, а рост был HeightCm.
	 * Возвращает true, если модель пришлось поправить.
	 */
	bool RefitPosed(USkeletalMeshComponent* C, float HeightCm, float GroundZ, FVector& InOutOffset);

	/** Кости стоп модели и высота каждой над подошвой в исходной позе (в единицах модели). */
	struct FFeet
	{
		TArray<int32> Bones;
		TArray<float> Drop;
		TWeakObjectPtr<USkeletalMesh> Mesh;
	};
	/** Находит кости стоп (foot, toe, ankle). Возвращает false, если у рига их нет. */
	bool FindFeet(USkeletalMeshComponent* C, FFeet& Out);
	/**
	 * Где сейчас в мире подошва самой низкой ноги. По ней модель ставится ровно на пол
	 * в любом движении: не проваливается в пол и не парит над ним.
	 */
	bool SoleWorldZ(USkeletalMeshComponent* C, FFeet& Feet, float& OutZ);
	/**
	 * Заменяет у модели полупрозрачные (alpha, transmission) и неосвещаемые (unlit) glTF-материалы
	 * на обычные непрозрачные с теми же текстурами. Иначе колени и локти просвечивают,
	 * а unlit-модели выглядят выжженными. Работает для любых будущих импортов.
	 */
	void FixModelMaterials(class UMeshComponent* C);
	/** Все статические модели из папки (машины, корабли). */
	TArray<UStaticMesh*> StaticMeshes(const FString& Folder);

	USoundBase* Music(const FString& Name);
	USoundBase* Sfx(const FString& Name);
	// Пишет предупреждение в лог и на экран (один раз на сообщение)
	void Report(const FString& Message);
	void PlaySfx(const UObject* WorldContext, const FString& Name, float Volume = 1.f, float PitchJitter = 0.05f);

	// ---- шрифты и кисти интерфейса
	FSlateFontInfo TitleFont(float Size);
	FSlateFontInfo HeadFont(float Size, int32 LetterSpacing = 0);
	FSlateFontInfo BodyFont(float Size, int32 LetterSpacing = 0);
	FSlateFontInfo BoldFont(float Size, int32 LetterSpacing = 0);
	const FSlateBrush* WhiteBrush();
	const FSlateBrush* RoundBrush(float Radius);
	const FSlateBrush* OutlineBrush(float Radius);

	/** Текст файла из Content (например Credits/CREDITS.md). */
	FString ReadContentText(const FString& Relative);
}
