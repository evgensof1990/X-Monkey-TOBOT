#pragma once

#include "CoreMinimal.h"
#include "Game/XMTFighter.h"
#include "Core/XMTTypes.h"
#include "XMTMonkey.generated.h"

class AXMTHero;
class AXMTFx;

/** Обезьяна-злодей: мелкая, крупная или босс. Ум простой, но честный: атакуют по очереди. */
UCLASS()
class XMONKEYTOBOT_API AXMTMonkey : public AXMTFighter
{
	GENERATED_BODY()

public:
	AXMTMonkey();

	void Init(EXMTMonkeyKind InKind);
	virtual void Tick(float DeltaSeconds) override;
	virtual bool ReceiveHit(const FXMTHit& Hit) override;

	EXMTMonkeyKind GetKind() const { return Kind; }
	FString DisplayName() const;

	/** Суперудар D: злодей хохочет и не может драться. */
	void StartLaughing(float Seconds);
	/** Суперудар Y: злодей летит и сбивает других. */
	void MakeBowlingBall(AActor* Kicker);

	bool bHoldsToken = false;

protected:
	virtual void OnKilled(AActor* Killer) override;
	virtual float LocomotionRunSpeed() const override { return 260.f; }

private:
	enum class EState : uint8 { Approach, WindUp, Recover, Retreat };

	AXMTHero* PickTarget() const;
	void TickBoss(float Dt, AXMTHero* Target);
	void Strike();
	void BossSlam();

	EXMTMonkeyKind Kind = EXMTMonkeyKind::Small;
	EState State = EState::Approach;
	float StateTimer = 0.f;
	float ThinkTimer = 0.f;
	float Side = 1.f;
	float LaughTimer = 0.f;
	float BowlingTimer = 0.f;
	float Damage = 6.f;
	float Reach = 110.f;
	TWeakObjectPtr<AActor> BowlingKicker;
	TWeakObjectPtr<AXMTHero> CurrentTarget;

	// босс
	float BossTimer = 2.f;
	int32 BossMove = 0;
	FVector SlamPoint = FVector::ZeroVector;
	FVector ChargeDir = FVector::ZeroVector;
	TWeakObjectPtr<AXMTFx> Warning;
	bool bSummon66 = false;
	bool bSummon33 = false;
};
