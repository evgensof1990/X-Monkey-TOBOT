#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "XMTGameMode.generated.h"

class AXMTStage;
class SXMTFrontEnd;
class UAudioComponent;

/**
 * Точка входа. Карта пустая — всё строится кодом.
 *  - без параметров: меню (3D-витрина + интерфейс);
 *  - параметр «Play» (OpenLevel ... "Play"): уровень с выбранными героями.
 */
UCLASS()
class XMONKEYTOBOT_API AXMTGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AXMTGameMode();

	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void HandleStartingNewPlayer_Implementation(APlayerController* NewPlayer) override;

private:
	void StartMenu();
	void StartLevel();

	UPROPERTY() TObjectPtr<AXMTStage> MenuStage;
	UPROPERTY() TObjectPtr<UAudioComponent> MenuMusic;
	TSharedPtr<SXMTFrontEnd> FrontEnd;
};
