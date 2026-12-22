#include "Game/XMTMonkey.h"
#include "Game/XMTHero.h"
#include "Game/XMTDirector.h"
#include "Game/XMTFx.h"
#include "Core/XMTAssets.h"
#include "Core/XMTGameInstance.h"

#include "AIController.h"
#include "Components/CapsuleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"

AXMTMonkey::AXMTMonkey()
{
	Team = 1;
	AIControllerClass = AAIController::StaticClass();
	AutoPossessAI = EAutoPossessAI::PlacedInWorldOrSpawned;
}

FString AXMTMonkey::DisplayName() const
{
	switch (Kind)
	{
	case EXMTMonkeyKind::Boss: return TEXT("КОРОЛЬ МАРТЫШЕК");
	case EXMTMonkeyKind::Big:  return TEXT("Громила");
	default:                   return TEXT("Мартышка");
	}
}

void AXMTMonkey::Init(EXMTMonkeyKind InKind)
{
	Kind = InKind;
	Side = FMath::RandBool() ? 1.f : -1.f;
	ThinkTimer = FMath::FRandRange(0.2f, 0.8f);
	UCharacterMovementComponent* Move = GetCharacterMovement();
	switch (Kind)
	{
	case EXMTMonkeyKind::Small:
		MaxHP = 34.f;
		Damage = 6.f;
		Reach = 100.f;
		Move->MaxWalkSpeed = 380.f;
		SetupVisual(TEXT("monkeys/chimp"), 120.f, FLinearColor(0.35f, 0.2f, 0.1f));
		break;
	case EXMTMonkeyKind::Big:
		MaxHP = 90.f;
		Damage = 12.f;
		Reach = 130.f;
		KnockResist = 0.6f;
		Move->MaxWalkSpeed = 260.f;
		GetCapsuleComponent()->SetCapsuleSize(50.f, 100.f);
		SetupVisual(TEXT("monkeys/orangutan"), 200.f, FLinearColor(0.5f, 0.25f, 0.1f));
		break;
	case EXMTMonkeyKind::Boss:
		MaxHP = 650.f;
		Damage = 16.f;
		Reach = 170.f;
		KnockResist = 0.92f;
		Move->MaxWalkSpeed = 300.f;
		GetCapsuleComponent()->SetCapsuleSize(80.f, 150.f);
		SetupVisual(TEXT("monkeys/muscular"), 320.f, FLinearColor(0.3f, 0.15f, 0.08f));
		break;
	}
	if (const UXMTGameInstance* GI = UXMTGameInstance::Get(this))
	{
		MaxHP *= (GI->Difficulty == 0 ? 0.8f : (GI->Difficulty == 1 ? 1.f : 1.3f));
	}
	HP = MaxHP;
	PlayAnim(TEXT("idle"), true);
}

AXMTHero* AXMTMonkey::PickTarget() const
{
	AXMTHero* Best = nullptr;
	float BestD = TNumericLimits<float>::Max();
	for (TActorIterator<AXMTHero> It(GetWorld()); It; ++It)
	{
		if (!It->IsAlive() || It->IsOut())
		{
			continue;
		}
		const float D = FVector::Dist2D(It->GetActorLocation(), GetActorLocation());
		if (D < BestD)
		{
			BestD = D;
			Best = *It;
		}
	}
	return Best;
}

void AXMTMonkey::StartLaughing(float Seconds)
{
	if (Kind == EXMTMonkeyKind::Boss)
	{
		Seconds *= 0.4f;
	}
	LaughTimer = Seconds;
	StunTimer = Seconds;
	PlayAnim(TEXT("cheer"), true, 1.8f);
}

void AXMTMonkey::MakeBowlingBall(AActor* Kicker)
{
	BowlingTimer = 1.2f;
	BowlingKicker = Kicker;
}

bool AXMTMonkey::ReceiveHit(const FXMTHit& Hit)
{
	FXMTHit H = Hit;
	if (LaughTimer > 0.f)
	{
		H.Damage *= 1.5f; // смеющегося бить легче
	}
	if (Kind == EXMTMonkeyKind::Boss && !Hit.bKnockDown)
	{
		H.Stun *= 0.3f;
	}
	if (Kind == EXMTMonkeyKind::Boss)
	{
		// босс — долгий бой: один удар, даже супер, снимает не больше 6% здоровья
		H.Damage = FMath::Min(H.Damage, MaxHP * 0.06f);
	}
	const bool bHit = Super::ReceiveHit(H);
	if (bHit && State == EState::WindUp && Kind != EXMTMonkeyKind::Boss)
	{
		State = EState::Recover; // удар сбивает замах
		StateTimer = 0.4f;
	}
	if (bHit && Kind == EXMTMonkeyKind::Boss && IsAlive())
	{
		const float Frac = HP / MaxHP;
		AXMTDirector* Dir = Director();
		if (Dir && !bSummon66 && Frac < 0.66f)
		{
			bSummon66 = true;
			Dir->SummonMinions(GetActorLocation(), 3);
		}
		if (Dir && !bSummon33 && Frac < 0.33f)
		{
			bSummon33 = true;
			Dir->SummonMinions(GetActorLocation(), 4);
		}
	}
	return bHit;
}

void AXMTMonkey::OnKilled(AActor* Killer)
{
	bHoldsToken = false;
	XMTAssets::PlaySfx(this, Kind == EXMTMonkeyKind::Boss ? TEXT("roar") : TEXT("monkey"), 0.9f);
	if (AXMTHero* H = Cast<AXMTHero>(Killer))
	{
		H->AddSuper(Kind == EXMTMonkeyKind::Small ? 8.f : 15.f);
	}
	if (AXMTDirector* Dir = Director())
	{
		Dir->OnMonkeyKilled(this);
	}
	GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	GetCharacterMovement()->DisableMovement();
	DeadTimer = Kind == EXMTMonkeyKind::Boss ? 6.f : 2.2f;
}

void AXMTMonkey::Strike()
{
	XMTAssets::PlaySfx(this, TEXT("punch2"), 0.6f, 0.2f);
	for (AXMTFighter* F : FindTargets(Reach * 0.6f, Reach * 0.55f))
	{
		FXMTHit Hit;
		Hit.Damage = Damage;
		Hit.Dir = GetActorForwardVector();
		Hit.Knock = Kind == EXMTMonkeyKind::Small ? 250.f : 600.f;
		Hit.Lift = Kind == EXMTMonkeyKind::Small ? 0.f : 300.f;
		Hit.bKnockDown = Kind != EXMTMonkeyKind::Small;
		Hit.Stun = 0.45f;
		Hit.Source = this;
		if (F->ReceiveHit(Hit))
		{
			AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, F->GetActorLocation() + FVector(0, 0, 40.f), FLinearColor(1.f, 0.35f, 0.1f), 0.6f, 0.18f);
			if (AXMTDirector* Dir = Director())
			{
				Dir->Shake(Kind == EXMTMonkeyKind::Small ? 3.f : 8.f);
			}
		}
	}
}

void AXMTMonkey::BossSlam()
{
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Ring, SlamPoint, FLinearColor(1.f, 0.5f, 0.15f), 1.6f, 0.5f);
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, SlamPoint + FVector(0, 0, 30.f), FLinearColor(1.f, 0.6f, 0.2f), 2.f, 0.35f);
	XMTAssets::PlaySfx(this, TEXT("boom"), 1.f);
	if (AXMTDirector* Dir = Director())
	{
		Dir->Shake(18.f);
	}
	for (TActorIterator<AXMTHero> It(GetWorld()); It; ++It)
	{
		const FVector D = It->GetActorLocation() - SlamPoint;
		const bool bAirborne = It->GetCharacterMovement()->IsFalling() && D.Z > 120.f;
		if (D.Size2D() < 260.f && !bAirborne)
		{
			FXMTHit Hit;
			Hit.Damage = Damage * 1.4f;
			Hit.Dir = D.GetSafeNormal2D();
			Hit.Knock = 700.f;
			Hit.Lift = 500.f;
			Hit.bKnockDown = true;
			Hit.Source = this;
			It->ReceiveHit(Hit);
		}
	}
}

void AXMTMonkey::TickBoss(float Dt, AXMTHero* Target)
{
	BossTimer -= Dt;
	const FVector ToT = Target->GetActorLocation() - GetActorLocation();

	switch (BossMove)
	{
	case 0: // ходит за героем, выбирает приём
		if (ToT.Size2D() > Reach)
		{
			AddMovementInput(ToT.GetSafeNormal2D(), 1.f);
		}
		if (BossTimer <= 0.f)
		{
			const float R = FMath::FRand();
			if (R < 0.45f)
			{
				// удар двумя кулаками по земле: сначала красный круг
				BossMove = 1;
				BossTimer = 1.0f;
				SlamPoint = Target->GetActorLocation() - FVector(0, 0, 88.f);
				Warning = AXMTFx::Spawn(GetWorld(), EXMTFxKind::Warning, SlamPoint + FVector(0, 0, 3.f), FLinearColor(1.f, 0.05f, 0.02f), 2.6f, 1.0f);
				PlayAnim(TEXT("cheer"), false, 1.f);
				XMTAssets::PlaySfx(this, TEXT("alarm"), 0.5f);
			}
			else if (R < 0.8f)
			{
				// разбег-таран
				BossMove = 2;
				BossTimer = 0.6f;
				ChargeDir = ToT.GetSafeNormal2D();
				SetActorRotation(FRotator(0.f, ChargeDir.Rotation().Yaw, 0.f));
				PlayAnim(TEXT("idle"), true, 2.f);
				XMTAssets::PlaySfx(this, TEXT("roar"), 0.8f);
			}
			else
			{
				// прыжок с ударной волной
				BossMove = 4;
				BossTimer = 1.0f;
				LaunchCharacter(FVector(ToT.GetSafeNormal2D() * FMath::Min(ToT.Size2D(), 600.f) * 1.1f) + FVector(0, 0, 1100.f), true, true);
				PlayAnim(TEXT("jump"), false, 0.8f);
			}
		}
		break;
	case 1: // замах перед ударом по земле
		if (BossTimer <= 0.f)
		{
			SetActorRotation(FRotator(0.f, (SlamPoint - GetActorLocation()).Rotation().Yaw, 0.f));
			PlayAnim(TEXT("punch2"), false, 1.2f);
			BossSlam();
			BossMove = 0;
			BossTimer = FMath::FRandRange(1.6f, 2.6f);
		}
		break;
	case 2: // подготовка к тарану
		if (BossTimer <= 0.f)
		{
			BossMove = 3;
			BossTimer = 1.1f;
			PlayAnim(TEXT("run"), true, 1.6f);
		}
		break;
	case 3: // таран
		GetCharacterMovement()->MaxWalkSpeed = 900.f;
		AddMovementInput(ChargeDir, 1.f);
		for (AXMTFighter* F : FindTargets(60.f, 130.f))
		{
			FXMTHit Hit;
			Hit.Damage = Damage;
			Hit.Dir = ChargeDir;
			Hit.Knock = 1000.f;
			Hit.Lift = 400.f;
			Hit.bKnockDown = true;
			Hit.Source = this;
			F->ReceiveHit(Hit);
		}
		if (BossTimer <= 0.f)
		{
			GetCharacterMovement()->MaxWalkSpeed = 300.f;
			BossMove = 0;
			BossTimer = FMath::FRandRange(1.5f, 2.5f);
		}
		break;
	case 4: // приземление после прыжка
		if (!GetCharacterMovement()->IsFalling() && BossTimer < 0.8f)
		{
			SlamPoint = GetActorLocation() - FVector(0, 0, 148.f);
			BossSlam();
			BossMove = 0;
			BossTimer = FMath::FRandRange(1.5f, 2.5f);
		}
		break;
	}
	if (BossMove == 0 && ToT.Size2D() < Reach + 30.f && BossTimer > 0.6f && FMath::FRand() < Dt * 1.2f)
	{
		SetActorRotation(FRotator(0.f, ToT.Rotation().Yaw, 0.f));
		PlayAnimAny({ TEXT("hook"), TEXT("punch") }, false, 1.0f);
		StateTimer = 0.35f;
		State = EState::WindUp;
	}
	if (State == EState::WindUp)
	{
		StateTimer -= Dt;
		if (StateTimer <= 0.f)
		{
			Strike();
			State = EState::Approach;
		}
	}
}

void AXMTMonkey::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	if (!IsAlive())
	{
		DeadTimer -= DeltaSeconds;
		if (DeadTimer < 0.8f)
		{
			// уходит сквозь пол и исчезает
			AddActorWorldOffset(FVector(0, 0, -DeltaSeconds * 120.f));
		}
		if (DeadTimer <= 0.f)
		{
			Destroy();
		}
		return;
	}

	// Обезьяны не стоят одна в другой: если подошли вплотную, мягко расходятся в стороны
	if (BowlingTimer <= 0.f && !IsDown())
	{
		const float MyR = GetCapsuleComponent()->GetScaledCapsuleRadius();
		FVector Push = FVector::ZeroVector;
		for (TActorIterator<AXMTMonkey> It(GetWorld()); It; ++It)
		{
			if (*It == this || !It->IsAlive())
			{
				continue;
			}
			const FVector D = GetActorLocation() - It->GetActorLocation();
			const float MinDist = (MyR + It->GetCapsuleComponent()->GetScaledCapsuleRadius()) * 1.1f;
			const float Dist = D.Size2D();
			if (Dist < MinDist)
			{
				const FVector Dir = Dist > 1.f ? D.GetSafeNormal2D() : FVector(FMath::FRandRange(-1.f, 1.f), FMath::FRandRange(-1.f, 1.f), 0.f).GetSafeNormal();
				Push += Dir * (MinDist - Dist);
			}
		}
		if (!Push.IsNearlyZero())
		{
			AddActorWorldOffset(Push.GetClampedToMaxSize(300.f * DeltaSeconds), true);
		}
	}

	// летит после скоростного пинка и сбивает других
	if (BowlingTimer > 0.f)
	{
		BowlingTimer -= DeltaSeconds;
		for (TActorIterator<AXMTMonkey> It(GetWorld()); It; ++It)
		{
			if (*It != this && It->IsAlive() && FVector::Dist2D(It->GetActorLocation(), GetActorLocation()) < 120.f)
			{
				FXMTHit Hit;
				Hit.Damage = 25.f;
				Hit.Dir = GetVelocity().GetSafeNormal2D();
				Hit.Knock = 900.f;
				Hit.Lift = 400.f;
				Hit.bKnockDown = true;
				Hit.Source = BowlingKicker.Get();
				if (It->ReceiveHit(Hit))
				{
					AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, It->GetActorLocation(), FLinearColor(0.3f, 0.7f, 1.f), 0.9f, 0.25f);
				}
			}
		}
	}

	if (LaughTimer > 0.f)
	{
		LaughTimer -= DeltaSeconds;
		if (FMath::FRand() < DeltaSeconds * 4.f)
		{
			AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, GetActorLocation() + FVector(FMath::FRandRange(-30.f, 30.f), FMath::FRandRange(-30.f, 30.f), 110.f),
				FLinearColor(1.f, 0.9f, 0.2f), 0.18f, 0.4f, FVector::ZeroVector, false);
		}
		if (LaughTimer <= 0.f)
		{
			PlayAnim(TEXT("idle"), true);
		}
		return;
	}

	if (IsBusy())
	{
		UpdateLocomotion();
		return;
	}

	AXMTHero* Target = PickTarget();
	CurrentTarget = Target;
	if (!Target)
	{
		// героев не осталось — обезьяны пляшут
		PlayAnimAny({ TEXT("dance"), TEXT("cheer") }, true);
		return;
	}

	if (Kind == EXMTMonkeyKind::Boss)
	{
		TickBoss(DeltaSeconds, Target);
		if (BossMove == 0 && State != EState::WindUp)
		{
			UpdateLocomotion();
		}
		return;
	}

	AXMTDirector* Dir = Director();
	const FVector Me = GetActorLocation();
	const FVector T = Target->GetActorLocation();

	ThinkTimer -= DeltaSeconds;
	if (ThinkTimer <= 0.f)
	{
		ThinkTimer = FMath::FRandRange(0.4f, 1.0f);
		// заходим с той стороны, где мы уже есть, иногда меняем сторону
		Side = (Me.X < T.X) ? -1.f : 1.f;
		if (FMath::FRand() < 0.15f)
		{
			Side = -Side;
		}
		if (!bHoldsToken && Dir)
		{
			bHoldsToken = Dir->RequestAttackToken(this);
		}
	}

	switch (State)
	{
	case EState::Approach:
	{
		// без «жетона атаки» держимся на расстоянии и кружим — так дерутся по очереди
		const float Dist = bHoldsToken ? Reach * 0.8f : 320.f;
		const FVector Goal(T.X + Side * Dist, T.Y + (bHoldsToken ? 0.f : FMath::Sin(GetWorld()->GetTimeSeconds() + Side) * 120.f), Me.Z);
		const FVector ToGoal = Goal - Me;
		if (ToGoal.Size2D() > 25.f)
		{
			AddMovementInput(ToGoal.GetSafeNormal2D(), FMath::Clamp(ToGoal.Size2D() / 150.f, 0.3f, 1.f));
		}
		const FVector ToT = T - Me;
		if (bHoldsToken && ToT.Size2D() < Reach + 20.f && FMath::Abs(ToT.Y) < 60.f)
		{
			SetActorRotation(FRotator(0.f, ToT.Rotation().Yaw, 0.f));
			State = EState::WindUp;
			StateTimer = Kind == EXMTMonkeyKind::Small ? 0.38f : 0.6f;
			{
				// у обезьян разные удары: джеб, кросс, хук, царапанье; если новых движений нет — старые
				const float R = Kind == EXMTMonkeyKind::Small ? 1.1f : 0.8f;
				switch (FMath::RandRange(0, 3))
				{
				case 0: PlayAnimAny({ TEXT("jab"), TEXT("punch") }, false, R); break;
				case 1: PlayAnimAny({ TEXT("cross"), TEXT("punch2") }, false, R); break;
				case 2: PlayAnimAny({ TEXT("hook"), TEXT("punch") }, false, R); break;
				default: PlayAnimAny({ TEXT("scratch"), TEXT("punch2") }, false, R * 1.4f); break;
				}
			}
			Flash(FLinearColor(1.f, 0.2f, 0.05f), 2.f); // красная вспышка — сигнал «сейчас ударю»
		}
		UpdateLocomotion();
		break;
	}
	case EState::WindUp:
		StateTimer -= DeltaSeconds;
		if (StateTimer <= 0.f)
		{
			Strike();
			State = EState::Recover;
			StateTimer = Kind == EXMTMonkeyKind::Small ? 0.6f : 0.9f;
		}
		break;
	case EState::Recover:
		StateTimer -= DeltaSeconds;
		if (StateTimer <= 0.f)
		{
			State = EState::Retreat;
			StateTimer = FMath::FRandRange(0.5f, 1.1f);
			bHoldsToken = false;
		}
		break;
	case EState::Retreat:
	{
		StateTimer -= DeltaSeconds;
		const FVector Away = (Me - T).GetSafeNormal2D();
		AddMovementInput(Away, 0.6f);
		UpdateLocomotion();
		if (StateTimer <= 0.f)
		{
			State = EState::Approach;
		}
		break;
	}
	}
}
