#include "Game/XMTBolt.h"
#include "Game/XMTFighter.h"
#include "Game/XMTFx.h"
#include "Core/XMTAssets.h"

#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "EngineUtils.h"

AXMTBolt::AXMTBolt()
{
	PrimaryActorTick.bCanEverTick = true;
	Shape = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Shape"));
	RootComponent = Shape;
	Shape->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Shape->SetCastShadow(false);
	Light = CreateDefaultSubobject<UPointLightComponent>(TEXT("Light"));
	Light->SetupAttachment(Shape);
	Light->SetMobility(EComponentMobility::Movable);
	Light->SetCastShadows(false);
	Light->SetIntensityUnits(ELightUnits::Candelas);
	Light->SetAbsolute(false, false, true);
}

AXMTBolt* AXMTBolt::Fire(UWorld* World, AActor* Owner, const FVector& From, const FParams& InP)
{
	if (!World)
	{
		return nullptr;
	}
	FActorSpawnParameters SP;
	SP.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	const FVector Dir = InP.Dir.GetSafeNormal();
	AXMTBolt* B = World->SpawnActor<AXMTBolt>(AXMTBolt::StaticClass(), FTransform(Dir.Rotation(), From), SP);
	if (!B)
	{
		return nullptr;
	}
	B->P = InP;
	B->P.Dir = Dir;
	B->Shooter = Owner;
	B->Shape->SetStaticMesh(XMTAssets::Shape(EXMTShape::Sphere));
	B->Shape->SetMaterial(0, XMTAssets::Glow(B, InP.Color, 14.f));
	// вытянутый сгусток вдоль полёта (сфера движка — 100 см)
	B->SetActorScale3D(FVector(0.55f, 0.13f, 0.13f) * InP.Size);
	B->Light->SetLightColor(InP.Color);
	B->Light->SetIntensity(60.f * InP.Size);
	B->Light->SetAttenuationRadius(260.f * InP.Size);
	return B;
}

void AXMTBolt::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	const FVector From = GetActorLocation();
	const FVector To = From + P.Dir * P.Speed * Dt;
	SetActorLocation(To);

	// попадание: враг ближе Radius к отрезку полёта за этот кадр
	for (TActorIterator<AXMTFighter> It(GetWorld()); It; ++It)
	{
		AXMTFighter* F = *It;
		if (!F || F->Team == P.Team || !F->IsAlive() || AlreadyHit.Contains(F))
		{
			continue;
		}
		const FVector C = F->GetActorLocation() + FVector(0.f, 0.f, 20.f);
		const FVector Closest = FMath::ClosestPointOnSegment(C, From, To);
		const FVector D = C - Closest;
		// по высоте тело выше и ниже центра, поэтому вертикальный допуск больше
		if (FVector2D(D.X, D.Y).Size() < P.Radius + 30.f && FMath::Abs(D.Z) < 110.f)
		{
			if (P.Blast > 0.f)
			{
				SetActorLocation(Closest);
				Explode();
				return;
			}
			HitAt(F);
			if (!P.bPierce)
			{
				Destroy();
				return;
			}
		}
	}
	if (Age >= P.Life)
	{
		if (P.Blast > 0.f)
		{
			Explode();
			return;
		}
		Destroy();
	}
}

void AXMTBolt::HitAt(AXMTFighter* F)
{
	AlreadyHit.Add(F);
	FXMTHit H;
	H.Damage = P.Damage;
	H.Dir = P.Dir;
	H.Knock = 180.f + P.Damage * 12.f;
	H.Stun = 0.25f;
	H.Source = Shooter.Get();
	F->ReceiveHit(H);
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, F->GetActorLocation() + FVector(0.f, 0.f, 30.f), P.Color, 0.45f * P.Size, 0.15f);
	XMTAssets::PlaySfx(this, TEXT("hit"), 0.35f, 0.15f);
}

void AXMTBolt::Explode()
{
	const FVector C = GetActorLocation();
	for (TActorIterator<AXMTFighter> It(GetWorld()); It; ++It)
	{
		AXMTFighter* F = *It;
		if (!F || F->Team == P.Team || !F->IsAlive())
		{
			continue;
		}
		const FVector D = F->GetActorLocation() - C;
		if (FVector2D(D.X, D.Y).Size() < P.Blast && FMath::Abs(D.Z) < 200.f)
		{
			FXMTHit H;
			H.Damage = P.Damage;
			H.Dir = FVector(D.X, D.Y, 0.f).GetSafeNormal();
			H.Knock = 700.f;
			H.Lift = 300.f;
			H.bKnockDown = true;
			H.Stun = 0.5f;
			H.Source = Shooter.Get();
			F->ReceiveHit(H);
		}
	}
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Burst, C, P.Color, 1.6f, 0.35f);
	AXMTFx::Spawn(GetWorld(), EXMTFxKind::Ring, C - FVector(0.f, 0.f, 60.f), P.Color, P.Blast / 120.f, 0.4f);
	XMTAssets::PlaySfx(this, TEXT("boom"), 0.7f);
	Destroy();
}
