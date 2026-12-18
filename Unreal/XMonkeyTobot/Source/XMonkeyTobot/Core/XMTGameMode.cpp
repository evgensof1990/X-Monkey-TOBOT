#include "Core/XMTGameMode.h"
#include "Core/XMTAssets.h"
#include "Core/XMTGameInstance.h"
#include "Core/XMTPlayerController.h"
#include "Game/XMTDirector.h"
#include "Game/XMTStage.h"
#include "UI/SXMTFrontEnd.h"
#include "XMonkeyTobot.h"

#include "Components/AudioComponent.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "Framework/Application/SlateApplication.h"
#include "Kismet/GameplayStatics.h"

AXMTGameMode::AXMTGameMode()
{
	PlayerControllerClass = AXMTPlayerController::StaticClass();
	DefaultPawnClass = nullptr;
	HUDClass = nullptr;
}

void AXMTGameMode::HandleStartingNewPlayer_Implementation(APlayerController* NewPlayer)
{
	// Пешку не создаём: героев ставит режиссёр уровня.
}

void AXMTGameMode::BeginPlay()
{
	Super::BeginPlay();
	if (UGameplayStatics::HasOption(OptionsString, TEXT("Play")))
	{
		StartLevel();
	}
	else
	{
		StartMenu();
	}
}

void AXMTGameMode::StartMenu()
{
	UWorld* W = GetWorld();
	MenuStage = W->SpawnActor<AXMTStage>(AXMTStage::StaticClass(), FTransform::Identity);
	MenuStage->Build(EXMTStageKind::Showroom);

	APlayerController* PC = UGameplayStatics::GetPlayerController(this, 0);
	UXMTGameInstance* GI = UXMTGameInstance::Get(this);

	FrontEnd = SNew(SXMTFrontEnd).Stage(MenuStage).GameInstance(GI);
	if (UGameViewportClient* VP = W->GetGameViewport())
	{
		VP->AddViewportWidgetContent(FrontEnd.ToSharedRef(), 10);
	}
	if (PC)
	{
		PC->SetViewTarget(MenuStage);
		PC->SetInputMode(FInputModeUIOnly().SetWidgetToFocus(FrontEnd));
		PC->bShowMouseCursor = false;
	}
	FSlateApplication::Get().SetAllUserFocus(FrontEnd, EFocusCause::SetDirectly);

	if (USoundBase* Music = XMTAssets::Music(TEXT("music_title")))
	{
		const float Vol = GI ? GI->MusicVolume / 10.f : 0.7f;
		if (Vol > 0.f)
		{
			MenuMusic = UGameplayStatics::SpawnSound2D(this, Music, Vol, 1.f, 0.f, nullptr, false, true);
			if (MenuMusic)
			{
				MenuMusic->FadeIn(2.5f, Vol);
			}
		}
	}
}

void AXMTGameMode::StartLevel()
{
	GetWorld()->SpawnActor<AXMTDirector>(AXMTDirector::StaticClass(), FTransform::Identity);
}

void AXMTGameMode::EndPlay(const EEndPlayReason::Type Reason)
{
	if (FrontEnd.IsValid())
	{
		if (UGameViewportClient* VP = GetWorld() ? GetWorld()->GetGameViewport() : nullptr)
		{
			VP->RemoveViewportWidgetContent(FrontEnd.ToSharedRef());
		}
		FrontEnd.Reset();
	}
	Super::EndPlay(Reason);
}
