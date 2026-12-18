#pragma once

#include "CoreMinimal.h"
#include "GameFramework/PlayerController.h"
#include "XMTPlayerController.generated.h"

/**
 * Читает джойстик Xbox и клавиатуру и передаёт нажатия своему тоботу.
 *
 * Джойстик: стик/крестовина — ходьба, X — удар, A — прыжок, B — машина, Y (или RB) — суперудар, Start — пауза.
 * Клавиатура (игрок 1): WASD/стрелки — ходьба, J — удар, K/Пробел — прыжок, L — машина, I — суперудар, Esc — пауза.
 */
UCLASS()
class XMONKEYTOBOT_API AXMTPlayerController : public APlayerController
{
	GENERATED_BODY()

public:
	AXMTPlayerController();

	virtual void PlayerTick(float DeltaTime) override;
};
