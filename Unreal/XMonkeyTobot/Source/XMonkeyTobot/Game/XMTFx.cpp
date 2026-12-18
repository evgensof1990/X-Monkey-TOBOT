#include "Game/XMTFx.h"
#include "Core/XMTAssets.h"

#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"

AXMTFx::AXMTFx()
{
	PrimaryActorTick.bCanEverTick = true;
	Shape = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Shape"));
	Shape->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Shape->SetCastShadow(false);
	Shape->SetMobility(EComponentMobility::Movable);
	RootComponent = Shape;

	Light = CreateDefaultSubobject<UPointLightComponent>(TEXT("Light"));
	Light->SetupAttachment(Shape);
	Light->SetMobility(EComponentMobility::Movable);
	Light->SetCastShadows(false);
	Light->SetIntensityUnits(ELightUnits::Candelas);
	Light->SetIntensity(0.f);
	Light->SetAbsolute(false, false, true);
}

AXMTFx* AXMTFx::Spawn(UWorld* World, EXMTFxKind Kind, const FVector& Loc, const FLinearColor& Color, float Size, float Life,
	const FVector& BeamEnd, bool bLight)
{
	if (!World)
	{
		return nullptr;
	}
	FActorSpawnParameters P;
	P.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	AXMTFx* Fx = World->SpawnActor<AXMTFx>(AXMTFx::StaticClass(), FTransform(Loc), P);
	if (!Fx)
	{
		return nullptr;
	}
	Fx->Kind = Kind;
	Fx->Color = Color;
	Fx->Size = Size;
	Fx->Life = FMath::Max(Life, 0.05f);
	Fx->BeamStart = Loc;
	Fx->BeamEnd = BeamEnd;

	EXMTShape S = EXMTShape::Sphere;
	if (Kind == EXMTFxKind::Ring || Kind == EXMTFxKind::Warning || Kind == EXMTFxKind::Pillar || Kind == EXMTFxKind::Beam)
	{
		S = EXMTShape::Cylinder;
	}
	Fx->Shape->SetStaticMesh(XMTAssets::Shape(S));
	Fx->Mat = (Kind == EXMTFxKind::Warning)
		? XMTAssets::Translucent(Fx, Color, 2.5f, 0.45f)
		: XMTAssets::Glow(Fx, Color, 8.f);
	Fx->Shape->SetMaterial(0, Fx->Mat);

	if (bLight && Kind != EXMTFxKind::Warning)
	{
		Fx->LightPeak = 60.f * Size + 40.f;
		Fx->Light->SetLightColor(Color);
		Fx->Light->SetAttenuationRadius(400.f * Size + 200.f);
	}
	Fx->Apply(0.f);
	return Fx;
}

void AXMTFx::SetBeamEnd(const FVector& End)
{
	BeamEnd = End;
}

void AXMTFx::Apply(float T)
{
	const float Fade = 1.f - T;
	float Intensity = 8.f;
	switch (Kind)
	{
	case EXMTFxKind::Burst:
	{
		const float S = Size * (0.3f + 0.9f * FMath::Sqrt(T));
		SetActorScale3D(FVector(S));
		Intensity = 14.f * Fade * Fade;
		break;
	}
	case EXMTFxKind::Ring:
	{
		const float S = Size * (0.2f + 3.8f * FMath::Sqrt(T));
		SetActorScale3D(FVector(S, S, 0.03f));
		Intensity = 10.f * Fade;
		break;
	}
	case EXMTFxKind::Warning:
	{
		const float S = Size * FMath::Min(1.f, 0.35f + T * 1.6f);
		SetActorScale3D(FVector(S, S, 0.02f));
		const float Pulse = 0.35f + 0.25f * FMath::Abs(FMath::Sin(Age * 12.f));
		Mat->SetScalarParameterValue(TEXT("Opacity"), Pulse);
		Intensity = 2.5f;
		break;
	}
	case EXMTFxKind::Pillar:
	{
		const float W = Size * (1.f - 0.6f * T);
		SetActorScale3D(FVector(W, W, 18.f));
		Intensity = 9.f * Fade;
		break;
	}
	case EXMTFxKind::Beam:
	{
		const FVector D = BeamEnd - BeamStart;
		const float Len = D.Size();
		SetActorLocation(BeamStart + D * 0.5f);
		SetActorRotation(FRotationMatrix::MakeFromZ(D.GetSafeNormal()).Rotator());
		SetActorScale3D(FVector(Size * (0.6f + 0.4f * FMath::Sin(Age * 40.f)), Size, Len / 100.f));
		Intensity = 12.f * (T < 0.8f ? 1.f : Fade * 5.f);
		break;
	}
	}
	Mat->SetScalarParameterValue(TEXT("Intensity"), Intensity);
	Mat->SetVectorParameterValue(TEXT("Emissive"), Color * Intensity);
	if (LightPeak > 0.f)
	{
		Light->SetIntensity(LightPeak * Fade * Fade);
	}
}

void AXMTFx::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	Age += DeltaSeconds;
	const float T = FMath::Clamp(Age / Life, 0.f, 1.f);
	Apply(T);
	if (Age >= Life)
	{
		Destroy();
	}
}
