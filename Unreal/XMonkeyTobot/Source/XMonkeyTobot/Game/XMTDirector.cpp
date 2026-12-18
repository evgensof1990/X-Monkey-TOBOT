#include "Game/XMTDirector.h"
#include "Game/XMTHero.h"
#include "Game/XMTMonkey.h"
#include "Game/XMTStage.h"
#include "Game/XMTFx.h"
#include "Core/XMTAssets.h"
#include "Core/XMTGameInstance.h"
#include "Core/XMTPlayerController.h"
#include "UI/SXMTHud.h"
#include "UI/SXMTListMenu.h"

#include "Camera/CameraActor.h"
#include "Camera/CameraComponent.h"
#include "Components/AudioComponent.h"
#include "Components/CapsuleComponent.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "Framework/Application/SlateApplication.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/App.h"

AXMTDirector::AXMTDirector()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bTickEvenWhenPaused = true;
}

void AXMTDirector::BeginPlay()
{
	Super::BeginPlay();
	UWorld* W = GetWorld();

	// Волны уровня 1. CameraX — где камера останавливается и запирает бой.
	Waves = {
		{ 600.f, 3, 0, false },
		{ 2600.f, 4, 1, false },
		{ 4800.f, 5, 1, false },
		{ 6900.f, 3, 2, false },
		{ 9000.f, 0, 0, true },
	};
	Length = 9600.f;

	Stage = W->SpawnActor<AXMTStage>(AXMTStage::StaticClass(), FTransform::Identity);
	Stage->Build(EXMTStageKind::SpacePlatform, Length);

	FActorSpawnParameters P;
	Cam = W->SpawnActor<ACameraActor>(ACameraActor::StaticClass(), FTransform::Identity, P);
	UCameraComponent* CC = Cam->GetCameraComponent();
	CC->SetFieldOfView(48.f);
	CC->bConstrainAspectRatio = false;
	CC->PostProcessSettings.bOverride_DepthOfFieldFstop = true;
	CC->PostProcessSettings.DepthOfFieldFstop = 5.6f;
	CC->PostProcessSettings.bOverride_DepthOfFieldFocalDistance = true;
	CC->PostProcessSettings.DepthOfFieldFocalDistance = 1500.f;

	CamMinX = -200.f;
	CamMaxX = Waves[0].CameraX;
	CamX = -200.f;

	SpawnHeroes();
	UpdateCamera(0.f);

	Hud = SNew(SXMTHud).Director(this);
	if (UGameViewportClient* VP = W->GetGameViewport())
	{
		VP->AddViewportWidgetContent(Hud.ToSharedRef(), 10);
	}

	PlayMusic(TEXT("music_level"));
	SetBanner(TEXT("УРОВЕНЬ 1"), TEXT("КОСМИЧЕСКАЯ ПЛАТФОРМА"), 3.2f);
}

void AXMTDirector::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UGameViewportClient* VP = GetWorld() ? GetWorld()->GetGameViewport() : nullptr)
	{
		if (Hud.IsValid())
		{
			VP->RemoveViewportWidgetContent(Hud.ToSharedRef());
		}
		if (Menu.IsValid())
		{
			VP->RemoveViewportWidgetContent(Menu.ToSharedRef());
		}
	}
	Hud.Reset();
	Menu.Reset();
	Super::EndPlay(Reason);
}

void AXMTDirector::SpawnHeroes()
{
	UXMTGameInstance* GI = UXMTGameInstance::Get(this);
	const int32 Lives = GI ? GI->StartLives() : 3;
	TArray<int32> Picks;
	Picks.Add(GI ? GI->HeroP1 : 0);
	if (GI && GI->HeroP2 >= 0)
	{
		Picks.Add(GI->HeroP2);
	}

	for (int32 i = 0; i < Picks.Num(); ++i)
	{
		APlayerController* PC = UGameplayStatics::GetPlayerController(this, i);
		if (!PC)
		{
			PC = UGameplayStatics::CreatePlayer(this, i, true);
		}
		if (!PC)
		{
			continue;
		}
		FActorSpawnParameters SP;
		SP.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn;
		const FVector Loc(-350.f + i * 40.f, -40.f + i * 180.f, 120.f);
		AXMTHero* H = GetWorld()->SpawnActor<AXMTHero>(AXMTHero::StaticClass(), FTransform(FRotator::ZeroRotator, Loc), SP);
		if (!H)
		{
			continue;
		}
		H->Init(Picks[i], i, Lives);
		PC->Possess(H);
		PC->SetViewTarget(Cam);
		PC->SetInputMode(FInputModeGameOnly());
		PC->bShowMouseCursor = false;
		Heroes.Add(H);
		AXMTFx::Spawn(GetWorld(), EXMTFxKind::Pillar, Loc, H->Def().Primary, 1.3f, 1.2f);
	}
}

AXMTMonkey* AXMTDirector::SpawnMonkey(int32 Kind, const FVector& Loc)
{
	FActorSpawnParameters SP;
	SP.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn;
	AXMTMonkey* M = GetWorld()->SpawnActor<AXMTMonkey>(AXMTMonkey::StaticClass(), FTransform(FRotator(0.f, 180.f, 0.f), Loc), SP);
	if (M)
	{
		M->Init((EXMTMonkeyKind)Kind);
		AXMTFx::Spawn(GetWorld(), EXMTFxKind::Ring, Loc - FVector(0, 0, 80.f), FLinearColor(1.f, 0.3f, 0.1f), 0.8f, 0.5f);
	}
	return M;
}

void AXMTDirector::StartWave(int32 Index)
{
	Wave = Index;
	bWaveActive = true;
	bGoArrow = false;
	const FWave& Wv = Waves[Index];
	CamMinX = Wv.CameraX;
	CamMaxX = Wv.CameraX;

	// враги выходят из-за краёв экрана с обеих сторон
	const float Half = 900.f;
	int32 n = 0;
	auto SpawnAt = [&](int32 Kind)
	{
		const float SideX = (n % 2 == 0) ? Wv.CameraX + Half + 200.f + n * 60.f : Wv.CameraX - Half - 100.f - n * 40.f;
		const float Y = FMath::FRandRange(XMT::LaneBack + 60.f, XMT::LaneFront - 60.f);
		SpawnMonkey(Kind, FVector(SideX, Y, 150.f));
		++n;
	};
	for (int32 i = 0; i < Wv.Small; ++i) SpawnAt(0);
	for (int32 i = 0; i < Wv.Big; ++i) SpawnAt(1);

	if (Wv.bBoss)
	{
		Boss = SpawnMonkey(2, FVector(Wv.CameraX + 500.f, -80.f, 250.f));
		PlayMusic(TEXT("music_boss"));
		SetBanner(TEXT("КОРОЛЬ МАРТЫШЕК"), TEXT("БОСС УРОВНЯ"), 3.f);
		XMTAssets::PlaySfx(this, TEXT("roar"), 1.f);
		Shake(14.f);
	}
	else if (Index > 0)
	{
		XMTAssets::PlaySfx(this, TEXT("alarm"), 0.5f);
	}
}

int32 AXMTDirector::AliveMonkeys() const
{
	int32 N = 0;
	for (TActorIterator<AXMTMonkey> It(GetWorld()); It; ++It)
	{
		if (It->IsAlive())
		{
			++N;
		}
	}
	return N;
}

bool AXMTDirector::RequestAttackToken(AXMTMonkey* M)
{
	TokenHolders.RemoveAll([](const TWeakObjectPtr<AXMTMonkey>& W) { return !W.IsValid() || !W->IsAlive() || !W->bHoldsToken; });
	const UXMTGameInstance* GI = UXMTGameInstance::Get(this);
	const int32 Max = (GI ? GI->MaxAttackers() : 2) + (Heroes.Num() > 1 ? 1 : 0);
	if (TokenHolders.Num() < Max)
	{
		TokenHolders.Add(M);
		return true;
	}
	return false;
}

void AXMTDirector::OnMonkeyKilled(AXMTMonkey* M)
{
	Score += M->GetKind() == EXMTMonkeyKind::Small ? 100 : (M->GetKind() == EXMTMonkeyKind::Big ? 300 : 5000);
	if (M->GetKind() == EXMTMonkeyKind::Boss)
	{
		// все остальные обезьяны разбегаются
		for (TActorIterator<AXMTMonkey> It(GetWorld()); It; ++It)
		{
			if (*It != M && It->IsAlive())
			{
				FXMTHit Hit;
				Hit.Damage = 9999.f;
				Hit.Knock = 600.f;
				Hit.Lift = 600.f;
				Hit.Dir = (It->GetActorLocation() - M->GetActorLocation()).GetSafeNormal2D();
				Hit.bKnockDown = true;
				It->ReceiveHit(Hit);
			}
		}
		UGameplayStatics::SetGlobalTimeDilation(this, 0.25f);
		FinishTimer = -1.2f; // замедленный финальный удар
		Finish(true);
	}
}

void AXMTDirector::SummonMinions(const FVector& Near, int32 Count)
{
	SetBanner(TEXT("ПОДМОГА!"), TEXT(""), 1.6f);
	XMTAssets::PlaySfx(this, TEXT("monkey"), 1.f);
	for (int32 i = 0; i < Count; ++i)
	{
		const float Side = (i % 2 == 0) ? 1.f : -1.f;
		SpawnMonkey(0, FVector(CamX + Side * (1000.f + i * 60.f), FMath::FRandRange(XMT::LaneBack + 60.f, XMT::LaneFront - 60.f), 150.f));
	}
}

void AXMTDirector::Shake(float Amount)
{
	ShakeAmount = FMath::Max(ShakeAmount, Amount);
}

void AXMTDirector::ShowSuperBanner(AXMTHero* Hero)
{
	SetBanner(Hero->Def().SuperName.ToUpper(), Hero->Def().Name, 1.6f);
}

void AXMTDirector::SetBanner(const FString& Text, const FString& Sub, float Seconds)
{
	Banner = Text;
	SubBanner = Sub;
	BannerTime = 0.f;
	BannerLife = Seconds;
}

float AXMTDirector::GetBannerAlpha() const
{
	if (BannerLife <= 0.f)
	{
		return 0.f;
	}
	const float In = FMath::Clamp(BannerTime / 0.25f, 0.f, 1.f);
	const float Out = FMath::Clamp((BannerLife - BannerTime) / 0.5f, 0.f, 1.f);
	return FMath::Min(In, Out);
}

void AXMTDirector::PlayMusic(const FString& Name)
{
	if (MusicComp)
	{
		MusicComp->FadeOut(1.f, 0.f);
		MusicComp = nullptr;
	}
	USoundBase* S = XMTAssets::Music(Name);
	const UXMTGameInstance* GI = UXMTGameInstance::Get(this);
	const float Vol = GI ? GI->MusicVolume / 10.f : 0.7f;
	if (S && Vol > 0.f)
	{
		MusicComp = UGameplayStatics::SpawnSound2D(this, S, Vol, 1.f, 0.f, nullptr, false, true);
		if (MusicComp)
		{
			MusicComp->bIsUISound = true; // играет и на паузе
			MusicComp->FadeIn(1.5f, Vol);
		}
	}
}

void AXMTDirector::ClampHeroes()
{
	// Герои не уходят за края кадра и за край платформы
	const float Half = 820.f;
	for (AXMTHero* H : Heroes)
	{
		if (!H)
		{
			continue;
		}
		FVector L = H->GetActorLocation();
		const float MinX = CamX - Half;
		const float MaxX = bWaveActive ? CamX + Half : Length;
		const FVector Old = L;
		L.X = FMath::Clamp(L.X, MinX, MaxX);
		L.Y = FMath::Clamp(L.Y, XMT::LaneBack, XMT::LaneFront);
		if (!L.Equals(Old))
		{
			H->SetActorLocation(L);
		}
	}
}

void AXMTDirector::UpdateCamera(float Dt)
{
	// следим за героями (среднее положение), но не дальше открытой части уровня
	float AvgX = 0.f;
	int32 N = 0;
	for (AXMTHero* H : Heroes)
	{
		if (H && !H->IsOut())
		{
			AvgX += H->GetActorLocation().X;
			++N;
		}
	}
	if (N > 0)
	{
		AvgX /= N;
	}
	const float Want = FMath::Clamp(AvgX + 150.f, CamMinX, CamMaxX);
	CamX = Dt > 0.f ? FMath::FInterpTo(CamX, Want, Dt, 3.f) : Want;

	ShakeAmount = FMath::Max(0.f, ShakeAmount - Dt * 40.f);
	const FVector Shk = ShakeAmount > 0.f
		? FVector(FMath::FRandRange(-1.f, 1.f), FMath::FRandRange(-1.f, 1.f), FMath::FRandRange(-1.f, 1.f)) * ShakeAmount
		: FVector::ZeroVector;

	const FVector Look(CamX, -40.f, 70.f);
	const FVector Loc(CamX - 120.f, 1650.f, 720.f);
	Cam->SetActorLocation(Loc + Shk);
	Cam->SetActorRotation(FRotationMatrix::MakeFromX(Look - Loc).Rotator());
	Cam->GetCameraComponent()->PostProcessSettings.DepthOfFieldFocalDistance = FVector::Dist(Loc, Look);
}

void AXMTDirector::TogglePause()
{
	if (bFinished)
	{
		return;
	}
	UGameViewportClient* VP = GetWorld()->GetGameViewport();
	APlayerController* PC = UGameplayStatics::GetPlayerController(this, 0);
	if (!VP || !PC)
	{
		return;
	}
	if (!bPauseMenu)
	{
		bPauseMenu = true;
		UGameplayStatics::SetGamePaused(this, true);
		TWeakObjectPtr<AXMTDirector> Self(this);
		TArray<FXMTMenuItem> Items;
		Items.Add(FXMTMenuItem(TEXT("ПРОДОЛЖИТЬ"), TEXT(""), [Self]() { if (Self.IsValid()) Self->TogglePause(); }));
		Items.Add(FXMTMenuItem(TEXT("НАЧАТЬ ЗАНОВО"), TEXT(""), [Self]()
		{
			if (Self.IsValid()) UGameplayStatics::OpenLevel(Self.Get(), FName(TEXT("/Engine/Maps/Entry")), true, TEXT("Play"));
		}));
		Items.Add(FXMTMenuItem(TEXT("ВЫЙТИ В МЕНЮ"), TEXT(""), [Self]()
		{
			if (Self.IsValid()) UGameplayStatics::OpenLevel(Self.Get(), FName(TEXT("/Engine/Maps/Entry")), true, TEXT(""));
		}));
		Menu = SNew(SXMTListMenu).Title(TEXT("ПАУЗА")).Items(Items).OnBack([Self]() { if (Self.IsValid()) Self->TogglePause(); });
		VP->AddViewportWidgetContent(Menu.ToSharedRef(), 50);
		PC->SetInputMode(FInputModeUIOnly().SetWidgetToFocus(Menu));
		FSlateApplication::Get().SetAllUserFocus(Menu, EFocusCause::SetDirectly);
		XMTAssets::PlaySfx(this, TEXT("select"), 0.6f, 0.f);
	}
	else
	{
		bPauseMenu = false;
		if (Menu.IsValid())
		{
			VP->RemoveViewportWidgetContent(Menu.ToSharedRef());
			Menu.Reset();
		}
		UGameplayStatics::SetGamePaused(this, false);
		PC->SetInputMode(FInputModeGameOnly());
		FSlateApplication::Get().SetAllUserFocusToGameViewport();
	}
}

void AXMTDirector::Finish(bool bWin)
{
	if (bFinished)
	{
		return;
	}
	bFinished = true;
	bWon = bWin;
	if (bWin)
	{
		SetBanner(TEXT("ПОБЕДА"), TEXT("КОСМИЧЕСКАЯ ПЛАТФОРМА ОСВОБОЖДЕНА"), 4.5f);
		PlayMusic(TEXT("music_title"));
		XMTAssets::PlaySfx(this, TEXT("win"), 1.f, 0.f);
	}
	else
	{
		SetBanner(TEXT("ПОРАЖЕНИЕ"), TEXT("ОБЕЗЬЯНЫ ЗАХВАТИЛИ ПЛАТФОРМУ"), 4.5f);
		if (MusicComp)
		{
			MusicComp->FadeOut(2.f, 0.f);
		}
	}
}

void AXMTDirector::ShowEndMenu()
{
	UGameViewportClient* VP = GetWorld()->GetGameViewport();
	APlayerController* PC = UGameplayStatics::GetPlayerController(this, 0);
	if (!VP || !PC || Menu.IsValid())
	{
		return;
	}
	TWeakObjectPtr<AXMTDirector> Self(this);
	TArray<FXMTMenuItem> Items;
	Items.Add(FXMTMenuItem(bWon ? TEXT("ИГРАТЬ ЕЩЁ РАЗ") : TEXT("ПОПРОБОВАТЬ СНОВА"), TEXT(""), [Self]()
	{
		if (Self.IsValid()) UGameplayStatics::OpenLevel(Self.Get(), FName(TEXT("/Engine/Maps/Entry")), true, TEXT("Play"));
	}));
	Items.Add(FXMTMenuItem(TEXT("ВЫЙТИ В МЕНЮ"), TEXT(""), [Self]()
	{
		if (Self.IsValid()) UGameplayStatics::OpenLevel(Self.Get(), FName(TEXT("/Engine/Maps/Entry")), true, TEXT(""));
	}));
	const FString Sub = FString::Printf(TEXT("СЧЁТ  %d"), Score);
	Menu = SNew(SXMTListMenu).Title(bWon ? TEXT("ПОБЕДА") : TEXT("ПОРАЖЕНИЕ")).Subtitle(Sub).Items(Items);
	VP->AddViewportWidgetContent(Menu.ToSharedRef(), 50);
	PC->SetInputMode(FInputModeUIOnly().SetWidgetToFocus(Menu));
	FSlateApplication::Get().SetAllUserFocus(Menu, EFocusCause::SetDirectly);
}

void AXMTDirector::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	const float RealDt = FApp::GetDeltaTime();
	BannerTime += RealDt;
	Fade = FMath::Max(0.f, Fade - RealDt * 0.8f);

	if (UGameplayStatics::IsGamePaused(this))
	{
		return;
	}

	if (bFinished)
	{
		FinishTimer += RealDt;
		if (FinishTimer > 0.f)
		{
			UGameplayStatics::SetGlobalTimeDilation(this, 1.f);
		}
		if (FinishTimer > 3.5f)
		{
			ShowEndMenu();
		}
		UpdateCamera(DeltaSeconds);
		return;
	}

	// старт уровня
	if (IntroTimer > 0.f)
	{
		IntroTimer -= DeltaSeconds;
		if (IntroTimer <= 0.f)
		{
			StartWave(0);
		}
	}
	else if (bWaveActive && AliveMonkeys() == 0)
	{
		bWaveActive = false;
		if (Wave + 1 < Waves.Num())
		{
			// волна побеждена: путь открыт, стрелка «вперёд»
			bGoArrow = true;
			CamMaxX = Waves[Wave + 1].CameraX;
			CamMinX = Waves[Wave].CameraX;
			XMTAssets::PlaySfx(this, TEXT("confirm"), 0.6f, 0.f);
		}
	}
	else if (!bWaveActive && Wave + 1 < Waves.Num() && Wave >= 0)
	{
		// новая волна, когда камера доехала до следующей остановки
		if (CamX >= Waves[Wave + 1].CameraX - 30.f)
		{
			StartWave(Wave + 1);
		}
	}

	// проигрыш, если все герои выбыли
	bool bAnyIn = false;
	for (AXMTHero* H : Heroes)
	{
		if (H && !H->IsOut())
		{
			bAnyIn = true;
		}
	}
	if (!bAnyIn && Heroes.Num() > 0)
	{
		Finish(false);
	}

	ClampHeroes();
	UpdateCamera(DeltaSeconds);
}
