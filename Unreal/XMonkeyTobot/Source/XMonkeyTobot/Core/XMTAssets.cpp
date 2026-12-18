#include "Core/XMTAssets.h"
#include "Core/XMTGameInstance.h"
#include "XMonkeyTobot.h"

#include "AssetRegistry/AssetRegistryModule.h"
#include "AssetRegistry/IAssetRegistry.h"
#include "Animation/AnimSequence.h"
#include "Brushes/SlateColorBrush.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/StaticMesh.h"
#include "Kismet/GameplayStatics.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "Modules/ModuleManager.h"
#include "Sound/SoundBase.h"

namespace
{
	const TCHAR* ModelsRoot = TEXT("/Game/XMT/Models/");

	IAssetRegistry& Registry()
	{
		FAssetRegistryModule& Module = FModuleManager::LoadModuleChecked<FAssetRegistryModule>(TEXT("AssetRegistry"));
		IAssetRegistry& AR = Module.Get();
#if WITH_EDITOR
		static bool bScanned = false;
		if (!bScanned)
		{
			bScanned = true;
			TArray<FString> Paths;
			Paths.Add(TEXT("/Game/XMT"));
			AR.ScanPathsSynchronous(Paths, false);
		}
#endif
		return AR;
	}

	void Gather(const FString& Folder, UClass* Class, TArray<FAssetData>& Out)
	{
		FARFilter Filter;
		Filter.PackagePaths.Add(FName(*Folder));
		Filter.bRecursivePaths = true;
		Filter.ClassPaths.Add(Class->GetClassPathName());
		Filter.bRecursiveClasses = true;
		Registry().GetAssets(Filter, Out);
		Out.Sort([](const FAssetData& A, const FAssetData& B) { return A.AssetName.LexicalLess(B.AssetName); });
	}

	template <typename T>
	T* LoadPath(const TCHAR* Path)
	{
		return LoadObject<T>(nullptr, Path, nullptr, LOAD_NoWarn | LOAD_Quiet);
	}

	FString FontPath(const TCHAR* File)
	{
		return FPaths::ProjectContentDir() / TEXT("Fonts") / File;
	}
}

UStaticMesh* XMTAssets::Shape(EXMTShape InShape)
{
	switch (InShape)
	{
	case EXMTShape::Sphere:   return LoadPath<UStaticMesh>(TEXT("/Engine/BasicShapes/Sphere.Sphere"));
	case EXMTShape::Cylinder: return LoadPath<UStaticMesh>(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	case EXMTShape::Cone:     return LoadPath<UStaticMesh>(TEXT("/Engine/BasicShapes/Cone.Cone"));
	case EXMTShape::Plane:    return LoadPath<UStaticMesh>(TEXT("/Engine/BasicShapes/Plane.Plane"));
	default:                  return LoadPath<UStaticMesh>(TEXT("/Engine/BasicShapes/Cube.Cube"));
	}
}

static UMaterialInterface* FallbackMaterial()
{
	return LoadPath<UMaterialInterface>(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
}

UMaterialInterface* XMTAssets::SurfaceMaterial()
{
	UMaterialInterface* M = LoadPath<UMaterialInterface>(TEXT("/Game/XMT/Materials/M_XMT_Surface.M_XMT_Surface"));
	return M ? M : FallbackMaterial();
}

UMaterialInterface* XMTAssets::GlowMaterial()
{
	UMaterialInterface* M = LoadPath<UMaterialInterface>(TEXT("/Game/XMT/Materials/M_XMT_Glow.M_XMT_Glow"));
	return M ? M : SurfaceMaterial();
}

UMaterialInterface* XMTAssets::TranslucentMaterial()
{
	UMaterialInterface* M = LoadPath<UMaterialInterface>(TEXT("/Game/XMT/Materials/M_XMT_Translucent.M_XMT_Translucent"));
	return M ? M : GlowMaterial();
}

UMaterialInstanceDynamic* XMTAssets::Surface(UObject* Outer, const FLinearColor& Color, float Metallic, float Roughness, const FLinearColor& Emissive)
{
	UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(SurfaceMaterial(), Outer);
	M->SetVectorParameterValue(TEXT("BaseColor"), Color);
	M->SetVectorParameterValue(TEXT("Color"), Color); // запасной материал движка
	M->SetScalarParameterValue(TEXT("Metallic"), Metallic);
	M->SetScalarParameterValue(TEXT("Roughness"), Roughness);
	M->SetVectorParameterValue(TEXT("Emissive"), Emissive);
	return M;
}

UMaterialInstanceDynamic* XMTAssets::Glow(UObject* Outer, const FLinearColor& Color, float Intensity)
{
	UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(GlowMaterial(), Outer);
	M->SetVectorParameterValue(TEXT("Color"), Color);
	M->SetScalarParameterValue(TEXT("Intensity"), Intensity);
	// если материалы ещё не созданы — светимся через запасной Surface
	M->SetVectorParameterValue(TEXT("BaseColor"), FLinearColor::Black);
	M->SetVectorParameterValue(TEXT("Emissive"), Color * Intensity);
	return M;
}

UMaterialInstanceDynamic* XMTAssets::Translucent(UObject* Outer, const FLinearColor& Color, float Intensity, float Opacity)
{
	UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(TranslucentMaterial(), Outer);
	M->SetVectorParameterValue(TEXT("Color"), Color);
	M->SetScalarParameterValue(TEXT("Intensity"), Intensity);
	M->SetScalarParameterValue(TEXT("Opacity"), Opacity);
	M->SetVectorParameterValue(TEXT("Emissive"), Color * Intensity * Opacity);
	return M;
}

USkeletalMesh* XMTAssets::SkeletalMesh(const FString& Folder)
{
	TArray<FAssetData> Found;
	Gather(FString(ModelsRoot) + Folder, USkeletalMesh::StaticClass(), Found);
	for (const FAssetData& A : Found)
	{
		if (USkeletalMesh* M = Cast<USkeletalMesh>(A.GetAsset()))
		{
			return M;
		}
	}
	return nullptr;
}

UAnimSequence* XMTAssets::Anim(const FString& Folder, const FString& Name)
{
	TArray<FAssetData> Found;
	Gather(FString(ModelsRoot) + Folder, UAnimSequence::StaticClass(), Found);
	const FString Want = Name.ToLower();
	for (const FAssetData& A : Found)
	{
		const FString N = A.AssetName.ToString().ToLower();
		if (N == Want || N.EndsWith(TEXT("_") + Want) || N.EndsWith(TEXT("-") + Want) || N.EndsWith(TEXT(" ") + Want))
		{
			return Cast<UAnimSequence>(A.GetAsset());
		}
	}
	return nullptr;
}

TArray<UStaticMesh*> XMTAssets::StaticMeshes(const FString& Folder)
{
	TArray<UStaticMesh*> Out;
	TArray<FAssetData> Found;
	Gather(FString(ModelsRoot) + Folder, UStaticMesh::StaticClass(), Found);
	for (const FAssetData& A : Found)
	{
		if (UStaticMesh* M = Cast<UStaticMesh>(A.GetAsset()))
		{
			Out.Add(M);
		}
	}
	return Out;
}

USoundBase* XMTAssets::Music(const FString& Name)
{
	const FString Path = FString::Printf(TEXT("/Game/XMT/Audio/Music/%s.%s"), *Name, *Name);
	return LoadPath<USoundBase>(*Path);
}

USoundBase* XMTAssets::Sfx(const FString& Name)
{
	const FString Path = FString::Printf(TEXT("/Game/XMT/Audio/Sfx/%s.%s"), *Name, *Name);
	return LoadPath<USoundBase>(*Path);
}

void XMTAssets::PlaySfx(const UObject* WorldContext, const FString& Name, float Volume, float PitchJitter)
{
	if (!WorldContext)
	{
		return;
	}
	USoundBase* S = Sfx(Name);
	if (!S)
	{
		return;
	}
	float Master = 1.f;
	if (const UXMTGameInstance* GI = UXMTGameInstance::Get(WorldContext))
	{
		Master = GI->SfxVolume / 10.f;
	}
	if (Master <= 0.f)
	{
		return;
	}
	UGameplayStatics::PlaySound2D(WorldContext, S, Volume * Master, 1.f + FMath::FRandRange(-PitchJitter, PitchJitter));
}

FSlateFontInfo XMTAssets::TitleFont(float Size)
{
	return FSlateFontInfo(FontPath(TEXT("RussoOne-Regular.ttf")), Size);
}

FSlateFontInfo XMTAssets::HeadFont(float Size, int32 LetterSpacing)
{
	FSlateFontInfo F(FontPath(TEXT("Exo2.ttf")), Size);
	F.LetterSpacing = LetterSpacing;
	return F;
}

FSlateFontInfo XMTAssets::BodyFont(float Size, int32 LetterSpacing)
{
	FSlateFontInfo F(FPaths::EngineContentDir() / TEXT("Slate/Fonts/Roboto-Regular.ttf"), Size);
	F.LetterSpacing = LetterSpacing;
	return F;
}

FSlateFontInfo XMTAssets::BoldFont(float Size, int32 LetterSpacing)
{
	FSlateFontInfo F(FPaths::EngineContentDir() / TEXT("Slate/Fonts/Roboto-Bold.ttf"), Size);
	F.LetterSpacing = LetterSpacing;
	return F;
}

const FSlateBrush* XMTAssets::WhiteBrush()
{
	static FSlateColorBrush Brush(FLinearColor::White);
	return &Brush;
}

const FSlateBrush* XMTAssets::RoundBrush(float Radius)
{
	static TMap<int32, TSharedPtr<FSlateRoundedBoxBrush>> Cache;
	const int32 Key = FMath::RoundToInt(Radius);
	if (!Cache.Contains(Key))
	{
		Cache.Add(Key, MakeShared<FSlateRoundedBoxBrush>(FLinearColor::White, (float)Key));
	}
	return Cache[Key].Get();
}

const FSlateBrush* XMTAssets::OutlineBrush(float Radius)
{
	static TMap<int32, TSharedPtr<FSlateRoundedBoxBrush>> Cache;
	const int32 Key = FMath::RoundToInt(Radius);
	if (!Cache.Contains(Key))
	{
		Cache.Add(Key, MakeShared<FSlateRoundedBoxBrush>(FLinearColor::Transparent, (float)Key, FLinearColor::White, 1.5f));
	}
	return Cache[Key].Get();
}

FString XMTAssets::ReadContentText(const FString& Relative)
{
	FString Text;
	FFileHelper::LoadFileToString(Text, *(FPaths::ProjectContentDir() / Relative));
	return Text;
}
