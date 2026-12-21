#pragma once

#include "CoreMinimal.h"
#include "Game/XMTFighter.h"
#include "Core/XMTTypes.h"
#include "XMTHero.generated.h"

class UStaticMeshComponent;
class AXMTFx;

/** Кнопки, нажатые игроком в этом кадре. */
struct FXMTPadState
{
	FVector2D Move = FVector2D::ZeroVector;  // X — вправо, Y — вглубь экрана
	bool bAttack = false;
	bool bJump = false;
	bool bTransform = false;
	bool bSuper = false;
	bool bShoot = false;
};

UCLASS()
class XMONKEYTOBOT_API AXMTHero : public AXMTFighter
{
	GENERATED_BODY()

public:
	AXMTHero();

	void Init(int32 InHeroIndex, int32 InPlayerIndex, int32 InLives);
	void SetPad(const FXMTPadState& State) { Pad = State; }

	virtual void Tick(float DeltaSeconds) override;
	virtual bool ReceiveHit(const FXMTHit& Hit) override;

	const FXMTHeroDef& Def() const { return XMT::Hero(HeroIndex); }
	int32 GetHeroIndex() const { return HeroIndex; }
	int32 GetPlayerIndex() const { return PlayerIndex; }
	int32 GetLives() const { return Lives; }
	float GetSuper() const { return SuperMeter; }
	bool IsCar() const { return bCar; }
	bool IsOut() const { return bOut; }

	void AddSuper(float Amount);
	void Revive();

protected:
	virtual void OnKilled(AActor* Killer) override;
	virtual float LocomotionRunSpeed() const override { return 300.f; }

private:
	void DoAttack();
	void ResolveAttack();
	void SetCar(bool bOn);
	void StartSuper();
	void TickSuper(float Dt);
	void HitFighter(AXMTFighter* F, float Damage, float Knock, float Lift, bool bDown, float Stun);
	AXMTFighter* NearestEnemy(float MaxDist) const;

	int32 HeroIndex = 0;
	int32 PlayerIndex = 0;
	int32 Lives = 3;
	FXMTPadState Pad;

	// серия ударов
	int32 ComboStep = 0;
	float ComboWindow = 0.f;
	float AttackHitTime = -1.f;
	int32 PendingAttack = -1;      // 0..2 удары рукой, 3 пинок-добивание, 4 удар ногой в прыжке
	// двойной прыжок: на втором толчке герой делает сальто
	float FlipTime = -1.f;
	FQuat FlipBaseRot = FQuat::Identity;
	FVector FlipBaseLoc = FVector::ZeroVector;
	void StartFlip();
	void TickFlip(float Dt);

	// бластер: появляется в правой руке при выстреле и прячется через пару секунд
	UPROPERTY() TObjectPtr<USceneComponent> GunRoot;
	float GunLength = 45.f;      // длина модели бластера, см (дуло — на конце)
	float GunShowTimer = 0.f;
	float ShootCooldown = 0.f;
	void BuildGun();
	void Shoot();
	void TickGun(float Dt);
	bool bQueuedAttack = false;

	// машина
	bool bCar = false;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> CarParts;
	TMap<TWeakObjectPtr<AActor>, float> RamCooldown;
	// корпус машины: качается, кренится и уходит в занос отдельно от капсулы
	UPROPERTY() TObjectPtr<USceneComponent> CarRoot;
	struct FXMTWheel
	{
		TWeakObjectPtr<UStaticMeshComponent> Comp;
		FTransform Base;
		FVector CenterLocal = FVector::ZeroVector;
		FVector AxisLocal = FVector::XAxisVector;
		float RadiusCm = 30.f;
	};
	TArray<FXMTWheel> Wheels;
	float WheelAngle = 0.f; // радианы
	float CarDrift = 0.f;    // угол заноса, градусы (+ — зад уходит вправо)
	float CarTime = 0.f;
	float DustTimer = 0.f;
	float SkidSoundTimer = 0.f;
	float EngineTimer = 0.f;
	void TickCar(float Dt);

	// суперудар
	float SuperMeter = 0.f;
	float SuperTime = -1.f;
	TWeakObjectPtr<AXMTFighter> SuperTarget;
	// кого уже задел текущий суперудар (чтобы рывок не бил одного и того же каждый кадр)
	TSet<TWeakObjectPtr<AActor>> SuperHitOnce;
	TWeakObjectPtr<AXMTFx> SuperFx;
	FVector SuperDir = FVector::ForwardVector;

	bool bOut = false;
	float RespawnTimer = 0.f;
};
