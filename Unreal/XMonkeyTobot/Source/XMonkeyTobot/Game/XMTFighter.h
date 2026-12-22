#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "Core/XMTAssets.h"
#include "XMTFighter.generated.h"

class UAnimSequence;
class UStaticMeshComponent;
class UMaterialInstanceDynamic;
class AXMTDirector;

/** Удар: кто бьёт, сколько урона и куда отбрасывает. */
struct FXMTHit
{
	float Damage = 10.f;
	FVector Dir = FVector::ForwardVector;
	float Knock = 300.f;       // сила отбрасывания, см/с
	float Lift = 0.f;          // подброс вверх, см/с
	bool bKnockDown = false;   // сбить с ног
	float Stun = 0.35f;        // сколько секунд не может действовать
	AActor* Source = nullptr;
};

/** Общая часть героев и обезьян: здоровье, получение ударов, движения модели. */
UCLASS(Abstract)
class XMONKEYTOBOT_API AXMTFighter : public ACharacter
{
	GENERATED_BODY()

public:
	AXMTFighter();

	virtual void Tick(float DeltaSeconds) override;

	/** Возвращает true, если удар прошёл. */
	virtual bool ReceiveHit(const FXMTHit& Hit);

	bool IsAlive() const { return HP > 0.f; }
	bool IsDown() const { return DownTimer > 0.f; }
	bool IsBusy() const { return StunTimer > 0.f || DownTimer > 0.f || ActionLock > 0.f; }
	float GetHP() const { return HP; }
	float GetMaxHP() const { return MaxHP; }
	int32 Team = 0;

	/** Время «стоп-кадра» после сильного удара. */
	void HitStop(float Seconds);

	/** Тряска модели при получении удара + белая вспышка. */
	void Flash(const FLinearColor& Color, float Strength = 1.f);

	AXMTDirector* Director() const;

protected:
	/** Поставить модель из /Game/XMT/Models/<Folder> и подогнать под рост (см). */
	void SetupVisual(const FString& Folder, float HeightCm, const FLinearColor& FallbackColor);
	/** Проиграть движение. Возвращает его длину в секундах (0 — движения нет). */
	float PlayAnim(const FString& Name, bool bLoop, float Rate = 1.f);
	/** Играет первое движение из списка, которое есть у модели (новые движения с запасным вариантом). */
	float PlayAnimAny(std::initializer_list<const TCHAR*> Names, bool bLoop, float Rate = 1.f);
	bool HasAnim(const FString& Name);
	/** Ходьба/бег/стойка в зависимости от скорости, если ничего другого не играет. */
	void UpdateLocomotion();

	virtual void OnKilled(AActor* Killer) {}
	virtual float LocomotionRunSpeed() const { return 350.f; }

	/** Найти соперников в секторе перед собой. */
	TArray<AXMTFighter*> FindTargets(float Reach, float Radius, float DepthTolerance = 90.f) const;

	UPROPERTY() TObjectPtr<UStaticMeshComponent> FallbackBody;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> FlashMat;
	UPROPERTY() TMap<FString, TObjectPtr<UAnimSequence>> AnimCache;

	FString Rig;
	FString CurrentAnim;
	bool bCurrentLoop = false;
	float AnimRemaining = 0.f;

	float MaxHP = 100.f;
	float HP = 100.f;
	float StunTimer = 0.f;
	float DownTimer = 0.f;
	float ActionLock = 0.f;
	float InvulnTimer = 0.f;
	float FlashTimer = 0.f;
	float HitStopTimer = 0.f;
	float DeadTimer = 0.f;
	float KnockResist = 0.f;   // 0..1, большие враги отлетают меньше
	FLinearColor FlashColor = FLinearColor::White;
	float BaseYaw = 0.f;
	FVector VisualOffset = FVector::ZeroVector;
	// через сколько кадров проверить рост модели в позе движения (0 — уже проверено)
	int32 PoseFitFrames = 0;
	float VisualHeight = 185.f;
	// Стопы модели и поправка высоты, чтобы ноги в любом движении стояли ровно на полу
	XMTAssets::FFeet Feet;
	float GroundFix = 0.f;
};
