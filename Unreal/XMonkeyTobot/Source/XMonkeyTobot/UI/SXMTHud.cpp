#include "UI/SXMTHud.h"
#include "UI/XMTUI.h"
#include "Core/XMTAssets.h"
#include "Game/XMTDirector.h"
#include "Game/XMTHero.h"
#include "Game/XMTMonkey.h"

#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

namespace
{
	AXMTHero* HeroAt(const TWeakObjectPtr<AXMTDirector>& D, int32 Slot)
	{
		if (!D.IsValid())
		{
			return nullptr;
		}
		const TArray<TObjectPtr<AXMTHero>>& H = D->GetHeroes();
		return H.IsValidIndex(Slot) ? H[Slot].Get() : nullptr;
	}
}

TSharedRef<SWidget> SXMTHud::Bar(TFunction<float()> Value, TFunction<float()> Trail, TFunction<FLinearColor()> Color, float Width, float Height)
{
	return SNew(SBox).WidthOverride(Width).HeightOverride(Height)
	[
		SNew(SOverlay)
		+ SOverlay::Slot()
		[
			SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(FLinearColor(0.f, 0.f, 0.f, 0.55f))
		]
		+ SOverlay::Slot().HAlign(HAlign_Left)
		[
			SNew(SBox).WidthOverride_Lambda([Trail, Width]() { return FOptionalSize(Width * FMath::Clamp(Trail(), 0.f, 1.f)); })
			[
				SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(FLinearColor(1.f, 0.95f, 0.9f, 0.55f))
			]
		]
		+ SOverlay::Slot().HAlign(HAlign_Left)
		[
			SNew(SBox).WidthOverride_Lambda([Value, Width]() { return FOptionalSize(Width * FMath::Clamp(Value(), 0.f, 1.f)); })
			[
				SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity_Lambda([Color]() { return FSlateColor(Color()); })
			]
		]
	];
}

TSharedRef<SWidget> SXMTHud::PlayerPanel(int32 Slot)
{
	TWeakObjectPtr<AXMTDirector> D = Director;
	auto HP = [D, Slot]() { AXMTHero* H = HeroAt(D, Slot); return H ? H->GetHP() / H->GetMaxHP() : 0.f; };
	auto SP = [D, Slot]() { AXMTHero* H = HeroAt(D, Slot); return H ? H->GetSuper() / 100.f : 0.f; };
	auto HPColor = [HP]() { const float V = HP(); return V > 0.3f ? FLinearColor(0.92f, 0.94f, 0.97f) : FLinearColor(1.f, 0.25f, 0.15f); };
	const float* Trail = &HPTrail[Slot];

	return SNew(SBox)
		.Visibility_Lambda([D, Slot]() { return HeroAt(D, Slot) ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight()
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Bottom)
				[
					// цветной маркер героя
					SNew(SBox).WidthOverride(4.f).HeightOverride(30.f)
					[
						SNew(SImage).Image(XMTAssets::WhiteBrush())
						.ColorAndOpacity_Lambda([D, Slot]() { AXMTHero* H = HeroAt(D, Slot); return FSlateColor(H ? H->Def().Primary : FLinearColor::White); })
					]
				]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Bottom).Padding(10.f, 0.f, 0.f, 0.f)
				[
					SNew(SVerticalBox)
					+ SVerticalBox::Slot().AutoHeight()
					[
						SNew(STextBlock).Font(XMTAssets::HeadFont(11, 300))
						.Text(FText::FromString(Slot == 0 ? TEXT("ИГРОК 1") : TEXT("ИГРОК 2")))
						.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.55f))
					]
					+ SVerticalBox::Slot().AutoHeight()
					[
						SNew(STextBlock).Font(XMTAssets::TitleFont(22))
						.Text_Lambda([D, Slot]() { AXMTHero* H = HeroAt(D, Slot); return FText::FromString(H ? H->Def().Name.ToUpper() : FString()); })
						.ColorAndOpacity(XMTUI::Text())
						.ShadowOffset(FVector2D(0.f, 2.f))
						.ShadowColorAndOpacity(FLinearColor(0.f, 0.f, 0.f, 0.7f))
					]
				]
				+ SHorizontalBox::Slot().FillWidth(1.f)[SNullWidget::NullWidget]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Bottom).Padding(16.f, 0.f, 0.f, 2.f)
				[
					SNew(STextBlock).Font(XMTAssets::HeadFont(16, 100))
					.Text_Lambda([D, Slot]() { AXMTHero* H = HeroAt(D, Slot); return FText::FromString(H ? FString::Printf(TEXT("\u00D7 %d"), FMath::Max(H->GetLives(), 0)) : FString()); })
					.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.8f))
				]
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 8.f, 0.f, 0.f)
			[
				Bar(HP, [Trail]() { return *Trail; }, HPColor, 340.f, 9.f)
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 5.f, 0.f, 0.f)
			[
				Bar(SP, SP, [SP, this]()
				{
					const bool bFull = SP() >= 1.f;
					const float Pulse = bFull ? 0.6f + 0.4f * FMath::Abs(FMath::Sin(Time * 5.f)) : 1.f;
					FLinearColor C = bFull ? FLinearColor(1.f, 0.75f, 0.2f) : FLinearColor(0.25f, 0.65f, 1.f);
					return C * Pulse;
				}, 340.f, 4.f)
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 6.f, 0.f, 0.f)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(11, 250))
				.Text_Lambda([D, Slot]()
				{
					AXMTHero* H = HeroAt(D, Slot);
					if (!H) return FText::GetEmpty();
					if (H->IsOut()) return FText::FromString(TEXT("ВЫБЫЛ"));
					if (H->GetSuper() >= 100.f) return FText::FromString(FString::Printf(TEXT("Y  \u2014  %s"), *H->Def().SuperName.ToUpper()));
					return FText::GetEmpty();
				})
				.ColorAndOpacity(XMTUI::Accent())
			]
		];
}

void SXMTHud::Construct(const FArguments& InArgs)
{
	Director = InArgs._Director;
	TWeakObjectPtr<AXMTDirector> D = Director;

	ChildSlot
	[
		SNew(SOverlay)
		// игроки
		+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Top).Padding(FMargin(64.f, 50.f, 0.f, 0.f))
		[
			SNew(SBox).WidthOverride(340.f)[PlayerPanel(0)]
		]
		+ SOverlay::Slot().HAlign(HAlign_Right).VAlign(VAlign_Top).Padding(FMargin(0.f, 50.f, 64.f, 0.f))
		[
			SNew(SBox).WidthOverride(340.f)[PlayerPanel(1)]
		]
		// счёт
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Top).Padding(FMargin(0.f, 52.f, 0.f, 0.f))
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(11, 400)).Text(FText::FromString(TEXT("СЧЁТ")))
				.ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.5f))
			]
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(24, 150))
				.Text_Lambda([D]() { return FText::FromString(D.IsValid() ? FString::Printf(TEXT("%07d"), D->GetScore()) : FString()); })
				.ColorAndOpacity(XMTUI::Text())
				.ShadowOffset(FVector2D(0.f, 2.f))
				.ShadowColorAndOpacity(FLinearColor(0.f, 0.f, 0.f, 0.6f))
			]
		]
		// крупная надпись по центру
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Center).Padding(FMargin(0.f, 0.f, 0.f, 120.f))
		[
			SNew(SVerticalBox)
			.RenderTransform_Lambda([D]()
			{
				const float A = D.IsValid() ? D->GetBannerAlpha() : 0.f;
				return TOptional<FSlateRenderTransform>(FSlateRenderTransform(FVector2f(0.f, (1.f - A) * 18.f)));
			})
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(16, 900))
				.Text_Lambda([D]() { return FText::FromString(D.IsValid() ? D->GetSubBanner() : FString()); })
				.ColorAndOpacity_Lambda([D]() { FLinearColor C = XMTUI::Accent(); C.A = D.IsValid() ? D->GetBannerAlpha() : 0.f; return FSlateColor(C); })
			]
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center).Padding(0.f, 4.f)
			[
				SNew(STextBlock).Font(XMTAssets::TitleFont(76))
				.Text_Lambda([D]() { return FText::FromString(D.IsValid() ? D->GetBanner() : FString()); })
				.ColorAndOpacity_Lambda([D]() { FLinearColor C = XMTUI::Text(); C.A = D.IsValid() ? D->GetBannerAlpha() : 0.f; return FSlateColor(C); })
				.ShadowOffset(FVector2D(0.f, 4.f))
				.ShadowColorAndOpacity_Lambda([D]() { return FLinearColor(0.f, 0.f, 0.f, 0.6f * (D.IsValid() ? D->GetBannerAlpha() : 0.f)); })
			]
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center).Padding(0.f, 6.f)
			[
				SNew(SBox)
				.WidthOverride_Lambda([D]() { return FOptionalSize(520.f * (D.IsValid() ? D->GetBannerAlpha() : 0.f)); })
				.HeightOverride(2.f)
				[
					SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(XMTUI::Accent())
				]
			]
		]
		// стрелка «вперёд»
		+ SOverlay::Slot().HAlign(HAlign_Right).VAlign(VAlign_Center).Padding(FMargin(0.f, 0.f, 80.f, 0.f))
		[
			SNew(SHorizontalBox)
			.Visibility_Lambda([D]() { return (D.IsValid() && D->ShowGoArrow()) ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
			.RenderTransform_Lambda([this]() { return TOptional<FSlateRenderTransform>(FSlateRenderTransform(FVector2f(FMath::Sin(Time * 6.f) * 10.f, 0.f))); })
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(22, 600)).Text(FText::FromString(TEXT("ВПЕРЁД")))
				.ColorAndOpacity(XMTUI::Text())
				.ShadowOffset(FVector2D(0.f, 2.f))
			]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(14.f, 0.f, 0.f, 0.f)
			[
				SNew(STextBlock).Font(XMTAssets::TitleFont(44)).Text(FText::FromString(TEXT("\u203A")))
				.ColorAndOpacity(XMTUI::Accent())
			]
		]
		// полоса босса
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Bottom).Padding(FMargin(0.f, 0.f, 0.f, 60.f))
		[
			SNew(SVerticalBox)
			.Visibility_Lambda([D]() { return (D.IsValid() && D->GetBoss() && D->GetBoss()->IsAlive()) ? EVisibility::HitTestInvisible : EVisibility::Collapsed; })
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Left).Padding(0.f, 0.f, 0.f, 8.f)
			[
				SNew(STextBlock).Font(XMTAssets::HeadFont(16, 500))
				.Text_Lambda([D]() { return FText::FromString((D.IsValid() && D->GetBoss()) ? D->GetBoss()->DisplayName() : FString()); })
				.ColorAndOpacity(XMTUI::Text())
				.ShadowOffset(FVector2D(0.f, 2.f))
			]
			+ SVerticalBox::Slot().AutoHeight()
			[
				Bar([D]() { return (D.IsValid() && D->GetBoss()) ? D->GetBoss()->GetHP() / D->GetBoss()->GetMaxHP() : 0.f; },
					[this]() { return BossTrail; },
					[]() { return FLinearColor(0.85f, 0.12f, 0.08f); }, 900.f, 10.f)
			]
		]
		// затемнение в начале уровня
		+ SOverlay::Slot()
		[
			SNew(SImage).Image(XMTAssets::WhiteBrush())
			.Visibility(EVisibility::HitTestInvisible)
			.ColorAndOpacity_Lambda([D]() { return FSlateColor(FLinearColor(0.f, 0.f, 0.f, D.IsValid() ? D->GetFade() : 1.f)); })
		]
	];
}

void SXMTHud::Tick(const FGeometry& Geometry, const double CurrentTime, const float DeltaTime)
{
	SCompoundWidget::Tick(Geometry, CurrentTime, DeltaTime);
	Time += DeltaTime;
	for (int32 i = 0; i < 2; ++i)
	{
		AXMTHero* H = HeroAt(Director, i);
		const float V = H ? H->GetHP() / H->GetMaxHP() : 0.f;
		// «хвост» здоровья догоняет с задержкой
		HPTrail[i] = V > HPTrail[i] ? V : FMath::FInterpConstantTo(HPTrail[i], V, DeltaTime, 0.35f);
	}
	if (Director.IsValid() && Director->GetBoss())
	{
		const float V = Director->GetBoss()->GetHP() / Director->GetBoss()->GetMaxHP();
		BossTrail = V > BossTrail ? V : FMath::FInterpConstantTo(BossTrail, V, DeltaTime, 0.2f);
	}
}
