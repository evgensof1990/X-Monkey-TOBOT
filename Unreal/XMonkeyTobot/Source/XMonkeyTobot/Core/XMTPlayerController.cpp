#include "Core/XMTPlayerController.h"
#include "Game/XMTHero.h"
#include "Game/XMTDirector.h"

#include "EngineUtils.h"
#include "InputCoreTypes.h"

AXMTPlayerController::AXMTPlayerController()
{
	bAutoManageActiveCameraTarget = false;
	bShowMouseCursor = false;
}

void AXMTPlayerController::PlayerTick(float DeltaTime)
{
	Super::PlayerTick(DeltaTime);

	auto Down = [this](const FKey& K) { return IsInputKeyDown(K); };
	auto Pressed = [this](const FKey& K) { return WasInputKeyJustPressed(K); };

	if (Pressed(EKeys::Gamepad_Special_Right) || Pressed(EKeys::Escape))
	{
		for (TActorIterator<AXMTDirector> It(GetWorld()); It; ++It)
		{
			if (!It->IsPausedMenu())
			{
				It->TogglePause();
			}
		}
		return;
	}

	AXMTHero* Hero = Cast<AXMTHero>(GetPawn());
	if (!Hero)
	{
		return;
	}

	FXMTPadState S;
	S.Move = FVector2D(GetInputAnalogKeyState(EKeys::Gamepad_LeftX), GetInputAnalogKeyState(EKeys::Gamepad_LeftY));
	if (S.Move.Size() < 0.25f)
	{
		S.Move = FVector2D::ZeroVector;
	}
	if (Down(EKeys::Gamepad_DPad_Left) || Down(EKeys::A) || Down(EKeys::Left)) S.Move.X = -1.f;
	if (Down(EKeys::Gamepad_DPad_Right) || Down(EKeys::D) || Down(EKeys::Right)) S.Move.X = 1.f;
	if (Down(EKeys::Gamepad_DPad_Up) || Down(EKeys::W) || Down(EKeys::Up)) S.Move.Y = 1.f;
	if (Down(EKeys::Gamepad_DPad_Down) || Down(EKeys::S) || Down(EKeys::Down)) S.Move.Y = -1.f;

	S.bAttack = Pressed(EKeys::Gamepad_FaceButton_Left) || Pressed(EKeys::J);
	S.bJump = Pressed(EKeys::Gamepad_FaceButton_Bottom) || Pressed(EKeys::K) || Pressed(EKeys::SpaceBar);
	S.bTransform = Pressed(EKeys::Gamepad_FaceButton_Right) || Pressed(EKeys::L);
	// выстрел из бластера: U на клавиатуре, левый бампер или правый курок на геймпаде
	S.bShoot = Pressed(EKeys::Gamepad_LeftShoulder) || Pressed(EKeys::Gamepad_RightTrigger) || Pressed(EKeys::U);
	S.bSuper = Pressed(EKeys::Gamepad_FaceButton_Top) || Pressed(EKeys::Gamepad_RightShoulder) || Pressed(EKeys::I);
	Hero->SetPad(S);
}
