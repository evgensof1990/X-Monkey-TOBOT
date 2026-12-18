#pragma once

#include "CoreMinimal.h"
#include "Engine/GameInstance.h"
#include "XMTGameInstance.generated.h"

/**
 * Живёт всё время работы игры: выбранные герои и настройки.
 * Настройки сохраняются в Saved/Config/.../Game.ini.
 */
UCLASS(config = Game)
class XMONKEYTOBOT_API UXMTGameInstance : public UGameInstance
{
	GENERATED_BODY()

public:
	static UXMTGameInstance* Get(const UObject* WorldContext);

	virtual void Init() override;

	/** 0 — лёгкая, 1 — нормальная, 2 — трудная. */
	UPROPERTY(config) int32 Difficulty = 0;
	/** Качество графики: 1 средняя, 2 высокая, 3 эпическая, 4 кино. */
	UPROPERTY(config) int32 Quality = 3;
	/** Ограничение кадров в секунду: 0 — без ограничения. */
	UPROPERTY(config) int32 FpsLimit = 60;
	UPROPERTY(config) bool bFullscreen = true;
	UPROPERTY(config) bool bVSync = true;
	UPROPERTY(config) int32 MusicVolume = 7;
	UPROPERTY(config) int32 SfxVolume = 8;

	/** Выбранные герои: -1 — игрок не участвует. */
	int32 HeroP1 = 0;
	int32 HeroP2 = -1;
	int32 Level = 0;
	/** Уже прошли заставку «нажмите любую кнопку». */
	bool bSeenTitle = false;

	void ApplyVideo();
	void SaveSettings();

	float DamageTakenScale() const;
	int32 MaxAttackers() const;
	int32 StartLives() const;
};
