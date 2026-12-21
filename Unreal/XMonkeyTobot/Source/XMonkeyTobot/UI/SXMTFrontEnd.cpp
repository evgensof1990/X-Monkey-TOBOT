#include "UI/SXMTFrontEnd.h"
#include "UI/SXMTListMenu.h"
#include "UI/XMTUI.h"
#include "Core/XMTAssets.h"
#include "Core/XMTGameInstance.h"
#include "Core/XMTTypes.h"
#include "Game/XMTStage.h"

#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "Framework/Application/SlateApplication.h"
#include "Kismet/GameplayStatics.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SScrollBox.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

namespace
{
	const UObject* Ctx()
	{
		return (GEngine && GEngine->GameViewport) ? GEngine->GameViewport->GetWorld() : nullptr;
	}

	FSlateColor Faded(FLinearColor C, float A)
	{
		C.A *= A;
		return FSlateColor(C);
	}

	const TCHAR* DifficultyName(int32 D)
	{
		return D == 0 ? TEXT("ЛЁГКАЯ") : (D == 1 ? TEXT("НОРМАЛЬНАЯ") : TEXT("ТРУДНАЯ"));
	}

	const TCHAR* QualityName(int32 Q)
	{
		switch (Q)
		{
		case 0: return TEXT("НИЗКОЕ");
		case 1: return TEXT("СРЕДНЕЕ");
		case 2: return TEXT("ВЫСОКОЕ");
		case 3: return TEXT("ЭПИЧЕСКОЕ");
		default: return TEXT("КИНО");
		}
	}
}

void SXMTFrontEnd::Construct(const FArguments& InArgs)
{
	Stage = InArgs._Stage;
	GI = InArgs._GameInstance;
	TileAnim.Init(0.f, XMT::Heroes().Num());
	if (GI.IsValid())
	{
		Cursor[0] = FMath::Clamp(GI->HeroP1, 0, XMT::Heroes().Num() - 1);
	}
	Cursor[1] = (Cursor[0] + 1) % XMT::Heroes().Num();

	TWeakObjectPtr<UXMTGameInstance> G = GI;
	SXMTFrontEnd* Self = this;

	// ---------------- главное меню
	TArray<FXMTMenuItem> Main;
	Main.Add(FXMTMenuItem(TEXT("ИГРАТЬ"), TEXT("Выбор героя и бой на космической платформе. Второй игрок присоединяется кнопкой A на своём джойстике."),
		[Self]() { Self->GoTo(EPage::Select); }));
	{
		FXMTMenuItem Lv = FXMTMenuItem::Option(TEXT("УРОВЕНЬ"), TEXT("Сейчас в Unreal перенесён уровень 1. Остальные уровни появятся по мере переноса."),
			[G]() { return FString::Printf(TEXT("1  \u00B7  %s"), *XMT::LevelNames()[0].ToUpper()); },
			[](int32) {});
		Main.Add(Lv);
	}
	Main.Add(FXMTMenuItem(TEXT("НАСТРОЙКИ"), TEXT("Сложность, графика, звук и экран."), [Self]() { Self->GoTo(EPage::Settings); }));
	Main.Add(FXMTMenuItem(TEXT("АВТОРЫ"), TEXT("Кто сделал игру и авторы 3D-моделей."), [Self]() { Self->GoTo(EPage::Credits); }));
	Main.Add(FXMTMenuItem(TEXT("ВЫХОД"), TEXT("Выйти из игры."), [Self]()
	{
		if (const UObject* W = Ctx())
		{
			UKismetSystemLibrary::QuitGame(W, nullptr, EQuitPreference::Quit, false);
		}
	}));
	MainMenu = SNew(SXMTListMenu).Items(Main).Backdrop(false).OnBack([Self]() { Self->GoTo(EPage::Title); });

	// ---------------- настройки
	auto Save = [G]() { if (G.IsValid()) { G->SaveSettings(); } };
	auto Video = [G, Save]() { if (G.IsValid()) { G->ApplyVideo(); Save(); } };
	TArray<FXMTMenuItem> Set;
	Set.Add(FXMTMenuItem::Option(TEXT("СЛОЖНОСТЬ"), TEXT("Лёгкая: обезьяны бьют слабее и нападают по одной, у героев 5 жизней."),
		[G]() { return FString(DifficultyName(G.IsValid() ? G->Difficulty : 0)); },
		[G, Save](int32 D) { if (G.IsValid()) { G->Difficulty = (G->Difficulty + D + 3) % 3; Save(); } }));
	Set.Add(FXMTMenuItem::Option(TEXT("ГРАФИКА"), TEXT("Эпическое — полный Lumen, мягкие тени и объёмный свет. Если компьютер шумит или греется — выберите «Высокое»."),
		[G]() { return FString(QualityName(G.IsValid() ? G->Quality : 3)); },
		[G, Video](int32 D) { if (G.IsValid()) { G->Quality = FMath::Clamp(G->Quality + D, 0, 4); Video(); } }));
	Set.Add(FXMTMenuItem::Option(TEXT("ЧАСТОТА КАДРОВ"), TEXT("Ограничение кадров в секунду. 60 — плавно и компьютер меньше нагревается."),
		[G]() { const int32 F = G.IsValid() ? G->FpsLimit : 60; return F <= 0 ? FString(TEXT("БЕЗ ОГРАНИЧЕНИЯ")) : FString::Printf(TEXT("%d"), F); },
		[G, Video](int32 D)
		{
			if (!G.IsValid()) return;
			static const int32 Steps[] = { 30, 60, 120, 144, 0 };
			int32 Idx = 1;
			for (int32 i = 0; i < 5; ++i) { if (Steps[i] == G->FpsLimit) Idx = i; }
			Idx = FMath::Clamp(Idx + D, 0, 4);
			G->FpsLimit = Steps[Idx];
			Video();
		}));
	Set.Add(FXMTMenuItem::Option(TEXT("ВЕРТ. СИНХРОНИЗАЦИЯ"), TEXT("Убирает разрывы картинки."),
		[G]() { return FString((G.IsValid() && G->bVSync) ? TEXT("ВКЛ") : TEXT("ВЫКЛ")); },
		[G, Video](int32) { if (G.IsValid()) { G->bVSync = !G->bVSync; Video(); } }));
	Set.Add(FXMTMenuItem::Option(TEXT("ЭКРАН"), TEXT("Во весь экран или в окне (в редакторе не меняется)."),
		[G]() { return FString((G.IsValid() && G->bFullscreen) ? TEXT("ВО ВЕСЬ ЭКРАН") : TEXT("В ОКНЕ")); },
		[G, Video](int32) { if (G.IsValid()) { G->bFullscreen = !G->bFullscreen; Video(); } }));
	Set.Add(FXMTMenuItem::Option(TEXT("МУЗЫКА"), TEXT("Громкость музыки."),
		[G]() { const int32 V = G.IsValid() ? G->MusicVolume : 7; return FString::ChrN(V, TEXT('\u25AE')) + FString::ChrN(10 - V, TEXT('\u25AF')); },
		[G, Save](int32 D) { if (G.IsValid()) { G->MusicVolume = FMath::Clamp(G->MusicVolume + D, 0, 10); Save(); } }));
	Set.Add(FXMTMenuItem::Option(TEXT("ЗВУКИ"), TEXT("Громкость ударов и эффектов."),
		[G]() { const int32 V = G.IsValid() ? G->SfxVolume : 8; return FString::ChrN(V, TEXT('\u25AE')) + FString::ChrN(10 - V, TEXT('\u25AF')); },
		[G, Save](int32 D) { if (G.IsValid()) { G->SfxVolume = FMath::Clamp(G->SfxVolume + D, 0, 10); Save(); } }));
	Set.Add(FXMTMenuItem(TEXT("НАЗАД"), TEXT(""), [Self]() { Self->GoTo(EPage::Main); }));
	SettingsMenu = SNew(SXMTListMenu).Items(Set).Backdrop(false).OnBack([Self]() { Self->GoTo(EPage::Main); });

	auto Pa = [this](EPage P) { return PageAlpha(P); };

	ChildSlot
	[
		SNew(SOverlay)
		// затемнение слева под меню
		+ SOverlay::Slot()
		[
			SNew(SBorder).BorderImage(XMTAssets::WhiteBrush()).BorderBackgroundColor(FLinearColor::Transparent).Padding(0.f)
			.ColorAndOpacity_Lambda([Pa]() { return FLinearColor(1.f, 1.f, 1.f, FMath::Max3(Pa(EPage::Main), Pa(EPage::Settings), Pa(EPage::Credits))); })
			[
				XMTUI::SideShade(0.9f, 0.6f)
			]
		]
		+ SOverlay::Slot()
		[
			SNew(SBorder).BorderImage(XMTAssets::WhiteBrush()).BorderBackgroundColor(FLinearColor::Transparent).Padding(0.f)
			[
				XMTUI::BottomShade(0.75f)
			]
		]
		// логотип в углу (на всех страницах, кроме заставки)
		+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Top).Padding(FMargin(150.f, 90.f, 0.f, 0.f))
		[
			SNew(SVerticalBox)
			.RenderTransform_Lambda([Pa]() { return TOptional<FSlateRenderTransform>(FSlateRenderTransform(FVector2f(0.f, (Pa(EPage::Main) + Pa(EPage::Settings) + Pa(EPage::Credits) - 1.f) * 12.f))); })
			+ SVerticalBox::Slot().AutoHeight()
			[
				SNew(STextBlock).Font(XMTAssets::TitleFont(40)).Text(FText::FromString(TEXT("X-MONKEY")))
				.ColorAndOpacity_Lambda([Pa]() { return Faded(XMTUI::Text(), FMath::Max3(Pa(EPage::Main), Pa(EPage::Settings), Pa(EPage::Credits))); })
				// тень гаснет вместе с надписью, иначе на экране выбора героя остаётся тёмный «X-MONKEY»
				.ShadowOffset(FVector2D(0.f, 3.f))
				.ShadowColorAndOpacity_Lambda([Pa]() { return FLinearColor(0.f, 0.f, 0.f, 0.6f * FMath::Max3(Pa(EPage::Main), Pa(EPage::Settings), Pa(EPage::Credits))); })
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(3.f, -6.f, 0.f, 0.f)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(17, 1100)).Text(FText::FromString(TEXT("&  TOBOT")))
				.ColorAndOpacity_Lambda([Pa]() { return Faded(XMTUI::Accent(), FMath::Max3(Pa(EPage::Main), Pa(EPage::Settings), Pa(EPage::Credits))); })
			]
		]
		// ---- страницы
		+ SOverlay::Slot()
		[
			BuildTitle()
		]
		+ SOverlay::Slot()
		[
			SNew(SBox).Visibility_Lambda([Pa]() { return Pa(EPage::Main) > 0.01f ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
			[
				MainMenu.ToSharedRef()
			]
		]
		+ SOverlay::Slot()
		[
			SNew(SBox).Visibility_Lambda([Pa]() { return Pa(EPage::Settings) > 0.01f ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
			[
				SNew(SOverlay)
				+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Top).Padding(FMargin(150.f, 200.f, 0.f, 0.f))
				[
					SNew(STextBlock).Font(XMTAssets::HeadFont(15, 800)).Text(FText::FromString(TEXT("НАСТРОЙКИ")))
					.ColorAndOpacity_Lambda([Pa]() { return Faded(FLinearColor(1.f, 1.f, 1.f, 0.55f), Pa(EPage::Settings)); })
				]
				+ SOverlay::Slot()[SettingsMenu.ToSharedRef()]
			]
		]
		+ SOverlay::Slot()
		[
			BuildSelect()
		]
		+ SOverlay::Slot()
		[
			BuildCredits()
		]
		// подсказки кнопок
		+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Bottom).Padding(FMargin(150.f, 0.f, 0.f, 64.f))
		[
			SNew(SBorder).BorderImage(XMTAssets::WhiteBrush()).BorderBackgroundColor(FLinearColor::Transparent).Padding(0.f)
			.ColorAndOpacity_Lambda([Pa]() { return FLinearColor(1.f, 1.f, 1.f, FMath::Max(Pa(EPage::Main), FMath::Max(Pa(EPage::Settings), Pa(EPage::Credits)))); })
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth()[XMTUI::Prompt(TEXT("A"), TEXT("ВЫБРАТЬ"))]
				+ SHorizontalBox::Slot().AutoWidth()[XMTUI::Prompt(TEXT("B"), TEXT("НАЗАД"))]
			]
		]
		// кинополосы
		+ SOverlay::Slot()
		[
			XMTUI::Letterbox(TAttribute<float>::CreateLambda([this]() { return Letterbox; }))
		]
		// затемнение при запуске и переходе в бой
		+ SOverlay::Slot()
		[
			SNew(SImage).Image(XMTAssets::WhiteBrush()).Visibility(EVisibility::HitTestInvisible)
			.ColorAndOpacity_Lambda([this]()
			{
				float A = 1.f - FMath::Clamp(Intro / 2.0f, 0.f, 1.f);
				if (LoadTimer >= 0.f) A = FMath::Max(A, FMath::Clamp(LoadTimer / 0.8f, 0.f, 1.f));
				return FSlateColor(FLinearColor(0.f, 0.f, 0.f, A));
			})
		]
	];

	MainMenu->SetShown(false);
	SettingsMenu->SetShown(false);
	PageFade.Add((uint8)EPage::Title, 0.f);
	GoTo((GI.IsValid() && GI->bSeenTitle) ? EPage::Main : EPage::Title);
}

// ---------------------------------------------------------------- страницы

TSharedRef<SWidget> SXMTFrontEnd::BuildTitle()
{
	auto Pa = [this](EPage P) { return PageAlpha(P); };
	return SNew(SBox).Visibility_Lambda([Pa]() { return Pa(EPage::Title) > 0.01f ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
	[
		SNew(SOverlay)
		+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Bottom).Padding(FMargin(150.f, 0.f, 0.f, 210.f))
		[
			SNew(SVerticalBox)
			.RenderTransform_Lambda([this, Pa]() { return TOptional<FSlateRenderTransform>(FSlateRenderTransform(FVector2f(0.f, (1.f - Pa(EPage::Title)) * 30.f))); })
			+ SVerticalBox::Slot().AutoHeight().Padding(4.f, 0.f, 0.f, 0.f)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(15, 1200)).Text(FText::FromString(TEXT("БИТВА ЗА КОСМИЧЕСКУЮ СТАНЦИЮ")))
				.ColorAndOpacity_Lambda([Pa]() { return Faded(XMTUI::Accent(), Pa(EPage::Title)); })
			]
			+ SVerticalBox::Slot().AutoHeight()
			[
				SNew(STextBlock).Font(XMTAssets::TitleFont(128)).Text(FText::FromString(TEXT("X-MONKEY")))
				.ColorAndOpacity_Lambda([Pa]() { return Faded(XMTUI::Text(), Pa(EPage::Title)); })
				.ShadowOffset(FVector2D(0.f, 6.f))
				.ShadowColorAndOpacity_Lambda([Pa]() { return FLinearColor(0.f, 0.f, 0.f, 0.55f * Pa(EPage::Title)); })
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(8.f, -18.f, 0.f, 0.f)
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
				[
					SNew(SBox).WidthOverride(90.f).HeightOverride(2.f)
					[
						SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity_Lambda([Pa]() { return Faded(XMTUI::Accent(), Pa(EPage::Title)); })
					]
				]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(20.f, 0.f, 0.f, 0.f)
				[
					SNew(STextBlock).Font(XMTAssets::HeadFont(40, 1300)).Text(FText::FromString(TEXT("&  TOBOT")))
					.ColorAndOpacity_Lambda([Pa]() { return Faded(XMTUI::Text(), Pa(EPage::Title)); })
				]
			]
		]
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Bottom).Padding(FMargin(0.f, 0.f, 0.f, 110.f))
		[
			SNew(STextBlock).Font(XMTAssets::HeadFont(16, 900)).Text(FText::FromString(TEXT("НАЖМИТЕ ЛЮБУЮ КНОПКУ")))
			.ColorAndOpacity_Lambda([this, Pa]()
			{
				const float Pulse = 0.45f + 0.55f * (0.5f + 0.5f * FMath::Sin(Time * 2.4f));
				return Faded(XMTUI::Text(), Pa(EPage::Title) * Pulse * FMath::Clamp(Intro - 1.5f, 0.f, 1.f));
			})
		]
		+ SOverlay::Slot().HAlign(HAlign_Right).VAlign(VAlign_Bottom).Padding(FMargin(0.f, 0.f, 60.f, 40.f))
		[
			SNew(STextBlock).Font(XMTAssets::BodyFont(11)).Text(FText::FromString(TEXT("ВЕРСИЯ UNREAL 0.1")))
			.ColorAndOpacity_Lambda([Pa]() { return Faded(FLinearColor(1.f, 1.f, 1.f, 0.35f), Pa(EPage::Title)); })
		]
	];
}

TSharedRef<SWidget> SXMTFrontEnd::StatRow(const FString& Label, TFunction<float()> Value)
{
	const int32 Segments = 10;
	TSharedRef<SHorizontalBox> Bars = SNew(SHorizontalBox);
	for (int32 i = 0; i < Segments; ++i)
	{
		Bars->AddSlot().AutoWidth().Padding(0.f, 0.f, 3.f, 0.f)
		[
			SNew(SBox).WidthOverride(22.f).HeightOverride(5.f)
			[
				SNew(SImage).Image(XMTAssets::WhiteBrush())
				.ColorAndOpacity_Lambda([Value, i, Segments]()
				{
					const float V = Value() * Segments;
					return FSlateColor(i < FMath::RoundToInt(V) ? XMTUI::Text() : FLinearColor(1.f, 1.f, 1.f, 0.14f));
				})
			]
		];
	}
	return SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
		[
			SNew(SBox).WidthOverride(130.f)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(12, 300)).Text(FText::FromString(Label))
				.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.6f))
			]
		]
		+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)[Bars];
}

TSharedRef<SWidget> SXMTFrontEnd::HeroInfo(int32 Slot)
{
	auto H = [this, Slot]() -> const FXMTHeroDef& { return XMT::Hero(Cursor[Slot]); };
	auto Visible = [this, Slot]() { return Slot == 0 || bJoined[1]; };

	return SNew(SBox).WidthOverride(520.f)
		.Visibility_Lambda([Visible]() { return Visible() ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
	[
		SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight()
		[
			SNew(STextBlock).Font(XMTAssets::HeadFont(13, 700))
			.Text_Lambda([this, Slot]()
			{
				const FString P = Slot == 0 ? TEXT("ИГРОК 1") : TEXT("ИГРОК 2");
				return FText::FromString(bReady[Slot] ? P + TEXT("  \u00B7  ГОТОВ") : P);
			})
			.ColorAndOpacity_Lambda([this, Slot]() { return FSlateColor(bReady[Slot] ? FLinearColor(0.4f, 1.f, 0.5f) : XMTUI::Accent()); })
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 4.f, 0.f, 0.f)
		[
			// длинные имена («Тобот Твинс», «Огнеборец L») не помещаются в 520 px крупным шрифтом
			SNew(STextBlock).Font_Lambda([H]() { return XMTAssets::TitleFont(H().Name.Len() > 8 ? 50 : 64); })
			.Text_Lambda([H]() { return FText::FromString(H().Name.ToUpper()); })
			.ColorAndOpacity(XMTUI::Text())
			.ShadowOffset(FVector2D(0.f, 4.f)).ShadowColorAndOpacity(FLinearColor(0.f, 0.f, 0.f, 0.6f))
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(2.f, 0.f, 0.f, 0.f)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
			[
				SNew(SBox).WidthOverride(28.f).HeightOverride(3.f)
				[
					SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity_Lambda([H]() { return FSlateColor(H().Primary); })
				]
			]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(12.f, 0.f, 0.f, 0.f)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(15, 600))
				.Text_Lambda([H]() { return FText::FromString(H().Role); })
				.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.75f))
			]
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 18.f, 0.f, 0.f)
		[
			SNew(STextBlock).Font(XMTAssets::BodyFont(16)).AutoWrapText(true)
			.Text_Lambda([H]() { return FText::FromString(H().Desc); })
			.ColorAndOpacity(FLinearColor(0.85f, 0.87f, 0.9f, 0.85f))
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 22.f, 0.f, 0.f)
		[
			StatRow(TEXT("СКОРОСТЬ"), [H]() { return (float)FMath::GetMappedRangeValueClamped(FVector2D(4.0, 6.8), FVector2D(0.2, 1.0), (double)H().Speed); })
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 8.f, 0.f, 0.f)
		[
			StatRow(TEXT("СИЛА"), [H]() { return (float)FMath::GetMappedRangeValueClamped(FVector2D(0.8, 1.45), FVector2D(0.2, 1.0), (double)H().Power); })
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 8.f, 0.f, 0.f)
		[
			StatRow(TEXT("БРОНЯ"), [H]() { return (float)FMath::GetMappedRangeValueClamped(FVector2D(90.0, 150.0), FVector2D(0.2, 1.0), (double)H().HP); })
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 26.f, 0.f, 0.f)
		[
			SNew(STextBlock).Font(XMTAssets::HeadFont(12, 500)).Text(FText::FromString(TEXT("СУПЕРУДАР")))
			.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.5f))
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 4.f, 0.f, 0.f)
		[
			SNew(STextBlock).Font(XMTAssets::HeadFont(24, 120))
			.Text_Lambda([H]() { return FText::FromString(H().SuperName.ToUpper()); })
			.ColorAndOpacity(XMTUI::Accent())
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 6.f, 0.f, 0.f)
		[
			SNew(STextBlock).Font(XMTAssets::BodyFont(15)).AutoWrapText(true)
			.Text_Lambda([H]() { return FText::FromString(H().SuperDesc); })
			.ColorAndOpacity(FLinearColor(0.85f, 0.87f, 0.9f, 0.75f))
		]
	];
}

TSharedRef<SWidget> SXMTFrontEnd::HeroTile(int32 Index)
{
	const FXMTHeroDef& D = XMT::Hero(Index);
	const FLinearColor Primary = D.Primary;
	const FString Letter = D.Id.ToString();

	return SNew(SBox).WidthOverride(84.f).HeightOverride(112.f)
	.RenderTransform_Lambda([this, Index]() { return TOptional<FSlateRenderTransform>(FSlateRenderTransform(FVector2f(0.f, -TileAnim[Index] * 10.f))); })
	[
		SNew(SOverlay)
		+ SOverlay::Slot()
		[
			SNew(SImage).Image(XMTAssets::WhiteBrush())
			.ColorAndOpacity_Lambda([this, Index]() { return FSlateColor(FLinearColor(0.02f, 0.025f, 0.035f, 0.55f + TileAnim[Index] * 0.3f)); })
		]
		// цветная полоса снизу
		+ SOverlay::Slot().VAlign(VAlign_Bottom)
		[
			SNew(SBox).HeightOverride_Lambda([this, Index]() { return FOptionalSize(3.f + TileAnim[Index] * 5.f); })
			[
				SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(Primary)
			]
		]
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Center).Padding(0.f, 0.f, 0.f, 10.f)
		[
			SNew(STextBlock).Font(XMTAssets::TitleFont(40)).Text(FText::FromString(Letter))
			.ColorAndOpacity_Lambda([this, Index]() { return FSlateColor(FMath::Lerp(FLinearColor(1.f, 1.f, 1.f, 0.45f), FLinearColor::White, TileAnim[Index])); })
		]
		// метки игроков
		+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Top).Padding(6.f, 4.f)
		[
			SNew(STextBlock).Font(XMTAssets::BoldFont(11)).Text(FText::FromString(TEXT("1P")))
			.Visibility_Lambda([this, Index]() { return Cursor[0] == Index ? EVisibility::HitTestInvisible : EVisibility::Hidden; })
			.ColorAndOpacity(XMTUI::Accent())
		]
		+ SOverlay::Slot().HAlign(HAlign_Right).VAlign(VAlign_Top).Padding(6.f, 4.f)
		[
			SNew(STextBlock).Font(XMTAssets::BoldFont(11)).Text(FText::FromString(TEXT("2P")))
			.Visibility_Lambda([this, Index]() { return (bJoined[1] && Cursor[1] == Index) ? EVisibility::HitTestInvisible : EVisibility::Hidden; })
			.ColorAndOpacity(FLinearColor(0.35f, 0.75f, 1.f))
		]
		// рамка выбранной плитки
		+ SOverlay::Slot()
		[
			SNew(SBorder).BorderImage(XMTAssets::OutlineBrush(0.f))
			.BorderBackgroundColor_Lambda([this, Index]()
			{
				FLinearColor C = (bJoined[1] && Cursor[1] == Index && Cursor[0] != Index) ? FLinearColor(0.35f, 0.75f, 1.f) : XMTUI::Accent();
				C.A = TileAnim[Index];
				return FSlateColor(C);
			})
		]
	];
}

TSharedRef<SWidget> SXMTFrontEnd::BuildSelect()
{
	auto Pa = [this](EPage P) { return PageAlpha(P); };

	TSharedRef<SHorizontalBox> Strip = SNew(SHorizontalBox);
	for (int32 i = 0; i < XMT::Heroes().Num(); ++i)
	{
		Strip->AddSlot().AutoWidth().Padding(4.f, 0.f)[HeroTile(i)];
	}

	return SNew(SBox).Visibility_Lambda([Pa]() { return Pa(EPage::Select) > 0.01f ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
	[
		SNew(SBorder).BorderImage(XMTAssets::WhiteBrush()).BorderBackgroundColor(FLinearColor::Transparent).Padding(0.f)
		.ColorAndOpacity_Lambda([Pa]() { return FLinearColor(1.f, 1.f, 1.f, Pa(EPage::Select)); })
		[
			SNew(SOverlay)
			+ SOverlay::Slot()[XMTUI::SideShade(0.8f, 0.45f)]
			+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Top).Padding(FMargin(150.f, 90.f, 0.f, 0.f))
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight()
				[
					SNew(STextBlock).Font(XMTAssets::HeadFont(15, 800)).Text(FText::FromString(TEXT("ВЫБОР ГЕРОЯ")))
					.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.55f))
				]
			]
			+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Center).Padding(FMargin(150.f, 0.f, 0.f, 120.f))
			[
				HeroInfo(0)
			]
			+ SOverlay::Slot().HAlign(HAlign_Right).VAlign(VAlign_Center).Padding(FMargin(0.f, 0.f, 120.f, 120.f))
			[
				HeroInfo(1)
			]
			+ SOverlay::Slot().HAlign(HAlign_Right).VAlign(VAlign_Top).Padding(FMargin(0.f, 90.f, 120.f, 0.f))
			[
				SNew(SHorizontalBox)
				.Visibility_Lambda([this]() { return bJoined[1] ? EVisibility::Collapsed : EVisibility::HitTestInvisible; })
				+ SHorizontalBox::Slot().AutoWidth()
				[
					SNew(STextBlock).Font(XMTAssets::HeadFont(13, 500))
					.Text(FText::FromString(TEXT("ИГРОК 2: НАЖМИТЕ  A  НА ВТОРОМ ДЖОЙСТИКЕ")))
					.ColorAndOpacity_Lambda([this]() { return FSlateColor(FLinearColor(1.f, 1.f, 1.f, 0.4f + 0.3f * FMath::Sin(Time * 2.f))); })
				]
			]
			// ряд героев
			+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Bottom).Padding(FMargin(0.f, 0.f, 0.f, 120.f))
			[
				Strip
			]
			+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Bottom).Padding(FMargin(150.f, 0.f, 0.f, 50.f))
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth()[XMTUI::Prompt(TEXT("A"), TEXT("ГОТОВ"))]
				+ SHorizontalBox::Slot().AutoWidth()[XMTUI::Prompt(TEXT("B"), TEXT("НАЗАД"))]
			]
		]
	];
}

TSharedRef<SWidget> SXMTFrontEnd::BuildCredits()
{
	auto Pa = [this](EPage P) { return PageAlpha(P); };
	FString Credits = XMTAssets::ReadContentText(TEXT("Credits/CREDITS.md"));
	Credits.ReplaceInline(TEXT("**"), TEXT(""));
	Credits.ReplaceInline(TEXT("`"), TEXT(""));
	Credits.ReplaceInline(TEXT("# "), TEXT(""));
	Credits.ReplaceInline(TEXT("#"), TEXT(""));

	return SNew(SBox).Visibility_Lambda([Pa]() { return Pa(EPage::Credits) > 0.01f ? EVisibility::Visible : EVisibility::Collapsed; })
	[
		SNew(SBorder).BorderImage(XMTAssets::WhiteBrush()).BorderBackgroundColor(FLinearColor::Transparent).Padding(0.f)
		.ColorAndOpacity_Lambda([Pa]() { return FLinearColor(1.f, 1.f, 1.f, Pa(EPage::Credits)); })
		[
			SNew(SOverlay)
			+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Fill).Padding(FMargin(150.f, 200.f, 0.f, 140.f))
			[
				SNew(SBox).WidthOverride(900.f)
				[
					SNew(SScrollBox)
					+ SScrollBox::Slot()
					[
						SNew(SVerticalBox)
						+ SVerticalBox::Slot().AutoHeight()
						[
							SNew(STextBlock).Font(XMTAssets::HeadFont(15, 800)).Text(FText::FromString(TEXT("АВТОРЫ")))
							.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.55f))
						]
						+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 18.f, 0.f, 0.f)
						[
							SNew(STextBlock).Font(XMTAssets::TitleFont(34)).Text(FText::FromString(TEXT("ИГРУ ПРИДУМАЛИ ПАПА И СЫН")))
							.ColorAndOpacity(XMTUI::Text())
						]
						+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 26.f, 0.f, 0.f)
						[
							SNew(STextBlock).Font(XMTAssets::BodyFont(13)).AutoWrapText(true)
							.Text(FText::FromString(Credits.IsEmpty() ? FString(TEXT("Список авторов моделей: assets/models/CREDITS.md")) : Credits))
							.ColorAndOpacity(FLinearColor(0.85f, 0.87f, 0.9f, 0.8f))
						]
					]
				]
			]
		]
	];
}

// ---------------------------------------------------------------- логика

float SXMTFrontEnd::PageAlpha(EPage P) const
{
	const float* V = PageFade.Find((uint8)P);
	return V ? *V : 0.f;
}

void SXMTFrontEnd::GoTo(EPage InPage)
{
	Page = InPage;
	if (MainMenu.IsValid()) MainMenu->SetShown(Page == EPage::Main);
	if (SettingsMenu.IsValid()) SettingsMenu->SetShown(Page == EPage::Settings);

	if (Stage.IsValid())
	{
		switch (Page)
		{
		case EPage::Title:    Stage->SetShot(0); break;
		case EPage::Main:     Stage->SetShot(1); break;
		case EPage::Select:   Stage->SetShot(2); break;
		case EPage::Settings: Stage->SetShot(3); break;
		case EPage::Credits:  Stage->SetShot(3); break;
		default: break;
		}
		if (Page == EPage::Select)
		{
			bReady[0] = bReady[1] = false;
			Stage->ShowHero(0, Cursor[0], true);
			Stage->ShowHero(1, bJoined[1] ? Cursor[1] : -1, false);
		}
		else if (Page != EPage::Loading)
		{
			Stage->ShowHero(0, Cursor[0], false);
			Stage->ShowHero(1, -1, false);
		}
	}
	if (Page == EPage::Main && GI.IsValid())
	{
		GI->bSeenTitle = true;
	}
}

int32 SXMTFrontEnd::PlayerFromUser(int32 UserIndex) const
{
	return UserIndex >= 1 ? 1 : 0;
}

void SXMTFrontEnd::SelectMove(int32 Player, int32 Delta)
{
	if (!bJoined[Player] || bReady[Player])
	{
		return;
	}
	const int32 N = XMT::Heroes().Num();
	Cursor[Player] = (Cursor[Player] + Delta + N) % N;
	XMTAssets::PlaySfx(Ctx(), TEXT("select"), 0.35f, 0.f);
	if (Stage.IsValid())
	{
		Stage->ShowHero(Player, Cursor[Player], false);
	}
}

void SXMTFrontEnd::SelectAccept(int32 Player)
{
	if (!bJoined[Player])
	{
		bJoined[Player] = true;
		bReady[Player] = false;
		XMTAssets::PlaySfx(Ctx(), TEXT("powerup"), 0.6f, 0.f);
		if (Stage.IsValid())
		{
			Stage->ShowHero(Player, Cursor[Player], true);
		}
		return;
	}
	if (bReady[Player])
	{
		return;
	}
	bReady[Player] = true;
	XMTAssets::PlaySfx(Ctx(), TEXT("confirm"), 0.7f, 0.f);
	if (Stage.IsValid())
	{
		Stage->ShowHero(Player, Cursor[Player], true);
	}
	const bool bAllReady = bReady[0] && (!bJoined[1] || bReady[1]);
	if (bAllReady)
	{
		StartGame();
	}
}

void SXMTFrontEnd::SelectBack(int32 Player)
{
	if (bReady[Player])
	{
		bReady[Player] = false;
		return;
	}
	if (Player == 1 && bJoined[1])
	{
		bJoined[1] = false;
		if (Stage.IsValid())
		{
			Stage->ShowHero(1, -1, false);
		}
		return;
	}
	GoTo(EPage::Main);
}

void SXMTFrontEnd::StartGame()
{
	if (GI.IsValid())
	{
		GI->HeroP1 = Cursor[0];
		GI->HeroP2 = bJoined[1] ? Cursor[1] : -1;
		GI->Level = 0;
	}
	XMTAssets::PlaySfx(Ctx(), TEXT("super"), 0.8f, 0.f);
	Page = EPage::Loading;
	LoadTimer = 0.f;
}

FReply SXMTFrontEnd::OnMouseButtonDown(const FGeometry& Geometry, const FPointerEvent& MouseEvent)
{
	if (Page == EPage::Title && Intro > 1.f)
	{
		GoTo(EPage::Main);
		return FReply::Handled();
	}
	return FReply::Unhandled();
}

FReply SXMTFrontEnd::OnKeyDown(const FGeometry& Geometry, const FKeyEvent& KeyEvent)
{
	const FKey K = KeyEvent.GetKey();
	const bool bAccept = K == EKeys::Enter || K == EKeys::SpaceBar || K == EKeys::Gamepad_FaceButton_Bottom;
	const bool bBack = K == EKeys::Escape || K == EKeys::BackSpace || K == EKeys::Gamepad_FaceButton_Right;

	switch (Page)
	{
	case EPage::Title:
		if (Intro > 1.f && !KeyEvent.IsRepeat())
		{
			XMTAssets::PlaySfx(Ctx(), TEXT("confirm"), 0.7f, 0.f);
			GoTo(EPage::Main);
		}
		return FReply::Handled();
	case EPage::Main:
		if (bAccept) { MainMenu->HandleAccept(); return FReply::Handled(); }
		if (bBack) { MainMenu->HandleBack(); return FReply::Handled(); }
		break;
	case EPage::Settings:
		if (bAccept) { SettingsMenu->HandleAccept(); return FReply::Handled(); }
		if (bBack) { SettingsMenu->HandleBack(); return FReply::Handled(); }
		break;
	case EPage::Credits:
		if (bAccept || bBack) { GoTo(EPage::Main); return FReply::Handled(); }
		break;
	case EPage::Select:
	{
		const int32 P = PlayerFromUser(KeyEvent.GetUserIndex());
		if (bAccept) { SelectAccept(P); return FReply::Handled(); }
		if (bBack) { SelectBack(P); return FReply::Handled(); }
		break;
	}
	default:
		break;
	}
	return FReply::Unhandled();
}

FNavigationReply SXMTFrontEnd::OnNavigation(const FGeometry& Geometry, const FNavigationEvent& Event)
{
	const EUINavigation Nav = Event.GetNavigationType();
	switch (Page)
	{
	case EPage::Title:
		if (Intro > 1.f) GoTo(EPage::Main);
		break;
	case EPage::Main:
		MainMenu->HandleNav(Nav);
		break;
	case EPage::Settings:
		SettingsMenu->HandleNav(Nav);
		break;
	case EPage::Select:
	{
		const int32 P = PlayerFromUser(Event.GetUserIndex());
		if (Nav == EUINavigation::Left) SelectMove(P, -1);
		if (Nav == EUINavigation::Right) SelectMove(P, 1);
		break;
	}
	default:
		break;
	}
	return FNavigationReply::Stop();
}

void SXMTFrontEnd::Tick(const FGeometry& Geometry, const double CurrentTime, const float DeltaTime)
{
	SCompoundWidget::Tick(Geometry, CurrentTime, DeltaTime);
	Time += DeltaTime;
	Intro += DeltaTime;

	const float A = 1.f - FMath::Exp(-DeltaTime * 6.f);
	for (uint8 P = (uint8)EPage::Title; P <= (uint8)EPage::Loading; ++P)
	{
		float& V = PageFade.FindOrAdd(P);
		V = FMath::Lerp(V, (uint8)Page == P ? 1.f : 0.f, A);
	}
	for (int32 i = 0; i < TileAnim.Num(); ++i)
	{
		const bool bOn = (i == Cursor[0]) || (bJoined[1] && i == Cursor[1]);
		TileAnim[i] = FMath::Lerp(TileAnim[i], bOn ? 1.f : 0.f, 1.f - FMath::Exp(-DeltaTime * 14.f));
	}
	const float WantBars = (Page == EPage::Title || Page == EPage::Loading) ? 0.075f : 0.f;
	Letterbox = FMath::Lerp(Letterbox, (float)(WantBars * Geometry.GetLocalSize().Y), A);

	// фокус всем пользователям (второй джойстик подключился позже — тоже получит меню)
	FocusTimer -= DeltaTime;
	if (FocusTimer <= 0.f && FSlateApplication::IsInitialized())
	{
		FocusTimer = 0.5f;
		FSlateApplication::Get().SetAllUserFocus(SharedThis(this), EFocusCause::SetDirectly);
	}

	if (LoadTimer >= 0.f)
	{
		LoadTimer += DeltaTime;
		if (LoadTimer > 1.0f)
		{
			LoadTimer = -100.f;
			if (const UObject* W = Ctx())
			{
				UGameplayStatics::OpenLevel(W, FName(TEXT("/Engine/Maps/Entry")), true, TEXT("Play"));
			}
		}
	}
}
