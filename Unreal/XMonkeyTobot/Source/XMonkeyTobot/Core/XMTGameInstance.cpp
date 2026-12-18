#include "Core/XMTGameInstance.h"

#include "Engine/Engine.h"
#include "Engine/World.h"
#include "GameFramework/GameUserSettings.h"

UXMTGameInstance* UXMTGameInstance::Get(const UObject* WorldContext)
{
	if (!WorldContext)
	{
		return nullptr;
	}
	const UWorld* World = GEngine ? GEngine->GetWorldFromContextObject(WorldContext, EGetWorldErrorMode::ReturnNull) : nullptr;
	return World ? Cast<UXMTGameInstance>(World->GetGameInstance()) : nullptr;
}

void UXMTGameInstance::Init()
{
	Super::Init();
	ApplyVideo();
}

void UXMTGameInstance::ApplyVideo()
{
	UGameUserSettings* S = GEngine ? GEngine->GetGameUserSettings() : nullptr;
	if (!S)
	{
		return;
	}
	S->SetOverallScalabilityLevel(FMath::Clamp(Quality, 0, 4));
	S->SetFrameRateLimit((float)FMath::Max(FpsLimit, 0));
	S->SetVSyncEnabled(bVSync);
	if (!GIsEditor)
	{
		if (bFullscreen)
		{
			S->SetFullscreenMode(EWindowMode::WindowedFullscreen);
			S->SetScreenResolution(S->GetDesktopResolution());
		}
		else
		{
			S->SetFullscreenMode(EWindowMode::Windowed);
			S->SetScreenResolution(FIntPoint(1600, 900));
		}
	}
	S->ApplySettings(false);
}

void UXMTGameInstance::SaveSettings()
{
	SaveConfig();
}

float UXMTGameInstance::DamageTakenScale() const
{
	switch (Difficulty)
	{
	case 0: return 0.5f;
	case 1: return 0.85f;
	default: return 1.25f;
	}
}

int32 UXMTGameInstance::MaxAttackers() const
{
	return Difficulty + 1;
}

int32 UXMTGameInstance::StartLives() const
{
	return Difficulty == 0 ? 5 : (Difficulty == 1 ? 3 : 2);
}
