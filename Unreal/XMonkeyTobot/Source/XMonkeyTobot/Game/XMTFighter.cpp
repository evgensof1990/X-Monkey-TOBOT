#include "Game/XMTFighter.h"
#include "Game/XMTDirector.h"
#include "Core/XMTAssets.h"
#include "XMonkeyTobot.h"

#include "Animation/AnimSequence.h"
#include "Animation/Skeleton.h"
#include "Components/CapsuleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "EngineUtils.h"
#include "Engine/SkeletalMesh.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "HAL/IConsoleManager.h"
#include "Kismet/GameplayStatics.h"
#include "Materials/MaterialInstanceDynamic.h"

static TAutoConsoleVariable<float> CVarModelYaw(
	TEXT("xmt.ModelYaw"), -90.f,
	TEXT("Поворот моделей персонажей (градусы), если после импорта они смотрят не туда. Например: xmt.ModelYaw -90"));

static TAutoConsoleVariable<int32> CVarGroundFeet(
	TEXT("xmt.GroundFeet"), 1,
	TEXT("1 — ставить ноги моделей точно на пол по костям стоп в каждом кадре, 0 — выключить"));

AXMTFighter::AXMTFighter()
{
	PrimaryActorTick.bCanEverTick = true;

	GetCapsuleComponent()->InitCapsuleSize(38.f, 92.f);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_Pawn, ECR_Overlap);

	UCharacterMovementComponent* Move = GetCharacterMovement();
	Move->bOrientRotationToMovement = true;
	Move->RotationRate = FRotator(0.f, 1080.f, 0.f);
	Move->MaxAcceleration = 4000.f;
	Move->BrakingDecelerationWalking = 3500.f;
	Move->GroundFriction = 10.f;
	Move->JumpZVelocity = 720.f;
	Move->GravityScale = 2.f;
	Move->AirControl = 0.6f;
	Move->bConstrainToPlane = false;
	bUseControllerRotationYaw = false;

	GetMesh()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	GetMesh()->VisibilityBasedAnimTickOption = EVisibilityBasedAnimTickOption::AlwaysTickPoseAndRefreshBones;

	FallbackBody = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("FallbackBody"));
	FallbackBody->SetupAttachment(GetCapsuleComponent());
	FallbackBody->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	FallbackBody->SetVisibility(false);
}

AXMTDirector* AXMTFighter::Director() const
{
	for (TActorIterator<AXMTDirector> It(GetWorld()); It; ++It)
	{
		return *It;
	}
	return nullptr;
}

void AXMTFighter::SetupVisual(const FString& Folder, float HeightCm, const FLinearColor& FallbackColor)
{
	Rig = Folder;
	USkeletalMesh* ModelMesh = XMTAssets::SkeletalMesh(Folder);
	const float HalfHeight = GetCapsuleComponent()->GetUnscaledCapsuleHalfHeight();
	BaseYaw = CVarModelYaw.GetValueOnGameThread();
	if (ModelMesh)
	{
		GetMesh()->SetSkeletalMeshAsset(ModelMesh);
		XMTAssets::FixModelMaterials(GetMesh());
		const FBoxSphereBounds B = ModelMesh->GetBounds();
		const float H = FMath::Max(B.BoxExtent.Z * 2.f, 1.f);
		const float Scale = HeightCm / H;
		GetMesh()->SetRelativeScale3D(FVector(Scale));
		VisualOffset = FVector(0.f, 0.f, -HalfHeight - (B.Origin.Z - B.BoxExtent.Z) * Scale);
		GetMesh()->SetRelativeLocationAndRotation(VisualOffset, FRotator(0.f, BaseYaw, 0.f));
		GetMesh()->SetAnimationMode(EAnimationMode::AnimationSingleNode);
		FallbackBody->SetVisibility(false);
		VisualHeight = HeightCm;
		PoseFitFrames = 3;
		GroundFix = 0.f;
		XMTAssets::FindFeet(GetMesh(), Feet);
	}
	else
	{
		// Модели ещё не импортированы: простая капсула нужного цвета, чтобы игра всё равно работала
		UE_LOG(LogXMT, Warning, TEXT("Нет модели %s — используется запасная фигура"), *Folder);
		FallbackBody->SetStaticMesh(XMTAssets::Shape(EXMTShape::Cylinder));
		FallbackBody->SetRelativeScale3D(FVector(0.7f, 0.7f, HeightCm / 100.f));
		FallbackBody->SetRelativeLocation(FVector(0.f, 0.f, -HalfHeight + HeightCm * 0.5f));
		FallbackBody->SetMaterial(0, XMTAssets::Surface(this, FallbackColor, 0.6f, 0.35f));
		FallbackBody->SetVisibility(true);
	}

	FlashMat = XMTAssets::Glow(this, FLinearColor::White, 0.f);
	GetMesh()->SetOverlayMaterial(FlashMat);
}

float AXMTFighter::PlayAnim(const FString& Name, bool bLoop, float Rate)
{
	if (Rig.IsEmpty() || GetMesh()->GetSkeletalMeshAsset() == nullptr)
	{
		return 0.f;
	}
	UAnimSequence* Anim = nullptr;
	if (TObjectPtr<UAnimSequence>* Found = AnimCache.Find(Name))
	{
		Anim = *Found;
	}
	else
	{
		Anim = XMTAssets::Anim(Rig, Name);
		AnimCache.Add(Name, Anim);
	}
	if (!Anim)
	{
		return 0.f;
	}
	if (CurrentAnim == Name && bLoop && bCurrentLoop)
	{
		GetMesh()->SetPlayRate(Rate);
		return Anim->GetPlayLength() / FMath::Max(Rate, 0.01f);
	}
	if (Anim->GetSkeleton() != GetMesh()->GetSkeletalMeshAsset()->GetSkeleton())
	{
		XMTAssets::Report(FString::Printf(TEXT("Движение %s не подходит к скелету модели %s"), *Anim->GetName(), *Rig));
	}
	CurrentAnim = Name;
	bCurrentLoop = bLoop;
	GetMesh()->PlayAnimation(Anim, bLoop);
	GetMesh()->SetPlayRate(Rate);
	AnimRemaining = bLoop ? 0.f : Anim->GetPlayLength() / FMath::Max(Rate, 0.01f);
	return Anim->GetPlayLength() / FMath::Max(Rate, 0.01f);
}

bool AXMTFighter::HasAnim(const FString& Name)
{
	if (Rig.IsEmpty())
	{
		return false;
	}
	if (TObjectPtr<UAnimSequence>* Found = AnimCache.Find(Name))
	{
		return *Found != nullptr;
	}
	UAnimSequence* Anim = XMTAssets::Anim(Rig, Name, false);
	AnimCache.Add(Name, Anim);
	return Anim != nullptr;
}

float AXMTFighter::PlayAnimAny(std::initializer_list<const TCHAR*> Names, bool bLoop, float Rate)
{
	const TCHAR* Last = nullptr;
	for (const TCHAR* N : Names)
	{
		Last = N;
		if (HasAnim(N))
		{
			return PlayAnim(N, bLoop, Rate);
		}
	}
	return Last ? PlayAnim(Last, bLoop, Rate) : 0.f;
}

void AXMTFighter::UpdateLocomotion()
{
	if (AnimRemaining > 0.f || !IsAlive() || DownTimer > 0.f)
	{
		return;
	}
	const UCharacterMovementComponent* Move = GetCharacterMovement();
	if (Move->IsFalling())
	{
		// в воздухе — поза прыжка ниндзя (новое движение), если её нет — старый прыжок
		if (CurrentAnim != TEXT("jump") && CurrentAnim != TEXT("airpose"))
		{
			PlayAnimAny({ TEXT("airpose"), TEXT("jump") }, true, 0.8f);
		}
		return;
	}
	const float Speed = GetVelocity().Size2D();
	if (Speed > LocomotionRunSpeed())
	{
		PlayAnim(TEXT("run"), true, FMath::Clamp(Speed / 520.f, 0.8f, 1.5f));
	}
	else if (Speed > 30.f)
	{
		PlayAnim(TEXT("walk"), true, FMath::Clamp(Speed / 220.f, 0.7f, 1.6f));
	}
	else
	{
		PlayAnim(TEXT("idle"), true);
	}
}

void AXMTFighter::HitStop(float Seconds)
{
	HitStopTimer = FMath::Max(HitStopTimer, Seconds);
	CustomTimeDilation = 0.03f;
}

void AXMTFighter::Flash(const FLinearColor& Color, float Strength)
{
	FlashColor = Color;
	FlashTimer = 0.12f * Strength;
}

bool AXMTFighter::ReceiveHit(const FXMTHit& Hit)
{
	if (!IsAlive() || InvulnTimer > 0.f)
	{
		return false;
	}
	HP = FMath::Max(0.f, HP - Hit.Damage);
	Flash(FLinearColor::White, 1.f);

	FVector Dir = Hit.Dir;
	Dir.Z = 0.f;
	Dir.Normalize();
	const float K = 1.f - KnockResist;
	if (Hit.Knock > 0.f || Hit.Lift > 0.f)
	{
		LaunchCharacter(Dir * Hit.Knock * K + FVector(0.f, 0.f, Hit.Lift * K), true, true);
	}
	if (!Dir.IsNearlyZero())
	{
		SetActorRotation(FRotator(0.f, (-Dir).Rotation().Yaw, 0.f));
	}

	if (HP <= 0.f)
	{
		DownTimer = 999.f;
		StunTimer = 0.f;
		PlayAnimAny({ TEXT("death"), TEXT("down") }, false);
		OnKilled(Hit.Source);
		return true;
	}
	if (Hit.bKnockDown && KnockResist < 0.9f)
	{
		DownTimer = 1.2f;
		PlayAnim(TEXT("down"), false, 1.2f);
	}
	else
	{
		StunTimer = FMath::Max(StunTimer, Hit.Stun * K);
		// разные реакции на удар: сильный отбрасывает, лёгкий — в голову или в корпус
		if (Hit.Knock > 250.f)
		{
			PlayAnimAny({ TEXT("knockback"), TEXT("hurt") }, false, 1.3f);
		}
		else if (FMath::RandBool())
		{
			PlayAnimAny({ TEXT("hithead"), TEXT("hurt") }, false, 1.4f);
		}
		else
		{
			PlayAnim(TEXT("hurt"), false, 1.4f);
		}
	}
	return true;
}

TArray<AXMTFighter*> AXMTFighter::FindTargets(float Reach, float Radius, float DepthTolerance) const
{
	TArray<AXMTFighter*> Out;
	const FVector Fwd = GetActorForwardVector().GetSafeNormal2D();
	const FVector Center = GetActorLocation() + Fwd * Reach;
	for (TActorIterator<AXMTFighter> It(GetWorld()); It; ++It)
	{
		AXMTFighter* F = *It;
		if (F == this || F->Team == Team || !F->IsAlive())
		{
			continue;
		}
		const FVector D = F->GetActorLocation() - Center;
		if (D.Size2D() <= Radius + 30.f && FMath::Abs(D.Z) < 200.f)
		{
			Out.Add(F);
		}
	}
	return Out;
}

void AXMTFighter::Tick(float DeltaSeconds)
{
	// Таймеры идут по «настоящему» времени, а не по замедленному после удара
	const float Dt = GetWorld()->GetDeltaSeconds();
	Super::Tick(DeltaSeconds);

	if (HitStopTimer > 0.f)
	{
		HitStopTimer -= Dt;
		if (HitStopTimer <= 0.f)
		{
			CustomTimeDilation = 1.f;
		}
	}
	StunTimer = FMath::Max(0.f, StunTimer - DeltaSeconds);
	ActionLock = FMath::Max(0.f, ActionLock - DeltaSeconds);
	InvulnTimer = FMath::Max(0.f, InvulnTimer - DeltaSeconds);
	if (AnimRemaining > 0.f)
	{
		AnimRemaining -= DeltaSeconds;
	}
	if (DownTimer > 0.f && DownTimer < 900.f)
	{
		DownTimer -= DeltaSeconds;
		if (DownTimer <= 0.f)
		{
			const float L = PlayAnim(TEXT("getup"), false, 1.3f);
			StunTimer = FMath::Max(L, 0.3f);
			InvulnTimer = FMath::Max(InvulnTimer, 0.5f);
		}
	}

	// вспышка при попадании
	if (FlashMat)
	{
		FlashTimer = FMath::Max(0.f, FlashTimer - Dt);
		const float I = FlashTimer > 0.f ? 2.5f * (FlashTimer / 0.12f) : 0.f;
		FlashMat->SetScalarParameterValue(TEXT("Intensity"), I);
		FlashMat->SetVectorParameterValue(TEXT("Color"), FlashColor);
	}
	// мигание при неуязвимости
	if (InvulnTimer > 0.f && IsAlive())
	{
		const bool bVisible = FMath::Fmod(InvulnTimer, 0.16f) > 0.05f;
		GetMesh()->SetVisibility(bVisible || GetMesh()->GetSkeletalMeshAsset() == nullptr);
	}
	else if (!GetMesh()->IsVisible() && GetMesh()->GetSkeletalMeshAsset() != nullptr && !IsHidden())
	{
		GetMesh()->SetVisibility(true);
	}

	// дрожь модели при попадании
	if (GetMesh()->GetSkeletalMeshAsset())
	{
		if (PoseFitFrames > 0 && --PoseFitFrames == 0)
		{
			XMTAssets::RefitPosed(GetMesh(), VisualHeight, -GetCapsuleComponent()->GetUnscaledCapsuleHalfHeight(), VisualOffset);
		}
		// Ноги на пол: пока герой или обезьяна стоит или идёт, подошва нижней ноги
		// должна совпадать с низом капсулы. В прыжке и лёжа поправку не трогаем.
		if (PoseFitFrames == 0 && IsAlive() && !IsDown() && StunTimer <= 0.f && GetCharacterMovement()->IsMovingOnGround()
			&& CVarGroundFeet.GetValueOnGameThread() != 0)
		{
			float SoleZ = 0.f;
			if (XMTAssets::SoleWorldZ(GetMesh(), Feet, SoleZ))
			{
				const float FloorZ = GetCapsuleComponent()->GetComponentLocation().Z - GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
				const float Want = FMath::Clamp(GroundFix + (FloorZ - SoleZ), -0.35f * VisualHeight, 0.35f * VisualHeight);
				// быстро, но без дрожи: шаг ноги не должен дёргать всё тело
				GroundFix = FMath::FInterpTo(GroundFix, Want, Dt, 14.f);
			}
		}
		FVector Shake = FVector::ZeroVector;
		if (StunTimer > 0.f && DownTimer <= 0.f)
		{
			Shake = FVector(FMath::FRandRange(-3.f, 3.f), FMath::FRandRange(-3.f, 3.f), 0.f) * FMath::Min(StunTimer * 6.f, 1.f);
		}
		GetMesh()->SetRelativeLocation(VisualOffset + Shake + FVector(0.f, 0.f, GroundFix));
	}
}
