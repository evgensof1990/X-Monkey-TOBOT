#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Core/XMTAssets.h"
#include "XMTStage.generated.h"

class UStaticMeshComponent;
class UInstancedStaticMeshComponent;
class USpotLightComponent;
class UPointLightComponent;
class USkeletalMeshComponent;
class UCameraComponent;
class UPostProcessComponent;
class UMaterialInstanceDynamic;
class UDirectionalLightComponent;

/** Какую сцену собирает AXMTStage. */
enum class EXMTStageKind : uint8 { Showroom, SpacePlatform };

/**
 * Декорации, свет и атмосфера. Всё собирается кодом из простых форм движка
 * с PBR-материалами, освещением Lumen, объёмным туманом и постобработкой.
 *
 *  - Showroom: тёмный ангар-витрина для меню и выбора героя (герои на подиумах,
 *    кинокамера плавно облетает сцену).
 *  - SpacePlatform: уровень 1, огромная станция над планетой.
 */
UCLASS()
class XMONKEYTOBOT_API AXMTStage : public AActor
{
	GENERATED_BODY()

public:
	AXMTStage();

	void Build(EXMTStageKind InKind, float InLength = 0.f);

	virtual void Tick(float DeltaSeconds) override;

	// ---- витрина меню
	/** Показать героя на подиуме (Slot 0 — игрок 1, Slot 1 — игрок 2; Hero -1 — убрать). */
	void ShowHero(int32 Slot, int32 HeroIndex, bool bCheer);
	/** Ракурс камеры витрины: 0 заставка, 1 главное меню, 2 выбор героя, 3 настройки. */
	void SetShot(int32 Shot);
	UCameraComponent* GetCamera() const { return Camera; }

	// ---- общие помощники для постройки
	UStaticMeshComponent* AddMesh(EXMTShape Shape, const FVector& Loc, const FVector& ScaleMeters, UMaterialInterface* Mat,
		const FRotator& Rot = FRotator::ZeroRotator, bool bCollide = false);
	UInstancedStaticMeshComponent* AddInstanced(EXMTShape Shape, UMaterialInterface* Mat, bool bCollide = false);
	UPointLightComponent* AddPointLight(const FVector& Loc, const FLinearColor& Color, float Candela, float Radius);
	USpotLightComponent* AddSpot(const FVector& Loc, const FVector& Target, const FLinearColor& Color, float Candela,
		float OuterAngle, float Radius, float Volumetric);

	UPROPERTY() TObjectPtr<USceneComponent> Root;
	UPROPERTY() TObjectPtr<UCameraComponent> Camera;
	UPROPERTY() TObjectPtr<UPostProcessComponent> Post;

private:
	template <typename T>
	T* NewComp(USceneComponent* Parent = nullptr);

	void BuildCommonPost(bool bSpace);
	void BuildStars(float Radius, int32 Count);
	void BuildPlanet(const FVector& Center, float RadiusM, const FLinearColor& Color, const FLinearColor& Rim);
	void BuildShowroom();
	void BuildSpacePlatform(float Length);
	void FitHero(int32 Slot);

	EXMTStageKind Kind = EXMTStageKind::Showroom;
	float Time = 0.f;

	// витрина
	UPROPERTY() TArray<TObjectPtr<USkeletalMeshComponent>> HeroMeshes;
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> Pedestals;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> RingMats;
	UPROPERTY() TArray<TObjectPtr<USpotLightComponent>> RimLights;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> FallbackBodies;
	TArray<int32> ShownHero;
	TArray<float> CheerTimer;
	TArray<int32> PoseFit;
	TArray<XMTAssets::FFeet> HeroFeet;
	int32 CurrentShot = 0;
	FVector CamLoc = FVector::ZeroVector;
	FVector CamLook = FVector::ZeroVector;
	float CamFov = 40.f;

	// пылинки в лучах света
	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Dust;
	TArray<FVector> DustPos;
	TArray<FVector> DustVel;

	UPROPERTY() TObjectPtr<USceneComponent> PlanetPivot;
	UPROPERTY() TObjectPtr<UDirectionalLightComponent> Sun;
};
