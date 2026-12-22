#include "Core/XMTAssets.h"
#include "Core/XMTGameInstance.h"
#include "XMonkeyTobot.h"

#include "AssetRegistry/AssetRegistryModule.h"
#include "AssetRegistry/IAssetRegistry.h"
#include "Animation/AnimSequence.h"
#include "AnimationRuntime.h"
#include "Brushes/SlateColorBrush.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Engine/Engine.h"
#include "Engine/SkeletalMesh.h"
#include "Components/SkeletalMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Kismet/GameplayStatics.h"
#include "Materials/Material.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Components/MeshComponent.h"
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

UAnimSequence* XMTAssets::Anim(const FString& Folder, const FString& Name, bool bReport)
{
	TArray<FAssetData> Found;
	Gather(FString(ModelsRoot) + Folder, UAnimSequence::StaticClass(), Found);
	const FString Want = Name.ToLower();
	FString Leaf = Folder.ToLower();
	int32 Slash = INDEX_NONE;
	if (Leaf.FindLastChar(TCHAR('/'), Slash))
	{
		Leaf = Leaf.Mid(Slash + 1);
	}

	// Unreal 5.9 склеивает имя модели и движения без разделителя: «chimpidle», «pi_warriorpunch2».
	// В других версиях бывает «idle» или «chimp_Anim_idle», поэтому проверяем все варианты.
	const FAssetData* Best = nullptr;
	int32 BestScore = 0;
	for (const FAssetData& A : Found)
	{
		const FString N = A.AssetName.ToString().ToLower();
		int32 Score = 0;
		if (N == Want || N == Leaf + Want)
		{
			Score = 4;
		}
		else
		{
			FString Flat = N;
			Flat.ReplaceCharInline(TCHAR('-'), TCHAR('_'));
			Flat.ReplaceCharInline(TCHAR('.'), TCHAR('_'));
			Flat.ReplaceCharInline(TCHAR('|'), TCHAR('_'));
			Flat.ReplaceCharInline(TCHAR(' '), TCHAR('_'));
			TArray<FString> Words;
			Flat.ParseIntoArray(Words, TEXT("_"), true);
			if (Words.Num() > 0 && Words.Last() == Want)
			{
				Score = 2;
			}
			else if (Words.Contains(Want))
			{
				Score = 1;
			}
			else if (N.EndsWith(Want) && !N.EndsWith(TEXT("2")))
			{
				Score = 1;
			}
		}
		if (Score > BestScore)
		{
			BestScore = Score;
			Best = &A;
		}
	}
	if (Best)
	{
		return Cast<UAnimSequence>(Best->GetAsset());
	}

	if (!bReport)
	{
		return nullptr;
	}
	// Подсказка на экране, чтобы по фото было видно, что именно не нашлось
	TArray<FString> Names;
	for (const FAssetData& A : Found)
	{
		Names.Add(A.AssetName.ToString());
		if (Names.Num() >= 6)
		{
			break;
		}
	}
	Report(FString::Printf(TEXT("Нет движения «%s» у %s. Найдено движений: %d (%s)"),
		*Name, *Folder, Found.Num(), *FString::Join(Names, TEXT(", "))));
	return nullptr;
}

bool XMTAssets::RefitPosed(USkeletalMeshComponent* C, float HeightCm, float GroundZ, FVector& InOutOffset)
{
	USkeletalMesh* Mesh = C ? C->GetSkeletalMeshAsset() : nullptr;
	if (!Mesh)
	{
		return false;
	}
	const TArray<FTransform>& CS = C->GetComponentSpaceTransforms();
	if (CS.Num() < 2)
	{
		return false;
	}
	FBox Bones(ForceInit);
	// пол ищем по костям стоп: корневая кость у некоторых ригов (Твинс) лежит ниже ног,
	// и модель, поставленная по ней, «парит» над полом
	float FootZ = TNumericLimits<float>::Max();
	int32 FootBone = INDEX_NONE;
	for (int32 i = 0; i < CS.Num(); ++i)
	{
		const FVector P = CS[i].GetLocation();
		Bones += P;
		const FString N = C->GetBoneName(i).ToString().ToLower();
		if ((N.Contains(TEXT("foot")) || N.Contains(TEXT("toe")) || N.Contains(TEXT("ankle"))) && P.Z < FootZ)
		{
			FootZ = P.Z;
			FootBone = i;
		}
	}
	const float BoneH = Bones.GetSize().Z;
	const float MeshH = FMath::Max(Mesh->GetBounds().BoxExtent.Z * 2.f, 0.001f);
	const float Ratio = BoneH / MeshH;
	UE_LOG(LogXMT, Display, TEXT("Рост модели %s: сетка %.2f, кости в позе %.2f (x%.2f)"), *Mesh->GetName(), MeshH, BoneH, Ratio);
	// у обычных моделей кости в позе занимают 70–100% роста сетки
	if (Ratio > 0.45f && Ratio < 1.4f)
	{
		return false;
	}
	if (BoneH < KINDA_SMALL_NUMBER)
	{
		return false;
	}
	// кости заканчиваются примерно у макушки, добавляем ~8% на голову
	const float Scale = HeightCm / (BoneH * 1.08f);
	C->SetRelativeScale3D(FVector(Scale));
	// Кость стопы стоит выше подошвы. Насколько — узнаём по исходной позе модели:
	// там низ сетки — это пол, а кость стопы на известной высоте над ним.
	float SoleDrop = BoneH * 0.03f;
	if (FootBone != INDEX_NONE)
	{
		const FTransform Ref = FAnimationRuntime::GetComponentSpaceTransformRefPose(Mesh->GetRefSkeleton(), FootBone);
		const float RefDrop = Ref.GetLocation().Z - Mesh->GetBounds().GetBox().Min.Z;
		UE_LOG(LogXMT, Display, TEXT("  стопа над подошвой в исходной позе: %.2f"), RefDrop);
		if (RefDrop > 0.f && RefDrop < BoneH * 0.25f)
		{
			SoleDrop = RefDrop;
		}
	}
	const float SoleZ = FootZ < TNumericLimits<float>::Max() ? FootZ - SoleDrop : Bones.Min.Z;
	UE_LOG(LogXMT, Display, TEXT("  низ костей %.2f, стопы %.2f"), Bones.Min.Z, SoleZ);
	InOutOffset.Z = GroundZ - SoleZ * Scale;
	C->SetRelativeLocation(InOutOffset);
	C->bComponentUseFixedSkelBounds = false;
	UE_LOG(LogXMT, Display, TEXT("Модель %s подогнана по костям (масштаб %.3f)"), *Mesh->GetName(), Scale);
	return true;
}

bool XMTAssets::FindFeet(USkeletalMeshComponent* C, FFeet& Out)
{
	Out.Bones.Reset();
	Out.Drop.Reset();
	USkeletalMesh* Mesh = C ? C->GetSkeletalMeshAsset() : nullptr;
	Out.Mesh = Mesh;
	if (!Mesh)
	{
		return false;
	}
	const FReferenceSkeleton& Ref = Mesh->GetRefSkeleton();
	const FBox MeshBox = Mesh->GetBounds().GetBox();
	const float MeshH = FMath::Max(MeshBox.GetSize().Z, 0.001f);
	for (int32 i = 0; i < Ref.GetNum(); ++i)
	{
		const FString N = Ref.GetBoneName(i).ToString().ToLower();
		if (!(N.Contains(TEXT("foot")) || N.Contains(TEXT("toe")) || N.Contains(TEXT("ankle"))))
		{
			continue;
		}
		const float Drop = FAnimationRuntime::GetComponentSpaceTransformRefPose(Ref, i).GetLocation().Z - MeshBox.Min.Z;
		// кость стопы в исходной позе — у самого пола; всё, что выше четверти роста, не стопа
		if (Drop >= -0.02f * MeshH && Drop < 0.25f * MeshH)
		{
			Out.Bones.Add(i);
			Out.Drop.Add(FMath::Max(Drop, 0.f));
		}
	}
	return Out.Bones.Num() > 0;
}

bool XMTAssets::SoleWorldZ(USkeletalMeshComponent* C, FFeet& Feet, float& OutZ)
{
	if (!C || !C->GetSkeletalMeshAsset())
	{
		return false;
	}
	if (Feet.Mesh.Get() != C->GetSkeletalMeshAsset())
	{
		FindFeet(C, Feet);
	}
	if (Feet.Bones.Num() == 0 || C->GetComponentSpaceTransforms().Num() == 0)
	{
		return false;
	}
	const float S = C->GetComponentScale().Z;
	float Best = TNumericLimits<float>::Max();
	for (int32 k = 0; k < Feet.Bones.Num(); ++k)
	{
		const float Z = C->GetBoneTransform(Feet.Bones[k]).GetLocation().Z - Feet.Drop[k] * S;
		Best = FMath::Min(Best, Z);
	}
	OutZ = Best;
	return Best < TNumericLimits<float>::Max();
}

void XMTAssets::FixModelMaterials(UMeshComponent* C)
{
	if (!C)
	{
		return;
	}
	// Материал держим от сборщика мусора: голый static-указатель после первой сборки мусора
	// указывал в пустоту, и игра падала при листании героев.
	static UMaterialInterface* LitParent = []()
	{
		UMaterialInterface* M = LoadObject<UMaterialInterface>(nullptr,
			TEXT("/InterchangeAssets/gltf/MaterialInstances/MI_Default_Opaque_DS.MI_Default_Opaque_DS"));
		if (M)
		{
			M->AddToRoot();
		}
		return M;
	}();
	if (!LitParent)
	{
		return;
	}
	for (int32 i = 0; i < C->GetNumMaterials(); ++i)
	{
		UMaterialInstance* Src = Cast<UMaterialInstance>(C->GetMaterial(i));
		if (!Src || Src->IsA<UMaterialInstanceDynamic>())
		{
			continue;
		}
		const UMaterial* Base = Src->GetMaterial();
		const FString BaseName = Base ? Base->GetName() : FString();
		const EBlendMode Blend = Src->GetBlendMode();
		// glTF-материалы «полупрозрачные» (alpha < 1, transmission) и «без освещения» (unlit)
		// в Unreal выглядят как стекло или выжженное пятно — заменяем на обычный непрозрачный
		const bool bReplace = Blend == BLEND_Translucent || Blend == BLEND_Additive || Blend == BLEND_Modulate
			|| BaseName.Contains(TEXT("Unlit")) || BaseName.Contains(TEXT("Transmission"));
		// Чисто-белая краска без текстуры (альбедо 0.9+, как у снега) под прожекторами
		// выжигается в белое пятно без деталей. Реальная белая краска — около 0.7.
		FLinearColor SrcColor(1.f, 1.f, 1.f, 1.f);
		bool SrcTex = false;  // своя текстура цвета у материала (а не заглушка родителя)
		for (const FVectorParameterValue& V : Src->VectorParameterValues)
		{
			if (V.ParameterInfo.Name == TEXT("BaseColorFactor"))
			{
				SrcColor = V.ParameterValue;
			}
		}
		for (const FTextureParameterValue& T : Src->TextureParameterValues)
		{
			SrcTex |= T.ParameterInfo.Name == TEXT("BaseColorTexture") && T.ParameterValue != nullptr;
		}
		const float MaxWhite = 0.68f;
		// GetMax() учитывает и альфу (=1), поэтому берём максимум только по R, G, B
		const float SrcMax = FMath::Max3(SrcColor.R, SrcColor.G, SrcColor.B);
		const bool bTooWhite = !SrcTex && SrcMax > MaxWhite;
		if (!bReplace && !bTooWhite)
		{
			continue;
		}
		UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(bReplace ? LitParent : Src, C);
		if (bReplace)
		{
			M->CopyParameterOverrides(Src);
		}
		FLinearColor BaseColor = SrcColor;
		BaseColor.A = 1.f;
		if (bTooWhite)
		{
			const float K = MaxWhite / FMath::Max(SrcMax, 0.01f);
			BaseColor.R *= K;
			BaseColor.G *= K;
			BaseColor.B *= K;
		}
		M->SetVectorParameterValue(TEXT("BaseColorFactor"), BaseColor);
		if (BaseName.Contains(TEXT("Unlit")))
		{
			// у unlit-моделей нет металла/шероховатости — делаем матовый пластик
			M->SetScalarParameterValue(TEXT("MetallicFactor"), 0.f);
			M->SetScalarParameterValue(TEXT("RoughnessFactor"), 0.7f);
		}
		C->SetMaterial(i, M);
		UE_LOG(LogXMT, Display, TEXT("Материал %s (%s): %s"), *Src->GetName(), *BaseName,
			bReplace ? TEXT("заменён на непрозрачный") : TEXT("белый приглушён"));
	}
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

namespace
{
	USoundBase* FindSound(const FString& Folder, const FString& Name)
	{
		const FString Path = FString::Printf(TEXT("%s/%s.%s"), *Folder, *Name, *Name);
		if (USoundBase* S = LoadPath<USoundBase>(*Path))
		{
			return S;
		}
		// Запасной поиск по всей папке звука: имя могло получиться с другим регистром или суффиксом
		TArray<FAssetData> Found;
		Gather(TEXT("/Game/XMT/Audio"), USoundBase::StaticClass(), Found);
		const FString Want = Name.ToLower();
		for (const FAssetData& A : Found)
		{
			const FString N = A.AssetName.ToString().ToLower();
			if (N == Want || N.StartsWith(Want + TEXT("_")))
			{
				return Cast<USoundBase>(A.GetAsset());
			}
		}
		XMTAssets::Report(FString::Printf(TEXT("Нет звука «%s». Всего звуков в /Game/XMT/Audio: %d"), *Name, Found.Num()));
		return nullptr;
	}
}

USoundBase* XMTAssets::Music(const FString& Name)
{
	return FindSound(TEXT("/Game/XMT/Audio/Music"), Name);
}

USoundBase* XMTAssets::Sfx(const FString& Name)
{
	static TMap<FString, TWeakObjectPtr<USoundBase>> Cache;
	static TSet<FString> Missing;
	if (const TWeakObjectPtr<USoundBase>* C = Cache.Find(Name))
	{
		if (C->IsValid())
		{
			return C->Get();
		}
	}
	if (Missing.Contains(Name))
	{
		return nullptr;
	}
	USoundBase* S = FindSound(TEXT("/Game/XMT/Audio/Sfx"), Name);
	if (S)
	{
		Cache.Add(Name, S);
	}
	else
	{
		Missing.Add(Name);
	}
	return S;
}

void XMTAssets::Report(const FString& Message)
{
	static TSet<FString> Shown;
	if (Shown.Contains(Message))
	{
		return;
	}
	Shown.Add(Message);
	UE_LOG(LogXMT, Warning, TEXT("%s"), *Message);
	if (GEngine && Shown.Num() <= 12)
	{
		GEngine->AddOnScreenDebugMessage(-1, 30.f, FColor(255, 170, 40), Message);
	}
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
