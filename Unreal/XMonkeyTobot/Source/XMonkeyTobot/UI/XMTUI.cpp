#include "UI/XMTUI.h"
#include "Core/XMTAssets.h"

#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

FLinearColor XMTUI::Accent() { return FLinearColor(1.f, 0.62f, 0.16f, 1.f); }
FLinearColor XMTUI::Text() { return FLinearColor(0.93f, 0.94f, 0.96f, 1.f); }
FLinearColor XMTUI::TextDim() { return FLinearColor(0.93f, 0.94f, 0.96f, 0.42f); }

TSharedRef<SWidget> XMTUI::Prompt(const FString& Button, const FString& Label)
{
	FLinearColor C(0.9f, 0.9f, 0.9f);
	if (Button == TEXT("A")) C = FLinearColor(0.35f, 0.8f, 0.2f);
	if (Button == TEXT("B")) C = FLinearColor(0.95f, 0.22f, 0.18f);
	if (Button == TEXT("X")) C = FLinearColor(0.2f, 0.5f, 1.f);
	if (Button == TEXT("Y")) C = FLinearColor(1.f, 0.78f, 0.1f);

	return SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
		[
			SNew(SBox).WidthOverride(26.f).HeightOverride(26.f)
			[
				SNew(SBorder)
				.BorderImage(XMTAssets::RoundBrush(13.f))
				.BorderBackgroundColor(C)
				.HAlign(HAlign_Center).VAlign(VAlign_Center)
				.Padding(0.f)
				[
					SNew(STextBlock)
					.Text(FText::FromString(Button))
					.Font(XMTAssets::BoldFont(11))
					.ColorAndOpacity(FLinearColor(0.02f, 0.02f, 0.02f))
				]
			]
		]
		+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(9.f, 0.f, 28.f, 0.f)
		[
			SNew(STextBlock)
			.Text(FText::FromString(Label))
			.Font(XMTAssets::HeadFont(13, 120))
			.ColorAndOpacity(FLinearColor(0.85f, 0.86f, 0.9f, 0.85f))
		];
}

TSharedRef<SWidget> XMTUI::SideShade(float MaxAlpha, float FillToCenter)
{
	TSharedRef<SHorizontalBox> Box = SNew(SHorizontalBox);
	const int32 Steps = 40;
	for (int32 i = 0; i < Steps; ++i)
	{
		const float T = (float)i / (Steps - 1);
		const float A = MaxAlpha * FMath::Pow(1.f - T, 1.6f);
		Box->AddSlot().FillWidth(1.f)
		[
			SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(FLinearColor(0.005f, 0.006f, 0.01f, A))
		];
	}
	Box->AddSlot().FillWidth(FMath::Max(0.01f, (1.f - FillToCenter) / FillToCenter * Steps))
	[
		SNullWidget::NullWidget
	];
	return Box;
}

TSharedRef<SWidget> XMTUI::BottomShade(float MaxAlpha)
{
	TSharedRef<SVerticalBox> Box = SNew(SVerticalBox);
	Box->AddSlot().FillHeight(60.f)[SNullWidget::NullWidget];
	const int32 Steps = 30;
	for (int32 i = 0; i < Steps; ++i)
	{
		const float T = (float)(i + 1) / Steps;
		Box->AddSlot().FillHeight(1.f)
		[
			SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(FLinearColor(0.005f, 0.006f, 0.01f, MaxAlpha * T * T))
		];
	}
	return Box;
}

TSharedRef<SWidget> XMTUI::Letterbox(TAttribute<float> Height)
{
	return SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight()
		[
			SNew(SBox).HeightOverride_Lambda([Height]() { return FOptionalSize(Height.Get()); })
			[
				SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(FLinearColor::Black)
			]
		]
		+ SVerticalBox::Slot().FillHeight(1.f)[SNullWidget::NullWidget]
		+ SVerticalBox::Slot().AutoHeight()
		[
			SNew(SBox).HeightOverride_Lambda([Height]() { return FOptionalSize(Height.Get()); })
			[
				SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(FLinearColor::Black)
			]
		];
}
