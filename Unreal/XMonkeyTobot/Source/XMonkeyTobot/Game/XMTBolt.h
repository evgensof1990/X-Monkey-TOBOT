#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "XMTBolt.generated.h"

class UStaticMeshComponent;
class UPointLightComponent;
class AXMTFighter;

/** Заряд бластера: светящийся сгусток летит по прямой и бьёт первого врага (или всех на пути / взрывается). */
UCLASS()
class XMONKEYTOBOT_API AXMTBolt : public AActor
{
	GENERATED_BODY()

public:
	AXMTBolt();

	struct FParams
	{
		FVector Dir = FVector::ForwardVector;
		float Speed = 2600.f;
		float Life = 0.8f;
		float Damage = 6.f;
		float Radius = 45.f;        // насколько близко к врагу засчитывается попадание
		float Size = 1.f;           // размер сгустка
		float Blast = 0.f;          // радиус взрыва (0 — без взрыва)
		bool bPierce = false;       // летит насквозь
		int32 Team = 0;
		FLinearColor Color = FLinearColor::White;
	};

	static AXMTBolt* Fire(UWorld* World, AActor* Owner, const FVector& From, const FParams& P);

	virtual void Tick(float DeltaSeconds) override;

private:
	void HitAt(AXMTFighter* F);
	void Explode();

	UPROPERTY() TObjectPtr<UStaticMeshComponent> Shape;
	UPROPERTY() TObjectPtr<UPointLightComponent> Light;

	FParams P;
	float Age = 0.f;
	TSet<TWeakObjectPtr<AActor>> AlreadyHit;
	TWeakObjectPtr<AActor> Shooter;
};
