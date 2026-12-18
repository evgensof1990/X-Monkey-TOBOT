#pragma once

#include "CoreMinimal.h"
#include "Widgets/SCompoundWidget.h"

class AXMTDirector;

/**
 * Интерфейс боя: сдержанные панели игроков в углах (имя, здоровье, суперудар, жизни),
 * полоса босса внизу, крупные надписи по центру и стрелка «вперёд».
 * Здоровье уменьшается с «хвостом», как в больших файтингах.
 */
class SXMTHud : public SCompoundWidget
{
public:
	SLATE_BEGIN_ARGS(SXMTHud) {}
		SLATE_ARGUMENT(AXMTDirector*, Director)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);
	virtual void Tick(const FGeometry& Geometry, const double CurrentTime, const float DeltaTime) override;

private:
	TSharedRef<SWidget> PlayerPanel(int32 Slot);
	TSharedRef<SWidget> Bar(TFunction<float()> Value, TFunction<float()> Trail, TFunction<FLinearColor()> Color, float Width, float Height);

	TWeakObjectPtr<AXMTDirector> Director;
	float HPTrail[2] = { 1.f, 1.f };
	float BossTrail = 1.f;
	float Time = 0.f;
};
