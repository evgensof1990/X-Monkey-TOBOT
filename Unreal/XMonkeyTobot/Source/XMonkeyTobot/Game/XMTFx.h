#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "XMTFx.generated.h"

class UStaticMeshComponent;
class UPointLightComponent;
class UMaterialInstanceDynamic;

enum class EXMTFxKind : uint8
{
	Burst,      // вспышка удара: светящаяся сфера, быстро растёт и гаснет
	Ring,       // ударная волна по полу
	Warning,    // красный круг-предупреждение (растёт до полного размера)
	Beam,       // луч от точки к точке
	Pillar      // столб света (появление, суперудар)
};

/** Короткий визуальный эффект: светящаяся форма + вспышка настоящего света (подсвечивает сцену через Lumen). */
UCLASS()
class XMONKEYTOBOT_API AXMTFx : public AActor
{
	GENERATED_BODY()

public:
	AXMTFx();

	static AXMTFx* Spawn(UWorld* World, EXMTFxKind Kind, const FVector& Loc, const FLinearColor& Color, float Size, float Life,
		const FVector& BeamEnd = FVector::ZeroVector, bool bLight = true);

	virtual void Tick(float DeltaSeconds) override;

	void SetBeamEnd(const FVector& End);

private:
	void Apply(float T);

	UPROPERTY() TObjectPtr<UStaticMeshComponent> Shape;
	UPROPERTY() TObjectPtr<UPointLightComponent> Light;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Mat;

	EXMTFxKind Kind = EXMTFxKind::Burst;
	FLinearColor Color = FLinearColor::White;
	float Size = 1.f;
	float Life = 0.3f;
	float Age = 0.f;
	float LightPeak = 0.f;
	FVector BeamStart = FVector::ZeroVector;
	FVector BeamEnd = FVector::ZeroVector;
};
