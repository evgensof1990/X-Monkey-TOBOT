#include "Game/XMTStage.h"
#include "Core/XMTTypes.h"
#include "XMonkeyTobot.h"

#include "Animation/AnimSequence.h"
#include "Camera/CameraComponent.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/PostProcessComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Components/SkyAtmosphereComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/CollisionProfile.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/StaticMesh.h"
#include "HAL/IConsoleManager.h"
#include "Materials/MaterialInstanceDynamic.h"

namespace
{
	/** Простые формы движка имеют размер 1 м (100 см); Plane — 1×1 м. */
	FVector M(const FVector& Meters) { return Meters; }

	FLinearColor Col(float R, float G, float B) { return FLinearColor(R, G, B, 1.f); }
}

AXMTStage::AXMTStage()
{
	PrimaryActorTick.bCanEverTick = true;
	Root = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	Root->SetMobility(EComponentMobility::Movable);
	RootComponent = Root;

	Camera = CreateDefaultSubobject<UCameraComponent>(TEXT("Camera"));
	Camera->SetupAttachment(Root);
	Camera->SetFieldOfView(40.f);
	Camera->bConstrainAspectRatio = false;
}

template <typename T>
T* AXMTStage::NewComp(USceneComponent* Parent)
{
	T* C = NewObject<T>(this);
	C->SetMobility(EComponentMobility::Movable);
	C->SetupAttachment(Parent ? Parent : Root.Get());
	AddInstanceComponent(C);
	return C;
}

UStaticMeshComponent* AXMTStage::AddMesh(EXMTShape Shape, const FVector& Loc, const FVector& ScaleMeters, UMaterialInterface* Mat,
	const FRotator& Rot, bool bCollide)
{
	UStaticMeshComponent* C = NewComp<UStaticMeshComponent>();
	C->SetStaticMesh(XMTAssets::Shape(Shape));
	C->SetRelativeTransform(FTransform(Rot, Loc, M(ScaleMeters)));
	C->SetMaterial(0, Mat);
	if (bCollide)
	{
		C->SetCollisionProfileName(UCollisionProfile::BlockAll_ProfileName);
	}
	else
	{
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	C->RegisterComponent();
	return C;
}

UInstancedStaticMeshComponent* AXMTStage::AddInstanced(EXMTShape Shape, UMaterialInterface* Mat, bool bCollide)
{
	UInstancedStaticMeshComponent* C = NewComp<UInstancedStaticMeshComponent>();
	C->SetStaticMesh(XMTAssets::Shape(Shape));
	C->SetMaterial(0, Mat);
	if (bCollide)
	{
		C->SetCollisionProfileName(UCollisionProfile::BlockAll_ProfileName);
	}
	else
	{
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	C->RegisterComponent();
	return C;
}

UPointLightComponent* AXMTStage::AddPointLight(const FVector& Loc, const FLinearColor& Color, float Candela, float Radius)
{
	UPointLightComponent* L = NewComp<UPointLightComponent>();
	L->SetRelativeLocation(Loc);
	L->SetIntensityUnits(ELightUnits::Candelas);
	L->SetIntensity(Candela);
	L->SetLightColor(Color);
	L->SetAttenuationRadius(Radius);
	L->SetSourceRadius(20.f);
	L->SetCastShadows(false);
	L->RegisterComponent();
	return L;
}

USpotLightComponent* AXMTStage::AddSpot(const FVector& Loc, const FVector& Target, const FLinearColor& Color, float Candela,
	float OuterAngle, float Radius, float Volumetric)
{
	USpotLightComponent* L = NewComp<USpotLightComponent>();
	L->SetRelativeLocation(Loc);
	L->SetRelativeRotation((Target - Loc).Rotation());
	L->SetIntensityUnits(ELightUnits::Candelas);
	L->SetIntensity(Candela);
	L->SetLightColor(Color);
	L->SetOuterConeAngle(OuterAngle);
	L->SetInnerConeAngle(OuterAngle * 0.55f);
	L->SetAttenuationRadius(Radius);
	L->SetSourceRadius(8.f);
	L->SetVolumetricScatteringIntensity(Volumetric);
	L->SetCastShadows(true);
	L->RegisterComponent();
	return L;
}


static TAutoConsoleVariable<float> CVarShowroomEV(
	TEXT("xmt.ShowroomEV"), 0.5f,
	TEXT("Постоянная экспозиция витрины в меню (EV100). Больше — темнее. Применяется сразу."));

void AXMTStage::Build(EXMTStageKind InKind, float InLength)
{
	Kind = InKind;
	if (Kind == EXMTStageKind::Showroom)
	{
		BuildShowroom();
	}
	else
	{
		BuildSpacePlatform(InLength);
	}
}

// ---------------------------------------------------------------- атмосфера и постобработка

void AXMTStage::BuildCommonPost(bool bSpace)
{
	Post = NewComp<UPostProcessComponent>();
	Post->bUnbound = true;
	FPostProcessSettings& S = Post->Settings;

	// Экспозиция: автоматическая, но в узком диапазоне, чтобы картинка не «плавала».
	// Витрина тёмная, и автоэкспозиция поднимала яркость до упора — белые роботы выжигались
	// в сплошное белое пятно. Там экспозиция постоянная (xmt.ShowroomEV), подобрана под свет прожекторов.
	const float ShowEV = CVarShowroomEV.GetValueOnGameThread();
	S.bOverride_AutoExposureMinBrightness = true;
	S.AutoExposureMinBrightness = bSpace ? 0.5f : ShowEV;
	S.bOverride_AutoExposureMaxBrightness = true;
	S.AutoExposureMaxBrightness = bSpace ? 6.0f : ShowEV;
	S.bOverride_AutoExposureBias = true;
	S.AutoExposureBias = bSpace ? 0.3f : 0.f;
	S.bOverride_AutoExposureSpeedUp = true;
	S.AutoExposureSpeedUp = 2.f;
	S.bOverride_AutoExposureSpeedDown = true;
	S.AutoExposureSpeedDown = 1.f;

	// Кинематографичный вид: мягкое свечение, виньетка, лёгкое зерно, чуть приглушённые цвета.
	S.bOverride_BloomIntensity = true;
	S.BloomIntensity = bSpace ? 0.9f : 0.3f;
	S.bOverride_BloomThreshold = true;
	S.BloomThreshold = 1.2f;
	S.bOverride_VignetteIntensity = true;
	S.VignetteIntensity = 0.55f;
	S.bOverride_FilmGrainIntensity = true;
	S.FilmGrainIntensity = bSpace ? 0.12f : 0.04f;
	S.bOverride_SceneFringeIntensity = true;
	S.SceneFringeIntensity = bSpace ? 0.35f : 0.1f;
	S.bOverride_ColorSaturation = true;
	S.ColorSaturation = FVector4(0.92f, 0.92f, 0.95f, 1.f);
	S.bOverride_ColorContrast = true;
	S.ColorContrast = FVector4(1.08f, 1.08f, 1.08f, 1.f);
	S.bOverride_ColorGain = true;
	S.ColorGain = bSpace ? FVector4(1.0f, 1.0f, 1.03f, 1.f) : FVector4(1.02f, 1.0f, 0.98f, 1.f);
	S.bOverride_ColorOffsetShadows = true;
	S.ColorOffsetShadows = FVector4(-0.004f, 0.f, 0.012f, 0.f); // тени уходят в холодный тон
	S.bOverride_LensFlareIntensity = true;
	S.LensFlareIntensity = bSpace ? 0.25f : 0.f;
	S.bOverride_MotionBlurAmount = true;
	S.MotionBlurAmount = 0.25f;
	Post->RegisterComponent();
}

void AXMTStage::BuildStars(float Radius, int32 Count)
{
	FRandomStream R(1337);
	UInstancedStaticMeshComponent* Bright = AddInstanced(EXMTShape::Sphere, XMTAssets::Glow(this, Col(0.85f, 0.9f, 1.f), 40.f));
	UInstancedStaticMeshComponent* Dim = AddInstanced(EXMTShape::Sphere, XMTAssets::Glow(this, Col(1.f, 0.85f, 0.7f), 12.f));
	Bright->SetCastShadow(false);
	Dim->SetCastShadow(false);
	for (int32 i = 0; i < Count; ++i)
	{
		FVector Dir = R.GetUnitVector();
		if (Dir.Y > 0.2f)
		{
			Dir.Y = -Dir.Y; // звёзды в основном за сценой, куда смотрит камера
		}
		const float S = R.FRandRange(0.6f, 2.4f) * Radius / 60000.f;
		const FTransform T(FRotator::ZeroRotator, Dir * Radius, FVector(S));
		(i % 5 == 0 ? Bright : Dim)->AddInstance(T);
	}
}

void AXMTStage::BuildPlanet(const FVector& Center, float RadiusM, const FLinearColor& Color, const FLinearColor& Rim)
{
	PlanetPivot = NewComp<USceneComponent>();
	PlanetPivot->SetRelativeLocation(Center);
	PlanetPivot->RegisterComponent();

	auto AddTo = [this](USceneComponent* Parent, const FVector& Scale, UMaterialInterface* Mat)
	{
		UStaticMeshComponent* C = NewComp<UStaticMeshComponent>(Parent);
		C->SetStaticMesh(XMTAssets::Shape(EXMTShape::Sphere));
		C->SetRelativeScale3D(Scale);
		C->SetMaterial(0, Mat);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetCastShadow(false);
		C->RegisterComponent();
		return C;
	};
	// сама планета, облачный слой и тонкая светящаяся атмосфера по краю
	AddTo(PlanetPivot, FVector(RadiusM * 2.f), XMTAssets::Surface(this, Color, 0.f, 0.85f));
	AddTo(PlanetPivot, FVector(RadiusM * 2.03f), XMTAssets::Translucent(this, Col(0.9f, 0.95f, 1.f), 0.4f, 0.18f));
	AddTo(PlanetPivot, FVector(RadiusM * 2.12f), XMTAssets::Translucent(this, Rim, 1.6f, 0.07f));
}

// ---------------------------------------------------------------- витрина для меню

void AXMTStage::BuildShowroom()
{
	// Солнце не нужно: ангар освещают прожекторы. Небо — открытый космос за огромным окном.
	BuildCommonPost(false);

	USkyLightComponent* Sky = NewComp<USkyLightComponent>();
	// Без SkyAtmosphere захват в реальном времени даёт чёрное небо и красное предупреждение,
	// поэтому сцену снимаем один раз при появлении.
	Sky->bRealTimeCapture = false;
	Sky->SourceType = ESkyLightSourceType::SLS_CapturedScene;
	Sky->SetIntensity(0.35f);
	Sky->RegisterComponent();

	// Тумана в витрине нет: он давал молочную дымку на весь кадр.

	// Пол: тёмный полированный металл, в нём отражаются подиумы и неон.
	UMaterialInterface* Floor = XMTAssets::Surface(this, Col(0.02f, 0.022f, 0.026f), 0.85f, 0.18f);
	AddMesh(EXMTShape::Cube, FVector(0, 0, -50), FVector(80, 80, 1), Floor, FRotator::ZeroRotator, true);

	// Сетка швов в полу
	UInstancedStaticMeshComponent* Seams = AddInstanced(EXMTShape::Cube, XMTAssets::Surface(this, Col(0.005f, 0.005f, 0.006f), 0.5f, 0.6f));
	for (int32 i = -12; i <= 12; ++i)
	{
		Seams->AddInstance(FTransform(FRotator::ZeroRotator, FVector(i * 300.f, 0, 0.5f), FVector(0.03f, 80.f, 0.01f)));
		Seams->AddInstance(FTransform(FRotator::ZeroRotator, FVector(0, i * 300.f, 0.5f), FVector(80.f, 0.03f, 0.01f)));
	}

	// Стены ангара: рёбра-колонны с холодными неоновыми полосками
	UMaterialInterface* Wall = XMTAssets::Surface(this, Col(0.035f, 0.038f, 0.045f), 0.7f, 0.35f);
	UMaterialInterface* Neon = XMTAssets::Glow(this, Col(0.25f, 0.6f, 1.f), 8.f);
	UMaterialInterface* Warm = XMTAssets::Glow(this, Col(1.f, 0.45f, 0.12f), 10.f);
	for (int32 i = -5; i <= 5; ++i)
	{
		const float Y = i * 420.f;
		AddMesh(EXMTShape::Cube, FVector(-1600, Y, 700), FVector(1.2f, 0.6f, 15.f), Wall);
		AddMesh(EXMTShape::Cube, FVector(-1535, Y, 700), FVector(0.05f, 0.08f, 12.f), (i % 3 == 0) ? Warm : Neon);
	}
	// Задняя стена с гигантским окном в космос (рама и перекладины)
	AddMesh(EXMTShape::Cube, FVector(-1700, 0, 1350), FVector(2.f, 50.f, 3.f), Wall);
	AddMesh(EXMTShape::Cube, FVector(-1700, 0, -40), FVector(2.f, 50.f, 0.8f), Wall);
	for (int32 i = -3; i <= 3; ++i)
	{
		AddMesh(EXMTShape::Cube, FVector(-1700, i * 700.f, 650), FVector(1.5f, 0.4f, 12.f), Wall);
	}
	AddMesh(EXMTShape::Cube, FVector(-1640, 0, 18), FVector(0.06f, 46.f, 0.06f), Neon);

	BuildStars(60000.f, 1800);
	BuildPlanet(FVector(-60000, 18000, -9000), 220.f, Col(0.05f, 0.11f, 0.22f), Col(0.25f, 0.55f, 1.f));

	// Подиумы для героев: игрок 1 по центру, игрок 2 правее
	const FVector PedLoc[2] = { FVector(0, 0, 0), FVector(-140, 330, 0) };
	UMaterialInterface* PedMat = XMTAssets::Surface(this, Col(0.06f, 0.065f, 0.075f), 0.9f, 0.22f);
	UMaterialInterface* PedEdge = XMTAssets::Surface(this, Col(0.3f, 0.32f, 0.35f), 1.f, 0.12f);
	for (int32 S = 0; S < 2; ++S)
	{
		USceneComponent* P = NewComp<USceneComponent>();
		P->SetRelativeLocation(PedLoc[S]);
		P->RegisterComponent();
		Pedestals.Add(P);

		auto AddToPed = [this, P](EXMTShape Shape, const FVector& Loc, const FVector& Scale, UMaterialInterface* Mat)
		{
			UStaticMeshComponent* C = NewComp<UStaticMeshComponent>(P);
			C->SetStaticMesh(XMTAssets::Shape(Shape));
			C->SetRelativeTransform(FTransform(FRotator::ZeroRotator, Loc, Scale));
			C->SetMaterial(0, Mat);
			C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			C->RegisterComponent();
			return C;
		};
		AddToPed(EXMTShape::Cylinder, FVector(0, 0, -30), FVector(3.6f, 3.6f, 0.6f), PedMat);
		AddToPed(EXMTShape::Cylinder, FVector(0, 0, -1), FVector(3.3f, 3.3f, 0.03f), PedEdge);
		UMaterialInstanceDynamic* Ring = XMTAssets::Glow(this, Col(0.3f, 0.6f, 1.f), 6.f);
		RingMats.Add(Ring);
		AddToPed(EXMTShape::Cylinder, FVector(0, 0, -6), FVector(3.75f, 3.75f, 0.04f), Ring);

		USkeletalMeshComponent* Hero = NewComp<USkeletalMeshComponent>(P);
		Hero->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Hero->RegisterComponent();
		HeroMeshes.Add(Hero);

		UStaticMeshComponent* Fallback = AddToPed(EXMTShape::Cylinder, FVector(0, 0, 90), FVector(0.8f, 0.8f, 1.8f),
			XMTAssets::Surface(this, Col(0.5f, 0.5f, 0.5f), 0.8f, 0.3f));
		Fallback->SetVisibility(false);
		FallbackBodies.Add(Fallback);

		ShownHero.Add(-1);
		CheerTimer.Add(0.f);
		PoseFit.Add(0);
		HeroFeet.AddDefaulted();

		// контровой свет цвета героя — сзади сверху
		USpotLightComponent* Rim = AddSpot(PedLoc[S] + FVector(-380, S == 0 ? -160 : 200, 520), PedLoc[S] + FVector(0, 0, 100),
			Col(0.3f, 0.6f, 1.f), 1500.f, 32.f, 1600.f, 0.f);
		RimLights.Add(Rim);
	}

	// Ключевой тёплый свет спереди-слева и холодный заполняющий справа: классическая трёхточечная схема
	AddSpot(FVector(520, -420, 460), FVector(0, 0, 110), Col(1.f, 0.86f, 0.72f), 1500.f, 28.f, 2000.f, 0.f);
	AddSpot(FVector(480, 560, 260), FVector(0, 0, 100), Col(0.55f, 0.7f, 1.f), 450.f, 40.f, 1800.f, 0.f);
	// пятна света сверху на полу ангара
	AddSpot(FVector(-300, -900, 1300), FVector(-200, -300, 0), Col(0.55f, 0.75f, 1.f), 1400.f, 14.f, 3000.f, 0.f);
	AddSpot(FVector(-500, 900, 1300), FVector(-300, 400, 0), Col(1.f, 0.6f, 0.3f), 900.f, 12.f, 3000.f, 0.f);

	// пылинки в лучах
	Dust = AddInstanced(EXMTShape::Sphere, XMTAssets::Glow(this, Col(1.f, 0.9f, 0.8f), 1.5f));
	Dust->SetCastShadow(false);
	FRandomStream R(7);
	for (int32 i = 0; i < 50; ++i)
	{
		const FVector P(R.FRandRange(-900, 500), R.FRandRange(-900, 900), R.FRandRange(0, 600));
		DustPos.Add(P);
		DustVel.Add(FVector(R.FRandRange(-4, 4), R.FRandRange(-4, 4), R.FRandRange(-2, 3)));
		Dust->AddInstance(FTransform(FRotator::ZeroRotator, P, FVector(0.012f)));
	}

	// Камера: малая глубина резкости, как у кинокамеры
	FPostProcessSettings& C = Camera->PostProcessSettings;
	C.bOverride_DepthOfFieldFstop = true;
	C.DepthOfFieldFstop = 2.0f;
	C.bOverride_DepthOfFieldSensorWidth = true;
	C.DepthOfFieldSensorWidth = 36.f;
	C.bOverride_DepthOfFieldFocalDistance = true;
	C.DepthOfFieldFocalDistance = 600.f;
	Camera->PostProcessBlendWeight = 1.f;

	SetShot(0);
	CamLoc = FVector(900, 120, 180);
	CamLook = FVector(0, 0, 110);
}

void AXMTStage::FitHero(int32 Slot)
{
	USkeletalMeshComponent* C = HeroMeshes[Slot];
	USkeletalMesh* Mesh = C->GetSkeletalMeshAsset();
	if (!Mesh)
	{
		return;
	}
	const FXMTHeroDef& D = XMT::Hero(ShownHero[Slot]);
	const FBoxSphereBounds B = Mesh->GetBounds();
	const float H = FMath::Max(B.BoxExtent.Z * 2.f, 1.f);
	const float Scale = 185.f * D.Size / H;
	C->SetRelativeScale3D(FVector(Scale));
	C->SetRelativeLocation(FVector(0, 0, -(B.Origin.Z - B.BoxExtent.Z) * Scale));
	float Yaw = 0.f;
	if (IConsoleVariable* Var = IConsoleManager::Get().FindConsoleVariable(TEXT("xmt.ModelYaw")))
	{
		Yaw = Var->GetFloat();
	}
	C->SetRelativeRotation(FRotator(0.f, Yaw, 0.f));
	C->bComponentUseFixedSkelBounds = false;
	// через пару кадров, когда движение встанет в позу, проверить настоящий рост
	PoseFit[Slot] = 3;
}

void AXMTStage::ShowHero(int32 Slot, int32 HeroIndex, bool bCheer)
{
	if (!HeroMeshes.IsValidIndex(Slot))
	{
		return;
	}
	USkeletalMeshComponent* C = HeroMeshes[Slot];
	const bool bChanged = ShownHero[Slot] != HeroIndex;
	ShownHero[Slot] = HeroIndex;
	Pedestals[Slot]->SetVisibility(HeroIndex >= 0, true);
	RimLights[Slot]->SetVisibility(HeroIndex >= 0);
	if (HeroIndex < 0)
	{
		return;
	}
	// SetVisibility(true, true) выше включает и запасную фигуру-цилиндр: она вставала белым столбом
	// перед героем. Показываем её только когда модели действительно нет.
	FallbackBodies[Slot]->SetVisibility(C->GetSkeletalMeshAsset() == nullptr && !bChanged);
	const FXMTHeroDef& D = XMT::Hero(HeroIndex);
	RingMats[Slot]->SetVectorParameterValue(TEXT("Color"), D.Primary);
	RingMats[Slot]->SetVectorParameterValue(TEXT("Emissive"), D.Primary * 6.f);
	RimLights[Slot]->SetLightColor(FMath::Lerp(D.Primary, FLinearColor::White, 0.25f));

	if (bChanged)
	{
		USkeletalMesh* Mesh = XMTAssets::SkeletalMesh(D.Rig);
		// материалы прошлого героя не должны переехать на нового
		C->EmptyOverrideMaterials();
		C->SetSkeletalMeshAsset(Mesh);
		XMTAssets::FixModelMaterials(C);
		C->SetVisibility(Mesh != nullptr);
		FallbackBodies[Slot]->SetVisibility(Mesh == nullptr);
		if (Mesh == nullptr)
		{
			if (UMaterialInstanceDynamic* MID = Cast<UMaterialInstanceDynamic>(FallbackBodies[Slot]->GetMaterial(0)))
			{
				MID->SetVectorParameterValue(TEXT("BaseColor"), D.Primary);
				MID->SetVectorParameterValue(TEXT("Color"), D.Primary);
			}
		}
		FitHero(Slot);
	}
	UAnimSequence* Anim = XMTAssets::Anim(D.Rig, bCheer ? TEXT("cheer") : TEXT("idle"));
	if (Anim)
	{
		C->PlayAnimation(Anim, !bCheer);
		CheerTimer[Slot] = bCheer ? Anim->GetPlayLength() : 0.f;
	}
}

void AXMTStage::SetShot(int32 Shot)
{
	CurrentShot = Shot;
}

// ---------------------------------------------------------------- уровень 1: космическая платформа

void AXMTStage::BuildSpacePlatform(float Length)
{
	BuildCommonPost(true);

	// Жёсткое солнце сбоку-сзади: длинные тени, яркие блики на металле
	Sun = NewComp<UDirectionalLightComponent>();
	Sun->SetRelativeRotation(FRotator(-28.f, -55.f, 0.f));
	Sun->SetIntensity(7.5f);
	Sun->SetLightColor(Col(1.f, 0.93f, 0.85f));
	Sun->SetAtmosphereSunLight(false);
	Sun->SetCastShadows(true);
	Sun->RegisterComponent();

	// Холодная подсветка от планеты: голубоватый свет неба (второе «солнце» спорило бы
	// с основным за туман и прозрачные материалы, Unreal на это ругается).
	USkyLightComponent* Sky = NewComp<USkyLightComponent>();
	Sky->bRealTimeCapture = false;
	Sky->SourceType = ESkyLightSourceType::SLS_CapturedScene;
	Sky->SetLightColor(Col(0.6f, 0.75f, 1.f));
	Sky->SetIntensity(0.9f);
	Sky->RegisterComponent();

	UExponentialHeightFogComponent* Fog = NewComp<UExponentialHeightFogComponent>();
	Fog->SetRelativeLocation(FVector(0, 0, -400));
	Fog->SetFogDensity(0.004f);
	Fog->SetFogHeightFalloff(0.2f);
	Fog->SetVolumetricFog(true);
	Fog->SetVolumetricFogScatteringDistribution(0.75f);
	Fog->RegisterComponent();

	BuildStars(70000.f, 2600);
	BuildPlanet(FVector(Length * 0.5f, -90000, -26000), 520.f, Col(0.06f, 0.16f, 0.32f), Col(0.3f, 0.65f, 1.f));

	const float X0 = -1200.f;
	const float X1 = Length + 1200.f;
	const float Mid = (X0 + X1) * 0.5f;
	const float Len = (X1 - X0) / 100.f;
	const float Width = (XMT::LaneFront - XMT::LaneBack) / 100.f + 3.f;
	const float YMid = (XMT::LaneFront + XMT::LaneBack) * 0.5f;

	UMaterialInterface* Deck = XMTAssets::Surface(this, Col(0.16f, 0.17f, 0.19f), 0.9f, 0.38f);
	UMaterialInterface* DeckDark = XMTAssets::Surface(this, Col(0.05f, 0.055f, 0.06f), 0.85f, 0.5f);
	UMaterialInterface* Steel = XMTAssets::Surface(this, Col(0.4f, 0.42f, 0.45f), 1.f, 0.25f);
	UMaterialInterface* Hazard = XMTAssets::Surface(this, Col(0.85f, 0.55f, 0.04f), 0.3f, 0.45f);
	UMaterialInterface* Black = XMTAssets::Surface(this, Col(0.02f, 0.02f, 0.02f), 0.3f, 0.5f);
	UMaterialInterface* Cyan = XMTAssets::Glow(this, Col(0.2f, 0.7f, 1.f), 12.f);
	UMaterialInterface* Orange = XMTAssets::Glow(this, Col(1.f, 0.4f, 0.08f), 14.f);
	UMaterialInterface* Red = XMTAssets::Glow(this, Col(1.f, 0.05f, 0.03f), 18.f);

	// Палуба (с коллизией) и тёмная нижняя часть
	AddMesh(EXMTShape::Cube, FVector(Mid, YMid, -50), FVector(Len, Width, 1.f), Deck, FRotator::ZeroRotator, true);
	AddMesh(EXMTShape::Cube, FVector(Mid, YMid, -250), FVector(Len - 2.f, Width - 3.f, 3.f), DeckDark);

	// Панели палубы и швы между ними
	UInstancedStaticMeshComponent* Seams = AddInstanced(EXMTShape::Cube, Black);
	UInstancedStaticMeshComponent* Plates = AddInstanced(EXMTShape::Cube, DeckDark);
	FRandomStream R(42);
	for (float X = X0; X <= X1; X += 250.f)
	{
		Seams->AddInstance(FTransform(FRotator::ZeroRotator, FVector(X, YMid, 0.6f), FVector(0.04f, Width, 0.012f)));
	}
	for (float Y = XMT::LaneBack - 100.f; Y <= XMT::LaneFront + 100.f; Y += 250.f)
	{
		Seams->AddInstance(FTransform(FRotator::ZeroRotator, FVector(Mid, Y, 0.6f), FVector(Len, 0.04f, 0.012f)));
	}
	for (int32 i = 0; i < 60; ++i)
	{
		const FVector P(R.FRandRange(X0, X1), R.FRandRange(XMT::LaneBack, XMT::LaneFront), 1.f);
		Plates->AddInstance(FTransform(FRotator::ZeroRotator, P, FVector(R.FRandRange(0.8f, 2.4f), R.FRandRange(0.6f, 1.8f), 0.02f)));
	}

	// Края: полосы «опасность», неоновая кромка и ограждение сзади
	const float YBack = XMT::LaneBack - 130.f;
	const float YFront = XMT::LaneFront + 130.f;
	UInstancedStaticMeshComponent* Stripes = AddInstanced(EXMTShape::Cube, Hazard);
	UInstancedStaticMeshComponent* StripesB = AddInstanced(EXMTShape::Cube, Black);
	int32 k = 0;
	for (float X = X0; X <= X1; X += 60.f, ++k)
	{
		(k % 2 ? Stripes : StripesB)->AddInstance(FTransform(FRotator(0, 0, 0), FVector(X, YFront - 25.f, 1.f), FVector(0.6f, 0.4f, 0.02f)));
		(k % 2 ? Stripes : StripesB)->AddInstance(FTransform(FRotator(0, 0, 0), FVector(X, YBack + 25.f, 1.f), FVector(0.6f, 0.4f, 0.02f)));
	}
	AddMesh(EXMTShape::Cube, FVector(Mid, YFront + 5.f, -12.f), FVector(Len, 0.06f, 0.06f), Cyan);
	AddMesh(EXMTShape::Cube, FVector(Mid, YBack - 5.f, -12.f), FVector(Len, 0.06f, 0.06f), Cyan);

	// Ограждение сзади: стойки + перила; передний край открыт, чтобы видеть бой
	UInstancedStaticMeshComponent* Posts = AddInstanced(EXMTShape::Cube, Steel);
	for (float X = X0; X <= X1; X += 300.f)
	{
		Posts->AddInstance(FTransform(FRotator::ZeroRotator, FVector(X, YBack - 20.f, 55.f), FVector(0.12f, 0.12f, 1.1f)));
	}
	AddMesh(EXMTShape::Cube, FVector(Mid, YBack - 20.f, 108.f), FVector(Len, 0.08f, 0.08f), Steel);
	AddMesh(EXMTShape::Cube, FVector(Mid, YBack - 20.f, 60.f), FVector(Len, 0.04f, 0.04f), Steel);
	// невидимые стенки, чтобы никто не упал
	UStaticMeshComponent* WallBack = AddMesh(EXMTShape::Cube, FVector(Mid, YBack - 20.f, 200.f), FVector(Len, 0.3f, 6.f), Black, FRotator::ZeroRotator, true);
	WallBack->SetVisibility(false);
	UStaticMeshComponent* WallFront = AddMesh(EXMTShape::Cube, FVector(Mid, YFront + 10.f, 200.f), FVector(Len, 0.3f, 6.f), Black, FRotator::ZeroRotator, true);
	WallFront->SetVisibility(false);

	// Задний план: башни станции, антенны с мигающими огнями, грузовые контейнеры
	UInstancedStaticMeshComponent* Towers = AddInstanced(EXMTShape::Cube, XMTAssets::Surface(this, Col(0.1f, 0.105f, 0.115f), 0.9f, 0.45f));
	UInstancedStaticMeshComponent* Windows = AddInstanced(EXMTShape::Cube, Cyan);
	UInstancedStaticMeshComponent* WarmWin = AddInstanced(EXMTShape::Cube, Orange);
	for (float X = X0; X <= X1; X += R.FRandRange(500.f, 900.f))
	{
		const float H = R.FRandRange(6.f, 22.f);
		const float W = R.FRandRange(2.5f, 5.f);
		const float Y = YBack - R.FRandRange(600.f, 1800.f);
		const float Z = H * 50.f - 300.f;
		Towers->AddInstance(FTransform(FRotator::ZeroRotator, FVector(X, Y, Z), FVector(W, W, H)));
		for (int32 j = 0; j < 6; ++j)
		{
			const float WZ = R.FRandRange(-300.f, Z + H * 50.f - 40.f);
			(j % 3 == 0 ? WarmWin : Windows)->AddInstance(FTransform(FRotator::ZeroRotator,
				FVector(X + R.FRandRange(-W, W) * 35.f, Y + W * 50.f + 2.f, WZ), FVector(R.FRandRange(0.3f, 1.2f), 0.02f, 0.06f)));
		}
		if (R.FRand() < 0.5f)
		{
			AddMesh(EXMTShape::Cylinder, FVector(X, Y, Z + H * 50.f + 250.f), FVector(0.08f, 0.08f, 5.f), Steel);
			AddMesh(EXMTShape::Sphere, FVector(X, Y, Z + H * 50.f + 500.f), FVector(0.25f), Red);
		}
	}

	UMaterialInterface* CrateMat = XMTAssets::Surface(this, Col(0.55f, 0.22f, 0.05f), 0.6f, 0.45f);
	UMaterialInterface* CrateMat2 = XMTAssets::Surface(this, Col(0.12f, 0.2f, 0.3f), 0.6f, 0.45f);
	for (float X = X0 + 400.f; X <= X1; X += R.FRandRange(900.f, 1500.f))
	{
		const bool bA = R.FRand() < 0.5f;
		AddMesh(EXMTShape::Cube, FVector(X, YBack - 60.f, 60.f), FVector(2.4f, 1.1f, 1.2f), bA ? CrateMat : CrateMat2, FRotator(0, R.FRandRange(-6, 6), 0), true);
		AddMesh(EXMTShape::Cube, FVector(X + 40.f, YBack - 60.f, 160.f), FVector(1.4f, 1.0f, 0.8f), bA ? CrateMat2 : CrateMat, FRotator(0, R.FRandRange(-10, 10), 0));
	}

	// Фермы под платформой, уходящие в пустоту
	UInstancedStaticMeshComponent* Truss = AddInstanced(EXMTShape::Cube, Steel);
	for (float X = X0; X <= X1; X += 400.f)
	{
		Truss->AddInstance(FTransform(FRotator(0, 0, 0), FVector(X, YMid, -700.f), FVector(0.3f, 0.3f, 9.f)));
		Truss->AddInstance(FTransform(FRotator(45, 0, 0), FVector(X + 200.f, YMid, -700.f), FVector(0.15f, 0.15f, 11.f)));
	}

	// Лампы-столбы вдоль заднего края: настоящие источники света с объёмными лучами
	UMaterialInterface* LampGlass = XMTAssets::Glow(this, Col(0.6f, 0.85f, 1.f), 20.f);
	for (float X = X0 + 300.f; X <= X1; X += 1200.f)
	{
		AddMesh(EXMTShape::Cylinder, FVector(X, YBack - 40.f, 220.f), FVector(0.12f, 0.12f, 4.4f), Steel);
		AddMesh(EXMTShape::Cube, FVector(X + 40.f, YBack - 40.f, 440.f), FVector(1.0f, 0.3f, 0.12f), Steel);
		AddMesh(EXMTShape::Cube, FVector(X + 60.f, YBack - 40.f, 432.f), FVector(0.7f, 0.2f, 0.03f), LampGlass);
		AddSpot(FVector(X + 60.f, YBack - 40.f, 425.f), FVector(X + 60.f, YBack + 250.f, 0.f), Col(0.6f, 0.82f, 1.f), 3500.f, 38.f, 1400.f, 2.f);
	}
}

// ---------------------------------------------------------------- анимация сцены

void AXMTStage::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	Time += DeltaSeconds;

	if (PlanetPivot)
	{
		PlanetPivot->AddLocalRotation(FRotator(0.f, DeltaSeconds * 0.4f, 0.f));
	}

	if (Kind != EXMTStageKind::Showroom)
	{
		return;
	}
	// экспозицию витрины можно подбирать прямо в игре: xmt.ShowroomEV применяется сразу
	if (Post)
	{
		const float EV = CVarShowroomEV.GetValueOnGameThread();
		if (Post->Settings.AutoExposureMinBrightness != EV || Post->Settings.AutoExposureMaxBrightness != EV)
		{
			Post->Settings.AutoExposureMinBrightness = EV;
			Post->Settings.AutoExposureMaxBrightness = EV;
		}
	}

	// Подиумы медленно покачиваются, герой «позирует» камере
	for (int32 S = 0; S < Pedestals.Num(); ++S)
	{
		const float Yaw = FMath::Sin(Time * 0.35f + S) * 22.f + (S == 1 ? -25.f : 0.f);
		Pedestals[S]->SetRelativeRotation(FRotator(0.f, Yaw, 0.f));
		if (PoseFit.IsValidIndex(S) && PoseFit[S] > 0 && --PoseFit[S] == 0 && ShownHero[S] >= 0)
		{
			FVector Off = HeroMeshes[S]->GetRelativeLocation();
			XMTAssets::RefitPosed(HeroMeshes[S], 185.f * XMT::Hero(ShownHero[S]).Size, 0.f, Off);
		}
		// ноги ровно на подиум: у некоторых моделей (Твинс) исходная поза ниже или выше стоп
		if (PoseFit.IsValidIndex(S) && PoseFit[S] == 0 && ShownHero[S] >= 0 && CheerTimer[S] <= 0.f)
		{
			float SoleZ = 0.f;
			if (XMTAssets::SoleWorldZ(HeroMeshes[S], HeroFeet[S], SoleZ))
			{
				FVector Rel = HeroMeshes[S]->GetRelativeLocation();
				const float Err = Pedestals[S]->GetComponentLocation().Z - SoleZ;
				Rel.Z += FMath::Clamp(Err, -60.f, 60.f) * FMath::Min(1.f, DeltaSeconds * 14.f);
				HeroMeshes[S]->SetRelativeLocation(Rel);
			}
		}
		if (CheerTimer[S] > 0.f)
		{
			CheerTimer[S] -= DeltaSeconds;
			if (CheerTimer[S] <= 0.f && ShownHero[S] >= 0)
			{
				ShowHero(S, ShownHero[S], false);
			}
		}
		if (RingMats.IsValidIndex(S) && ShownHero[S] >= 0)
		{
			const float Pulse = 5.f + FMath::Sin(Time * 2.2f + S) * 1.5f;
			RingMats[S]->SetScalarParameterValue(TEXT("Intensity"), Pulse);
		}
	}

	// Пылинки
	if (Dust)
	{
		for (int32 i = 0; i < DustPos.Num(); ++i)
		{
			DustPos[i] += DustVel[i] * DeltaSeconds;
			DustPos[i].Z += FMath::Sin(Time * 0.7f + i) * DeltaSeconds * 3.f;
			if (DustPos[i].Z > 650.f) DustPos[i].Z = 0.f;
			if (DustPos[i].Z < 0.f) DustPos[i].Z = 650.f;
			Dust->UpdateInstanceTransform(i, FTransform(FRotator::ZeroRotator, DustPos[i], FVector(0.012f)), false, i == DustPos.Num() - 1, true);
		}
	}

	// Кинокамера: у каждого экрана свой ракурс, переход плавный, плюс лёгкое «дыхание» руки оператора
	FVector TargetLoc, TargetLook;
	float TargetFov = 40.f;
	const bool bTwo = ShownHero.IsValidIndex(1) && ShownHero[1] >= 0;
	switch (CurrentShot)
	{
	case 0: // заставка: широкий план, медленный облёт
		TargetLoc = FVector(820.f, FMath::Sin(Time * 0.08f) * 380.f + 80.f, 170.f + FMath::Sin(Time * 0.11f) * 40.f);
		TargetLook = FVector(-200.f, 60.f, 160.f);
		TargetFov = 42.f;
		break;
	// Камера смотрит вдоль -X, поэтому правый край кадра — это -Y.
	// Герой стоит в Y=0; чтобы он оказался справа от меню, точка взгляда сдвинута в +Y.
	// Расстояние подобрано так, чтобы герой ростом ~2 м помещался в кадр целиком.
	case 1: // главное меню: герой справа в кадре, слева место под меню
		TargetLoc = FVector(820.f, 260.f, 165.f);
		TargetLook = FVector(0.f, 150.f, 100.f);
		TargetFov = 36.f;
		break;
	case 2: // выбор героя: герой целиком справа, при двух игроках — оба в кадре
		TargetLoc = bTwo ? FVector(900.f, 60.f, 165.f) : FVector(760.f, 230.f, 160.f);
		TargetLook = bTwo ? FVector(-60.f, 90.f, 100.f) : FVector(0.f, 130.f, 100.f);
		TargetFov = bTwo ? 40.f : 36.f;
		break;
	default: // настройки: камера уходит к окну в космос
		TargetLoc = FVector(250.f, 300.f, 260.f);
		TargetLook = FVector(-1700.f, -300.f, 500.f);
		TargetFov = 45.f;
		break;
	}
	const float A = 1.f - FMath::Exp(-DeltaSeconds * 1.6f);
	CamLoc = FMath::Lerp(CamLoc, TargetLoc, A);
	CamLook = FMath::Lerp(CamLook, TargetLook, A);
	CamFov = FMath::Lerp(CamFov, TargetFov, A);

	const FVector Breath(FMath::Sin(Time * 0.9f) * 3.f, FMath::Sin(Time * 0.63f) * 4.f, FMath::Sin(Time * 0.77f) * 2.f);
	const FVector Loc = CamLoc + Breath;
	Camera->SetRelativeLocation(Loc);
	Camera->SetRelativeRotation(FRotationMatrix::MakeFromX(CamLook - Loc).Rotator());
	Camera->SetFieldOfView(CamFov);
	Camera->PostProcessSettings.DepthOfFieldFocalDistance = FVector::Dist(Loc, CurrentShot == 3 ? CamLook : FVector(0.f, 0.f, 110.f));
}
