#include "Game/XMTHero.h"
#include "Game/XMTDirector.h"
#include "Game/XMTFx.h"
#include "Game/XMTBolt.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Engine/StaticMesh.h"
#include "Game/XMTMonkey.h"
#include "Core/XMTAssets.h"
#include "Core/XMTGameInstance.h"

#include "Components/CapsuleComponent.h"
#include "HAL/IConsoleManager.h"
#include "Components/SkeletalMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "EngineUtils.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/CharacterMovementComponent.h"

AXMTHero::AXMTHero()
{
	Team = 0;
}

void AXMTHero::Init(int32 InHeroIndex, int32 InPlayerIndex, int32 InLives)
{
	HeroIndex = InHeroIndex;
	PlayerIndex = InPlayerIndex;
	Lives = InLives;
	const FXMTHeroDef& D = Def();
	MaxHP = D.HP;
	HP = MaxHP;
	GetCharacterMovement()->MaxWalkSpeed = D.Speed * 100.f;
	SetupVisual(D.Rig, 185.f * D.Size, D.Primary);
	SuperMeter = 30.f;
	BuildGun();

	// Машина: все детали модели из папки машины, подогнанные под длину ~3.4 м
	TArray<UStaticMesh*> Meshes = XMTAssets::StaticMeshes(D.Car);
	FBox Total(ForceInit);
	for (UStaticMesh* M : Meshes)
	{
		Total += M->GetBoundingBox();
	}
	if (Meshes.Num() > 0 && Total.IsValid)
	{
		const FVector Size = Total.GetSize();
		const float Len = FMath::Max(Size.X, Size.Y);
		const float Scale = 340.f * D.Size / FMath::Max(Len, 1.f);
		// модели машин после импорта смотрят назад, поэтому разворачиваем на 180°
		const float Yaw = (Size.Y > Size.X ? 90.f : 0.f) + 180.f;
		const float HalfHeight = GetCapsuleComponent()->GetUnscaledCapsuleHalfHeight();
		CarRoot = NewObject<USceneComponent>(this);
		CarRoot->SetupAttachment(GetCapsuleComponent());
		CarRoot->RegisterComponent();
		for (UStaticMesh* M : Meshes)
		{
			UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
			C->SetStaticMesh(M);
			C->SetupAttachment(CarRoot);
			C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			C->SetRelativeScale3D(FVector(Scale));
			const FVector Center = Total.GetCenter();
			C->SetRelativeRotation(FRotator(0.f, Yaw, 0.f));
			C->SetRelativeLocation(FRotator(0.f, Yaw, 0.f).RotateVector(FVector(-Center.X, -Center.Y, 0.f) * Scale)
				+ FVector(0.f, 0.f, -HalfHeight - Total.Min.Z * Scale));
			C->SetVisibility(false);
			C->RegisterComponent();
			CarParts.Add(C);
			// колёса — отдельные детали модели (wheel_FL, wheel_FR...): крутим их вокруг своей оси
			if (M->GetName().Contains(TEXT("wheel")))
			{
				const FBox WB = M->GetBoundingBox();
				FXMTWheel W;
				W.Comp = C;
				W.Base = C->GetRelativeTransform();
				W.CenterLocal = WB.GetCenter();
				// ось колеса — поперёк машины: короткая горизонтальная сторона модели
				W.AxisLocal = Size.Y > Size.X ? FVector::XAxisVector : FVector::YAxisVector;
				W.RadiusCm = FMath::Max(WB.GetExtent().Z * Scale, 5.f);
				Wheels.Add(W);
			}
		}
	}
}

void AXMTHero::AddSuper(float Amount)
{
	SuperMeter = FMath::Clamp(SuperMeter + Amount, 0.f, 100.f);
}

AXMTFighter* AXMTHero::NearestEnemy(float MaxDist) const
{
	AXMTFighter* Best = nullptr;
	float BestD = MaxDist;
	for (TActorIterator<AXMTFighter> It(GetWorld()); It; ++It)
	{
		AXMTFighter* F = *It;
		if (F->Team == Team || !F->IsAlive())
		{
			continue;
		}
		const float D = FVector::Dist2D(F->GetActorLocation(), GetActorLocation());
		if (D < BestD)
		{
			BestD = D;
			Best = F;
		}
	}
	return Best;
}

void AXMTHero::HitFighter(AXMTFighter* F, float Damage, float Knock, float Lift, bool bDown, float Stun)
{
	if (!F)
	{
		return;
	}
	FXMTHit Hit;
	Hit.Damage = Damage * Def().Power;
	Hit.Dir = (F->GetActorLocation() - GetActorLocation()).GetSafeNormal2D();
	Hit.Knock = Knock;
	Hit.Lift = Lift;
	Hit.bKnockDown = bDown;
	Hit.Stun = Stun;
	Hit.Source = this;
	if (F->ReceiveHit(Hit))
	{
		const FVector P = F->GetActorLocation() + FVector(0.f, 0.f, 40.f) - Hit.Dir * 30.f;
		AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, P, FMath::Lerp(Def().Primary, FLinearColor::White, 0.5f), bDown ? 0.9f : 0.55f, 0.18f);
		HitStop(bDown ? 0.09f : 0.05f);
		F->HitStop(bDown ? 0.09f : 0.05f);
		AddSuper(bDown ? 5.f : 3.f);
		if (AXMTDirector* Dir = Director())
		{
			Dir->Shake(bDown ? 9.f : 4.f);
		}
		XMTAssets::PlaySfx(this, bDown ? TEXT("kick") : (FMath::RandBool() ? TEXT("punch") : TEXT("punch2")), 0.8f);
	}
}

void AXMTHero::DoAttack()
{
	if (bCar)
	{
		return;
	}
	if (GetCharacterMovement()->IsFalling())
	{
		// удар ногой в прыжке: отдельное движение «летящий пинок» и рывок вперёд-вниз
		TickFlip(1.f); // если шло сальто — сразу выпрямляемся
		PendingAttack = 4;
		PlayAnimAny({ TEXT("airkick"), TEXT("kick") }, false, 1.1f);
		AttackHitTime = 0.16f;
		ActionLock = 0.4f;
		LaunchCharacter(GetActorForwardVector() * 650.f + FVector(0.f, 0.f, 120.f), true, true);
		XMTAssets::PlaySfx(this, TEXT("whoosh"), 0.4f, 0.1f);
		return;
	}
	if (ComboWindow <= 0.f)
	{
		ComboStep = 0;
	}
	PendingAttack = ComboStep;
	// серия из четырёх: джеб, кросс, хук, пинок. Если новых движений нет — старые удары
	const float Rate = 1.35f + (Def().Speed - 5.f) * 0.12f;
	float Len = 0.f;
	switch (ComboStep)
	{
	case 0: Len = PlayAnimAny({ TEXT("jab"), TEXT("punch") }, false, Rate * 1.1f); break;
	case 1: Len = PlayAnimAny({ TEXT("cross"), TEXT("punch2") }, false, Rate * 1.1f); break;
	case 2: Len = PlayAnimAny({ TEXT("hook"), TEXT("punch") }, false, Rate); break;
	default: Len = PlayAnim(TEXT("kick"), false, Rate); break;
	}
	AttackHitTime = ComboStep == 3 ? 0.2f : 0.13f;
	ActionLock = FMath::Clamp(Len * 0.55f, 0.24f, 0.5f);
	ComboWindow = ActionLock + 0.35f;
	ComboStep = (ComboStep + 1) % 4;
	XMTAssets::PlaySfx(this, TEXT("whoosh"), 0.35f, 0.15f);

	// небольшой шаг вперёд с ударом — ощущение веса
	LaunchCharacter(GetActorForwardVector() * (PendingAttack == 3 ? 380.f : 220.f), true, false);
}

static TAutoConsoleVariable<float> CVarGunYaw(TEXT("xmt.GunYaw"), -90.f,
	TEXT("Поворот модели бластера вокруг вертикали, градусы (если дуло смотрит не туда)"));

void AXMTHero::BuildGun()
{
	const FXMTHeroDef& D = Def();
	GunRoot = NewObject<USceneComponent>(this);
	GunRoot->SetupAttachment(GetCapsuleComponent());
	GunRoot->SetUsingAbsoluteRotation(true);
	GunRoot->SetUsingAbsoluteLocation(true);
	GunRoot->RegisterComponent();

	// чуть крупнее настоящих: камера смотрит сверху и издалека, иначе оружие не разглядеть
	const float Want = (D.Blaster == EXMTBlaster::Pistol ? 55.f : D.Blaster == EXMTBlaster::Cannon ? 95.f : 82.f) * D.Size;
	TArray<UStaticMesh*> Meshes = XMTAssets::StaticMeshes(D.BlasterModel);
	FBox Total(ForceInit);
	for (UStaticMesh* M : Meshes)
	{
		Total += M->GetBoundingBox();
	}
	if (Meshes.Num() > 0 && Total.IsValid)
	{
		// настоящая модель: подгоняем по длине, центр — в руке
		const FVector Size = Total.GetSize();
		const float Len = FMath::Max3(Size.X, Size.Y, Size.Z);
		const float Scale = Want / FMath::Max(Len, 1.f);
		const FRotator Rot(0.f, CVarGunYaw.GetValueOnGameThread(), 0.f);
		for (UStaticMesh* M : Meshes)
		{
			UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
			C->SetStaticMesh(M);
			C->SetupAttachment(GunRoot);
			C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			C->SetRelativeScale3D(FVector(Scale));
			C->SetRelativeRotation(Rot);
			C->SetRelativeLocation(Rot.RotateVector(-Total.GetCenter() * Scale) + FVector(Want * 0.25f, 0.f, 0.f));
			C->RegisterComponent();
			XMTAssets::FixModelMaterials(C);
		}
	}
	else
	{
		// запасной бластер из простых форм: корпус, ствол, рукоять и светящаяся полоса цвета героя
		struct FPart { EXMTShape S; FVector Loc; FVector Scale; FRotator Rot; int32 Mat; };
		const float L = Want / 100.f;
		const FPart Parts[] = {
			{ EXMTShape::Cube, FVector(Want * 0.15f, 0, 0), FVector(L * 0.6f, 0.07f, 0.1f), FRotator::ZeroRotator, 0 },
			{ EXMTShape::Cylinder, FVector(Want * 0.5f, 0, 2.f), FVector(0.045f, 0.045f, L * 0.45f), FRotator(90.f, 0.f, 0.f), 0 },
			{ EXMTShape::Cube, FVector(-Want * 0.02f, 0, -7.f), FVector(0.06f, 0.05f, 0.13f), FRotator(-15.f, 0.f, 0.f), 1 },
			{ EXMTShape::Cube, FVector(Want * 0.15f, 0, 5.5f), FVector(L * 0.5f, 0.03f, 0.015f), FRotator::ZeroRotator, 2 },
		};
		UMaterialInterface* Mats[3] = {
			XMTAssets::Surface(this, FLinearColor(0.05f, 0.055f, 0.06f), 0.9f, 0.3f),
			XMTAssets::Surface(this, D.Secondary * 0.5f, 0.3f, 0.6f),
			XMTAssets::Glow(this, D.Eye, 10.f),
		};
		for (const FPart& Pt : Parts)
		{
			UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
			C->SetStaticMesh(XMTAssets::Shape(Pt.S));
			C->SetupAttachment(GunRoot);
			C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			C->SetCastShadow(false);
			C->SetRelativeLocation(Pt.Loc);
			C->SetRelativeRotation(Pt.Rot);
			C->SetRelativeScale3D(Pt.Scale);
			C->SetMaterial(0, Mats[Pt.Mat]);
			C->RegisterComponent();
		}
	}
	GunLength = Want;
	GunRoot->SetVisibility(false, true);
}

void AXMTHero::Shoot()
{
	if (ShootCooldown > 0.f || bCar || !GunRoot)
	{
		return;
	}
	const FXMTHeroDef& D = Def();
	// поворачиваемся к ближайшему врагу впереди, если он рядом
	FVector Dir = GetActorForwardVector().GetSafeNormal2D();
	if (AXMTFighter* N = NearestEnemy(1400.f))
	{
		const FVector To = (N->GetActorLocation() - GetActorLocation()).GetSafeNormal2D();
		if (FVector::DotProduct(To, Dir) > 0.3f)
		{
			Dir = To;
			SetActorRotation(Dir.Rotation());
		}
	}
	PlayAnimAny({ TEXT("shoot"), TEXT("punch") }, false, 1.4f);
	ActionLock = 0.18f;
	GunShowTimer = 2.f;
	GunRoot->SetVisibility(true, true);
	TickGun(0.f);
	const FVector Muzzle = GunRoot->GetComponentLocation() + Dir * GunLength * 0.75f;

	AXMTBolt::FParams P;
	P.Dir = Dir;
	P.Team = Team;
	P.Color = FMath::Lerp(D.Eye, FLinearColor::White, 0.25f);
	float Cool = 0.3f;
	switch (D.Blaster)
	{
	case EXMTBlaster::Pistol:
		P.Damage = 5.f * D.Power; P.Speed = 2600.f; Cool = 0.26f;
		AXMTBolt::Fire(GetWorld(), this, Muzzle, P);
		break;
	case EXMTBlaster::Rifle:
		P.Damage = 7.f * D.Power; P.Speed = 4200.f; P.Life = 0.7f; P.bPierce = true; P.Size = 0.9f; Cool = 0.45f;
		AXMTBolt::Fire(GetWorld(), this, Muzzle, P);
		break;
	case EXMTBlaster::Shotgun:
		P.Damage = 3.5f * D.Power; P.Speed = 2300.f; P.Life = 0.45f; P.Size = 0.8f; Cool = 0.7f;
		for (int32 i = -1; i <= 1; ++i)
		{
			P.Dir = Dir.RotateAngleAxis(i * 12.f, FVector::UpVector);
			AXMTBolt::Fire(GetWorld(), this, Muzzle, P);
		}
		break;
	case EXMTBlaster::Cannon:
		P.Damage = 14.f * D.Power; P.Speed = 1500.f; P.Life = 0.9f; P.Size = 1.8f; P.Blast = 230.f; Cool = 1.1f;
		AXMTBolt::Fire(GetWorld(), this, Muzzle, P);
		break;
	}
	ShootCooldown = Cool;
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, Muzzle, P.Color, 0.25f, 0.08f);
	XMTAssets::PlaySfx(this, D.Blaster == EXMTBlaster::Cannon ? TEXT("boom") : TEXT("blaster"), 0.5f, 0.12f);
}

void AXMTHero::TickGun(float Dt)
{
	ShootCooldown = FMath::Max(0.f, ShootCooldown - Dt);
	if (!GunRoot || GunShowTimer <= 0.f)
	{
		return;
	}
	GunShowTimer -= Dt;
	if (GunShowTimer <= 0.f || bCar || IsDown())
	{
		GunShowTimer = 0.f;
		GunRoot->SetVisibility(false, true);
		return;
	}
	// бластер в правой руке, ствол смотрит туда же, куда герой
	FVector Hand = GetMesh()->GetBoneLocation(TEXT("RightHand"));
	if (Hand.IsZero())
	{
		Hand = GetActorLocation() + GetActorForwardVector() * 40.f + FVector(0.f, 0.f, 30.f);
	}
	GunRoot->SetWorldLocationAndRotation(Hand, GetActorRotation());
}

void AXMTHero::StartFlip()
{
	if (FlipTime >= 0.f)
	{
		return;
	}
	FlipTime = 0.f;
	FlipBaseRot = GetMesh()->GetRelativeRotation().Quaternion();
	FlipBaseLoc = GetMesh()->GetRelativeLocation();
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Ring, GetActorLocation() - FVector(0.f, 0.f, 70.f), Def().Primary, 0.8f, 0.3f);
}

void AXMTHero::TickFlip(float Dt)
{
	if (FlipTime < 0.f)
	{
		return;
	}
	static constexpr float FlipLen = 0.5f;
	FlipTime += Dt;
	const bool bDone = FlipTime >= FlipLen || !GetCharacterMovement()->IsFalling();
	// вращение вокруг поперечной оси героя через центр капсулы — переднее сальто
	const float T = bDone ? 1.f : FMath::InterpEaseInOut(0.f, 1.f, FlipTime / FlipLen, 1.6f);
	const FQuat Q(FVector::RightVector, FMath::DegreesToRadians(360.f * T));
	GetMesh()->SetRelativeLocationAndRotation(Q.RotateVector(FlipBaseLoc), Q * FlipBaseRot);
	if (bDone)
	{
		GetMesh()->SetRelativeLocationAndRotation(FlipBaseLoc, FlipBaseRot);
		FlipTime = -1.f;
	}
}

void AXMTHero::ResolveAttack()
{
	const float S = Def().Size;
	const bool bFinisher = PendingAttack >= 3;
	const bool bHook = PendingAttack == 2;
	const TArray<AXMTFighter*> Targets = FindTargets(75.f * S, 80.f * S);
	for (AXMTFighter* F : Targets)
	{
		if (bFinisher)
		{
			HitFighter(F, 14.f, 650.f, 280.f, true, 0.6f);
		}
		else if (bHook)
		{
			HitFighter(F, 10.f, 300.f, 60.f, false, 0.5f);
		}
		else
		{
			HitFighter(F, 8.f, 160.f, 0.f, false, 0.4f);
		}
	}
	PendingAttack = -1;
}

void AXMTHero::SetCar(bool bOn)
{
	if (CarParts.Num() == 0 || bOn == bCar)
	{
		return;
	}
	bCar = bOn;
	for (UStaticMeshComponent* C : CarParts)
	{
		C->SetVisibility(bOn);
	}
	GetMesh()->SetHiddenInGame(bOn);
	GetCharacterMovement()->MaxWalkSpeed = Def().Speed * 100.f * (bOn ? 1.8f : 1.f);
	GetCharacterMovement()->RotationRate = FRotator(0.f, bOn ? 420.f : 1080.f, 0.f);
	// у машины слабое сцепление: нос поворачивает сразу, а скорость догоняет его с запозданием —
	// так получается занос на поворотах и накат после отпускания стика
	GetCharacterMovement()->GroundFriction = bOn ? 1.6f : 10.f;
	GetCharacterMovement()->BrakingDecelerationWalking = bOn ? 700.f : 3500.f;
	GetCharacterMovement()->MaxAcceleration = bOn ? 2600.f : 4000.f;
	CarDrift = 0.f;
	if (CarRoot)
	{
		CarRoot->SetRelativeLocationAndRotation(FVector::ZeroVector, FRotator::ZeroRotator);
	}
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, GetActorLocation(), Def().Primary, 1.4f, 0.35f);
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Ring, GetActorLocation() - FVector(0, 0, 88.f), Def().Primary, 1.2f, 0.45f);
	XMTAssets::PlaySfx(this, TEXT("transform"), 0.9f);
	ActionLock = 0.25f;
}

static TAutoConsoleVariable<float> CVarWheelSpin(TEXT("xmt.WheelSpin"), 1.f,
	TEXT("Направление вращения колёс машин: 1 или -1"));

void AXMTHero::TickCar(float Dt)
{
	if (!CarRoot)
	{
		return;
	}
	CarTime += Dt;
	const float WheelSpinSign = CVarWheelSpin.GetValueOnGameThread();
	const FVector Vel = GetVelocity() * FVector(1.f, 1.f, 0.f);
	const float Speed = Vel.Size();
	const FVector Fwd = GetActorForwardVector().GetSafeNormal2D();
	// занос: угол между носом машины и тем, куда она на самом деле едет
	float Slip = 0.f;
	if (Speed > 250.f)
	{
		const FVector V = Vel / Speed;
		Slip = FMath::RadiansToDegrees(FMath::Atan2(FVector::CrossProduct(Fwd, V).Z, FVector::DotProduct(Fwd, V)));
		Slip = FMath::Clamp(Slip, -40.f, 40.f);
	}
	CarDrift = FMath::FInterpTo(CarDrift, Slip, Dt, 8.f);

	// вращение колёс: путь / радиус. Знак «вперёд» — по проекции скорости на нос машины
	const float Along = FVector::DotProduct(Vel, Fwd);
	if (Wheels.Num() > 0)
	{
		WheelAngle = FMath::Fmod(WheelAngle + Along * Dt / Wheels[0].RadiusCm, 2.f * PI);
		for (const FXMTWheel& W : Wheels)
		{
			UStaticMeshComponent* WC = W.Comp.Get();
			if (!WC)
			{
				continue;
			}
			const FVector P = W.Base.TransformPosition(W.CenterLocal);
			const FVector A = W.Base.TransformVectorNoScale(W.AxisLocal).GetSafeNormal();
			const FQuat Q(A, -WheelAngle * WheelSpinSign);
			FTransform T = W.Base;
			T.SetRotation(Q * W.Base.GetRotation());
			T.SetLocation(P + Q.RotateVector(W.Base.GetLocation() - P));
			WC->SetRelativeTransform(T);
		}
	}
	const float SpeedK = FMath::Clamp(Speed / 900.f, 0.f, 1.f);
	// корпус: крен наружу поворота, лёгкая тряска от дороги, а нос чуть «заносит» дальше
	const float Roll = FMath::Clamp(-CarDrift * 0.22f, -7.f, 7.f);
	const float Pitch = FMath::Sin(CarTime * 30.f) * 0.6f * SpeedK;
	const float YawExtra = FMath::Clamp(-CarDrift * 0.35f, -12.f, 12.f);
	CarRoot->SetRelativeRotation(FRotator(Pitch, YawExtra, Roll));
	// наклонённый корпус приподнимаем, чтобы край не уходил в пол
	CarRoot->SetRelativeLocation(FVector(0.f, 0.f, FMath::Abs(FMath::Sin(FMath::DegreesToRadians(Roll))) * 70.f
		+ FMath::Abs(FMath::Sin(FMath::DegreesToRadians(Pitch))) * 120.f));

	const bool bFlying = Def().Car.Contains(TEXT("plane")) || Def().Car.Contains(TEXT("heli")) || Def().Car.Contains(TEXT("griffon"));
	const FVector Back = GetActorLocation() - Fwd * 150.f * Def().Size
		- FVector(0.f, 0.f, GetCapsuleComponent()->GetUnscaledCapsuleHalfHeight() - 15.f);
	DustTimer -= Dt;
	SkidSoundTimer -= Dt;
	EngineTimer -= Dt;
	if (!bFlying && FMath::Abs(Slip) > 12.f && DustTimer <= 0.f)
	{
		// дым из-под колёс в заносе
		DustTimer = 0.05f;
		AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, Back + FMath::VRand() * 25.f, FLinearColor(0.75f, 0.78f, 0.85f), 0.45f, 0.45f);
	}
	else if (Speed > 300.f && DustTimer <= 0.f)
	{
		DustTimer = 0.18f;
		AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, Back + FMath::VRand() * 15.f, FLinearColor(0.6f, 0.62f, 0.68f), 0.25f, 0.35f);
	}
	if (!bFlying && FMath::Abs(Slip) > 18.f && SkidSoundTimer <= 0.f)
	{
		SkidSoundTimer = 0.4f;
		XMTAssets::PlaySfx(this, TEXT("skid"), 0.35f, 0.08f);
	}
	if (Speed > 100.f && EngineTimer <= 0.f)
	{
		EngineTimer = 0.35f;
		XMTAssets::PlaySfx(this, TEXT("engine"), 0.25f, 0.05f);
	}
}

void AXMTHero::StartSuper()
{
	if (SuperMeter < 100.f || SuperTime >= 0.f)
	{
		return;
	}
	SetCar(false);
	SuperMeter = 0.f;
	SuperTime = 0.f;
	SuperHitOnce.Reset();
	SuperTarget = NearestEnemy(900.f);
	SuperDir = GetActorForwardVector().GetSafeNormal2D();
	InvulnTimer = 2.f;
	ActionLock = 1.2f;
	XMTAssets::PlaySfx(this, TEXT("super"), 1.f);
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Pillar, GetActorLocation(), Def().Primary, 1.6f, 0.6f);
	if (AXMTDirector* Dir = Director())
	{
		Dir->ShowSuperBanner(this);
	}

	switch (Def().Super)
	{
	case EXMTSuper::TerraTooth:
		PlayAnim(TEXT("punch2"), false, 0.6f);
		if (SuperTarget.IsValid())
		{
			SuperFx = AXMTFx::Spawn(GetWorld(), EXMTFxKind::Beam, GetActorLocation() + FVector(0, 0, 40.f),
				FLinearColor(0.2f, 1.f, 0.3f), 0.25f, 1.1f, SuperTarget->GetActorLocation());
		}
		break;
	case EXMTSuper::SpinDash:
		Jump();
		PlayAnim(TEXT("jump"), false, 1.2f);
		if (SuperTarget.IsValid())
		{
			SuperDir = (SuperTarget->GetActorLocation() - GetActorLocation()).GetSafeNormal2D();
		}
		break;
	case EXMTSuper::Tickle:
		PlayAnim(TEXT("cheer"), false, 1.5f);
		XMTAssets::PlaySfx(this, TEXT("tickle"), 1.f);
		break;
	case EXMTSuper::SpeedKick:
		PlayAnim(TEXT("kick"), false, 0.7f);
		break;
	default:
		PlayAnim(TEXT("cheer"), false, 1.3f);
		break;
	}
}

void AXMTHero::TickSuper(float Dt)
{
	if (SuperTime < 0.f)
	{
		return;
	}
	const float Prev = SuperTime;
	SuperTime += Dt;
	auto Crossed = [&](float T) { return Prev < T && SuperTime >= T; };
	const FLinearColor C = Def().Primary;
	AXMTFighter* Target = SuperTarget.Get();

	switch (Def().Super)
	{
	case EXMTSuper::TerraTooth:
		if (Target && Target->IsAlive())
		{
			if (SuperFx.IsValid())
			{
				SuperFx->SetBeamEnd(Target->GetActorLocation());
			}
			if (Crossed(0.15f))
			{
				HitFighter(Target, 0.f, 0.f, 900.f, false, 1.5f);
			}
			if (Crossed(0.9f))
			{
				HitFighter(Target, 70.f, 300.f, 200.f, true, 1.f);
				AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, Target->GetActorLocation(), FLinearColor(0.2f, 1.f, 0.3f), 2.2f, 0.5f);
			}
		}
		if (SuperTime > 1.2f) SuperTime = -1.f;
		break;

	case EXMTSuper::SpinDash:
		if (SuperTime > 0.2f && SuperTime < 0.85f)
		{
			LaunchCharacter(SuperDir * 1500.f + FVector(0, 0, 40.f), true, true);
			GetMesh()->AddLocalRotation(FRotator(0.f, 0.f, Dt * 1400.f));
			for (AXMTFighter* F : FindTargets(0.f, 140.f))
			{
				if (!SuperHitOnce.Contains(F))
				{
					SuperHitOnce.Add(F);
					HitFighter(F, 40.f, 1400.f, 500.f, true, 1.f);
				}
			}
			if (FMath::Fmod(SuperTime, 0.06f) < Dt)
			{
				AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, GetActorLocation(), C, 0.8f, 0.25f, FVector::ZeroVector, false);
			}
		}
		if (SuperTime >= 0.85f)
		{
			GetMesh()->SetRelativeRotation(FRotator(0.f, BaseYaw, 0.f));
			SuperTime = -1.f;
		}
		break;

	case EXMTSuper::Tickle:
		if (Crossed(0.1f) && Target)
		{
			// молнией за спину злодея
			const FVector Behind = Target->GetActorLocation() - (GetActorLocation() - Target->GetActorLocation()).GetSafeNormal2D() * 90.f;
			AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, GetActorLocation(), C, 1.f, 0.25f);
			SetActorLocation(FVector(Behind.X, Behind.Y, GetActorLocation().Z), false, nullptr, ETeleportType::TeleportPhysics);
			SetActorRotation(FRotator(0.f, (Target->GetActorLocation() - Behind).Rotation().Yaw, 0.f));
		}
		if (Crossed(0.3f))
		{
			for (TActorIterator<AXMTMonkey> It(GetWorld()); It; ++It)
			{
				if (It->IsAlive() && FVector::Dist2D(It->GetActorLocation(), GetActorLocation()) < 520.f)
				{
					It->StartLaughing(4.5f);
				}
			}
			AXMTFx::Spawn(GetWorld(), EXMTFxKind::Ring, GetActorLocation() - FVector(0, 0, 85.f), FLinearColor(1.f, 0.9f, 0.2f), 1.5f, 0.6f);
		}
		if (SuperTime > 0.8f) SuperTime = -1.f;
		break;

	case EXMTSuper::SpeedKick:
		if (Crossed(0.35f))
		{
			if (Target)
			{
				SetActorRotation(FRotator(0.f, (Target->GetActorLocation() - GetActorLocation()).Rotation().Yaw, 0.f));
				if (AXMTMonkey* Mk = Cast<AXMTMonkey>(Target))
				{
					Mk->MakeBowlingBall(this);
				}
				HitFighter(Target, 55.f, 2600.f, 350.f, true, 1.f);
			}
			AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, GetActorLocation() + GetActorForwardVector() * 80.f, C, 1.8f, 0.35f);
		}
		if (SuperTime > 0.7f) SuperTime = -1.f;
		break;

	default:
		if (Crossed(0.45f))
		{
			AXMTFx::Spawn(GetWorld(), EXMTFxKind::Ring, GetActorLocation() - FVector(0, 0, 85.f), C, 2.6f, 0.7f);
			AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, GetActorLocation(), C, 2.4f, 0.5f);
			for (TActorIterator<AXMTFighter> It(GetWorld()); It; ++It)
			{
				if (It->Team != Team && It->IsAlive() && FVector::Dist2D(It->GetActorLocation(), GetActorLocation()) < 650.f)
				{
					HitFighter(*It, 45.f, 900.f, 700.f, true, 1.f);
				}
			}
			if (AXMTDirector* Dir = Director())
			{
				Dir->Shake(16.f);
			}
		}
		if (SuperTime > 0.9f) SuperTime = -1.f;
		break;
	}
}

bool AXMTHero::ReceiveHit(const FXMTHit& Hit)
{
	if (bOut || SuperTime >= 0.f)
	{
		return false;
	}
	FXMTHit Scaled = Hit;
	if (const UXMTGameInstance* GI = UXMTGameInstance::Get(this))
	{
		Scaled.Damage *= GI->DamageTakenScale();
	}
	if (bCar)
	{
		SetCar(false);
	}
	const bool bHit = Super::ReceiveHit(Scaled);
	if (bHit)
	{
		XMTAssets::PlaySfx(this, TEXT("hurt"), 0.7f);
		AddSuper(2.f);
	}
	return bHit;
}

void AXMTHero::OnKilled(AActor* Killer)
{
	XMTAssets::PlaySfx(this, TEXT("ko"), 1.f);
	Lives -= 1;
	RespawnTimer = 2.5f;
	if (Lives <= 0)
	{
		bOut = true;
	}
}

void AXMTHero::Revive()
{
	HP = MaxHP;
	DownTimer = 0.f;
	StunTimer = 0.f;
	InvulnTimer = 2.5f;
	bOut = false;
	PlayAnim(TEXT("getup"), false, 1.2f);
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Pillar, GetActorLocation(), Def().Primary, 1.2f, 0.8f);
}

void AXMTHero::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	// сверху понемногу копится шкала суперудара
	if (IsAlive())
	{
		AddSuper(DeltaSeconds * 2.f);
	}

	if (!IsAlive())
	{
		if (!bOut && RespawnTimer > 0.f)
		{
			RespawnTimer -= DeltaSeconds;
			if (RespawnTimer <= 0.f)
			{
				Revive();
			}
		}
		return;
	}

	ComboWindow = FMath::Max(0.f, ComboWindow - DeltaSeconds);

	// удар засчитывается в середине движения
	if (PendingAttack >= 0 && AttackHitTime >= 0.f)
	{
		AttackHitTime -= DeltaSeconds;
		if (AttackHitTime < 0.f)
		{
			ResolveAttack();
		}
	}

	TickSuper(DeltaSeconds);
	TickFlip(DeltaSeconds);
	TickGun(DeltaSeconds);

	const bool bCanAct = !IsBusy() && SuperTime < 0.f;

	// движение: стик вверх — вглубь экрана (это -Y)
	if (!IsDown() && StunTimer <= 0.f && SuperTime < 0.f)
	{
		const float MoveScale = ActionLock > 0.f && !bCar ? 0.15f : 1.f;
		const FVector Dir(Pad.Move.X, -Pad.Move.Y, 0.f);
		if (!Dir.IsNearlyZero())
		{
			AddMovementInput(Dir.GetClampedToMaxSize(1.f), MoveScale);
		}
	}

	if (Pad.bSuper && SuperMeter >= 100.f && !IsDown() && SuperTime < 0.f)
	{
		StartSuper();
	}
	else if (Pad.bTransform && bCanAct)
	{
		SetCar(!bCar);
	}
	else if (Pad.bJump && bCanAct && !bCar && JumpCurrentCount < 2)
	{
		const bool bSecond = GetCharacterMovement()->IsFalling();
		if (bSecond)
		{
			// второй прыжок в воздухе: толчок вверх и сальто
			JumpCurrentCount = 2;
			LaunchCharacter(FVector(0.f, 0.f, GetCharacterMovement()->JumpZVelocity * 0.9f), false, true);
			XMTAssets::PlaySfx(this, TEXT("jump"), 0.6f, 0.2f);
			PlayAnimAny({ TEXT("airpose"), TEXT("jump") }, true, 1.2f);
			StartFlip();
		}
		else
		{
			Jump();
			XMTAssets::PlaySfx(this, TEXT("jump"), 0.5f);
			PlayAnim(TEXT("jump"), false, 0.9f);
		}
	}
	if (Pad.bShoot && bCanAct && !bCar)
	{
		Shoot();
	}
	if (Pad.bAttack)
	{
		bQueuedAttack = true;
	}
	if (bQueuedAttack && bCanAct)
	{
		bQueuedAttack = false;
		DoAttack();
	}
	else if (bQueuedAttack && ActionLock <= 0.f)
	{
		bQueuedAttack = false;
	}

	// машина сбивает злодеев на ходу
	if (bCar)
	{
		TickCar(DeltaSeconds);
		const float Speed = GetVelocity().Size2D();
		for (auto It = RamCooldown.CreateIterator(); It; ++It)
		{
			It.Value() -= DeltaSeconds;
			if (It.Value() <= 0.f || !It.Key().IsValid())
			{
				It.RemoveCurrent();
			}
		}
		if (Speed > 350.f)
		{
			for (AXMTFighter* F : FindTargets(80.f, 130.f))
			{
				if (!RamCooldown.Contains(F))
				{
					RamCooldown.Add(F, 0.6f);
					HitFighter(F, 12.f, 900.f, 350.f, true, 0.6f);
				}
			}
		}
	}

	if (SuperTime < 0.f)
	{
		UpdateLocomotion();
	}
	Pad.bAttack = Pad.bJump = Pad.bSuper = Pad.bTransform = Pad.bShoot = false;
}
