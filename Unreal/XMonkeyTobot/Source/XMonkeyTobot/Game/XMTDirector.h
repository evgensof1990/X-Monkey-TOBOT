#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "XMTDirector.generated.h"

class AXMTHero;
class AXMTMonkey;
class AXMTStage;
class ACameraActor;
class UAudioComponent;
class SXMTHud;
class SXMTListMenu;

/**
 * Режиссёр уровня: строит сцену, ставит героев, выпускает волны обезьян,
 * ведёт камеру, включает музыку и показывает интерфейс боя.
 */
UCLASS()
class XMONKEYTOBOT_API AXMTDirector : public AActor
{
	GENERATED_BODY()

public:
	AXMTDirector();

	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void Tick(float DeltaSeconds) override;

	// ---- для героев и обезьян
	bool RequestAttackToken(AXMTMonkey* M);
	void OnMonkeyKilled(AXMTMonkey* M);
	void SummonMinions(const FVector& Near, int32 Count);
	void Shake(float Amount);
	void ShowSuperBanner(AXMTHero* Hero);

	// ---- для игрока
	void TogglePause();
	bool IsPausedMenu() const { return bPauseMenu; }

	// ---- для интерфейса
	const TArray<TObjectPtr<AXMTHero>>& GetHeroes() const { return Heroes; }
	AXMTMonkey* GetBoss() const { return Boss.Get(); }
	FString GetBanner() const { return Banner; }
	FString GetSubBanner() const { return SubBanner; }
	float GetBannerAlpha() const;
	bool ShowGoArrow() const { return bGoArrow; }
	int32 GetScore() const { return Score; }
	int32 GetWave() const { return Wave; }
	int32 GetWaveCount() const { return Waves.Num(); }
	float GetFade() const { return Fade; }

private:
	struct FWave
	{
		float CameraX = 0.f;   // где останавливается камера
		int32 Small = 0;
		int32 Big = 0;
		bool bBoss = false;
	};

	void SpawnHeroes();
	AXMTMonkey* SpawnMonkey(int32 Kind, const FVector& Loc);
	void StartWave(int32 Index);
	void UpdateCamera(float Dt);
	void SetBanner(const FString& Text, const FString& Sub, float Seconds);
	void PlayMusic(const FString& Name);
	void Finish(bool bWin);
	void ShowEndMenu();
	void ClampHeroes();
	int32 AliveMonkeys() const;

	UPROPERTY() TObjectPtr<AXMTStage> Stage;
	UPROPERTY() TObjectPtr<ACameraActor> Cam;
	UPROPERTY() TArray<TObjectPtr<AXMTHero>> Heroes;
	UPROPERTY() TObjectPtr<UAudioComponent> MusicComp;
	TWeakObjectPtr<AXMTMonkey> Boss;
	TArray<TWeakObjectPtr<AXMTMonkey>> TokenHolders;

	TSharedPtr<SXMTHud> Hud;
	TSharedPtr<SXMTListMenu> Menu;

	TArray<FWave> Waves;
	int32 Wave = -1;
	bool bWaveActive = false;
	bool bGoArrow = false;
	float CamX = 0.f;
	float CamMinX = 0.f;
	float CamMaxX = 0.f;
	float ShakeAmount = 0.f;
	float Length = 9000.f;

	FString Banner;
	FString SubBanner;
	float BannerTime = 0.f;
	float BannerLife = 0.f;

	int32 Score = 0;
	bool bPauseMenu = false;
	bool bFinished = false;
	bool bWon = false;
	float FinishTimer = 0.f;
	float Fade = 1.f;
	float IntroTimer = 2.5f;
};
