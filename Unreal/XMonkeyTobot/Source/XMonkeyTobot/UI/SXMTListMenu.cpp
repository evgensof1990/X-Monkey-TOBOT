#include "UI/SXMTListMenu.h"
#include "UI/XMTUI.h"
#include "Core/XMTAssets.h"

#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

namespace
{
	const UObject* SoundContext()
	{
		return (GEngine && GEngine->GameViewport) ? GEngine->GameViewport->GetWorld() : nullptr;
	}
}

void SXMTListMenu::Construct(const FArguments& InArgs)
{
	Items = InArgs._Items;
	OnBack = InArgs._OnBack;
	Anim.Init(0.f, Items.Num());
	for (int32 i = 0; i < Items.Num(); ++i)
	{
		if (!Items[i].bLocked)
		{
			Selected = i;
			break;
		}
	}

	TSharedRef<SVerticalBox> List = SNew(SVerticalBox);
	for (int32 i = 0; i < Items.Num(); ++i)
	{
		List->AddSlot().AutoHeight().Padding(0.f, 7.f)
		[
			SNew(SBox)
			.RenderTransform_Lambda([this, i]()
			{
				const float Slide = (1.f - Appear) * (-60.f - i * 25.f);
				return TOptional<FSlateRenderTransform>(FSlateRenderTransform(FVector2f(Anim[i] * 16.f + Slide, 0.f)));
			})
			[
				SNew(SHorizontalBox)
				// янтарная черта у выбранного пункта
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.f, 0.f, 16.f, 0.f)
				[
					SNew(SBox)
					.WidthOverride_Lambda([this, i]() { return FOptionalSize(3.f + Anim[i] * 33.f); })
					.HeightOverride(3.f)
					[
						SNew(SImage).Image(XMTAssets::WhiteBrush())
						.ColorAndOpacity_Lambda([this, i]()
						{
							FLinearColor C = XMTUI::Accent();
							C.A = (0.25f + Anim[i] * 0.75f) * Appear;
							return FSlateColor(C);
						})
					]
				]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
				[
					SNew(STextBlock)
					.Text(FText::FromString(Items[i].Label))
					.Font(XMTAssets::HeadFont(30, 220))
					.ShadowOffset(FVector2D(0.f, 2.f))
					.ShadowColorAndOpacity(FLinearColor(0.f, 0.f, 0.f, 0.6f))
					.ColorAndOpacity_Lambda([this, i]()
					{
						FLinearColor C = FMath::Lerp(XMTUI::TextDim(), XMTUI::Text(), Anim[i]);
						if (Items[i].bLocked) C.A *= 0.45f;
						C.A *= Appear;
						return FSlateColor(C);
					})
				]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(34.f, 0.f, 0.f, 0.f)
				[
					SNew(STextBlock)
					.Visibility(Items[i].Value ? EVisibility::HitTestInvisible : EVisibility::Collapsed)
					.Font(XMTAssets::HeadFont(22, 100))
					.Text_Lambda([this, i]()
					{
						const FString V = Items[i].Value ? Items[i].Value() : FString();
						return FText::FromString(Anim[i] > 0.5f ? FString::Printf(TEXT("\u2039   %s   \u203A"), *V) : V);
					})
					.ColorAndOpacity_Lambda([this, i]()
					{
						FLinearColor C = FMath::Lerp(XMTUI::TextDim(), XMTUI::Accent(), Anim[i]);
						C.A *= Appear;
						return FSlateColor(C);
					})
				]
			]
		];
	}

	const bool bBackdrop = InArgs._Backdrop;
	const FString Title = InArgs._Title;
	const FString Subtitle = InArgs._Subtitle;

	ChildSlot
	[
		SNew(SOverlay)
		+ SOverlay::Slot()
		[
			SNew(SImage)
			.Visibility(bBackdrop ? EVisibility::HitTestInvisible : EVisibility::Collapsed)
			.Image(XMTAssets::WhiteBrush())
			.ColorAndOpacity_Lambda([this]() { return FSlateColor(FLinearColor(0.f, 0.f, 0.01f, 0.45f * Appear)); })
		]
		+ SOverlay::Slot()
		[
			SNew(SBox)
			.Visibility(bBackdrop ? EVisibility::HitTestInvisible : EVisibility::Collapsed)
			[
				XMTUI::SideShade(0.85f, 0.55f)
			]
		]
		+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Center).Padding(FMargin(150.f, 0.f, 0.f, 0.f))
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 0.f, 0.f, 6.f)
			[
				SNew(STextBlock)
				.Visibility(Title.IsEmpty() ? EVisibility::Collapsed : EVisibility::HitTestInvisible)
				.Text(FText::FromString(Title))
				.Font(XMTAssets::TitleFont(56))
				.ColorAndOpacity_Lambda([this]() { FLinearColor C = XMTUI::Text(); C.A = Appear; return FSlateColor(C); })
				.ShadowOffset(FVector2D(0.f, 3.f))
				.ShadowColorAndOpacity(FLinearColor(0.f, 0.f, 0.f, 0.7f))
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(2.f, 0.f, 0.f, 10.f)
			[
				SNew(STextBlock)
				.Visibility(Subtitle.IsEmpty() ? EVisibility::Collapsed : EVisibility::HitTestInvisible)
				.Text(FText::FromString(Subtitle))
				.Font(XMTAssets::HeadFont(18, 400))
				.ColorAndOpacity_Lambda([this]() { FLinearColor C = XMTUI::Accent(); C.A = Appear; return FSlateColor(C); })
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 10.f, 0.f, 26.f)
			[
				SNew(SBox)
				.Visibility(Title.IsEmpty() ? EVisibility::Collapsed : EVisibility::HitTestInvisible)
				.WidthOverride_Lambda([this]() { return FOptionalSize(420.f * Appear); })
				.HeightOverride(1.f)
				.HAlign(HAlign_Left)
				[
					SNew(SImage).Image(XMTAssets::WhiteBrush()).ColorAndOpacity(FLinearColor(1.f, 1.f, 1.f, 0.25f))
				]
			]
			+ SVerticalBox::Slot().AutoHeight()
			[
				List
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(52.f, 30.f, 0.f, 0.f)
			[
				SNew(SBox).WidthOverride(560.f)
				[
					SNew(STextBlock)
					.AutoWrapText(true)
					.Font(XMTAssets::BodyFont(15))
					.Text_Lambda([this]() { return Items.IsValidIndex(Selected) ? FText::FromString(Items[Selected].Desc) : FText::GetEmpty(); })
					.ColorAndOpacity_Lambda([this]() { return FSlateColor(FLinearColor(0.8f, 0.82f, 0.86f, 0.75f * Appear)); })
				]
			]
		]
		+ SOverlay::Slot().HAlign(HAlign_Left).VAlign(VAlign_Bottom).Padding(FMargin(150.f, 0.f, 0.f, 70.f))
		[
			SNew(SBorder)
			.BorderImage(XMTAssets::WhiteBrush())
			.BorderBackgroundColor(FLinearColor::Transparent)
			.Visibility(bBackdrop ? EVisibility::HitTestInvisible : EVisibility::Collapsed)
			.ColorAndOpacity_Lambda([this]() { return FLinearColor(1.f, 1.f, 1.f, Appear); })
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth()[XMTUI::Prompt(TEXT("A"), TEXT("ВЫБРАТЬ"))]
				+ SHorizontalBox::Slot().AutoWidth()[XMTUI::Prompt(TEXT("B"), TEXT("НАЗАД"))]
			]
		]
	];
}

void SXMTListMenu::Move(int32 Delta)
{
	if (Items.Num() == 0)
	{
		return;
	}
	int32 Next = Selected;
	for (int32 Guard = 0; Guard < Items.Num(); ++Guard)
	{
		Next = (Next + Delta + Items.Num()) % Items.Num();
		if (!Items[Next].bLocked)
		{
			break;
		}
	}
	if (Next != Selected)
	{
		Selected = Next;
		XMTAssets::PlaySfx(SoundContext(), TEXT("select"), 0.35f, 0.f);
	}
}

bool SXMTListMenu::HandleNav(EUINavigation Nav)
{
	switch (Nav)
	{
	case EUINavigation::Up:
		Move(-1);
		return true;
	case EUINavigation::Down:
		Move(1);
		return true;
	case EUINavigation::Left:
	case EUINavigation::Right:
		if (Items.IsValidIndex(Selected) && Items[Selected].OnChange)
		{
			Items[Selected].OnChange(Nav == EUINavigation::Left ? -1 : 1);
			XMTAssets::PlaySfx(SoundContext(), TEXT("select"), 0.35f, 0.f);
			return true;
		}
		return false;
	default:
		return false;
	}
}

bool SXMTListMenu::HandleAccept()
{
	if (!Items.IsValidIndex(Selected) || Items[Selected].bLocked)
	{
		return false;
	}
	FXMTMenuItem& It = Items[Selected];
	if (It.OnAccept)
	{
		XMTAssets::PlaySfx(SoundContext(), TEXT("confirm"), 0.6f, 0.f);
		It.OnAccept();
		return true;
	}
	if (It.OnChange)
	{
		It.OnChange(1);
		XMTAssets::PlaySfx(SoundContext(), TEXT("select"), 0.35f, 0.f);
		return true;
	}
	return false;
}

bool SXMTListMenu::HandleBack()
{
	if (OnBack)
	{
		XMTAssets::PlaySfx(SoundContext(), TEXT("select"), 0.35f, 0.f);
		OnBack();
		return true;
	}
	return false;
}

FReply SXMTListMenu::OnKeyDown(const FGeometry& Geometry, const FKeyEvent& KeyEvent)
{
	const FKey K = KeyEvent.GetKey();
	if (K == EKeys::Enter || K == EKeys::SpaceBar || K == EKeys::Gamepad_FaceButton_Bottom)
	{
		return HandleAccept() ? FReply::Handled() : FReply::Unhandled();
	}
	if (K == EKeys::Escape || K == EKeys::BackSpace || K == EKeys::Gamepad_FaceButton_Right || K == EKeys::Gamepad_Special_Right)
	{
		return HandleBack() ? FReply::Handled() : FReply::Unhandled();
	}
	return FReply::Unhandled();
}

FNavigationReply SXMTListMenu::OnNavigation(const FGeometry& Geometry, const FNavigationEvent& Event)
{
	HandleNav(Event.GetNavigationType());
	return FNavigationReply::Stop();
}

void SXMTListMenu::Tick(const FGeometry& Geometry, const double CurrentTime, const float DeltaTime)
{
	SCompoundWidget::Tick(Geometry, CurrentTime, DeltaTime);
	Time += DeltaTime;
	const float A = 1.f - FMath::Exp(-DeltaTime * 14.f);
	for (int32 i = 0; i < Anim.Num(); ++i)
	{
		Anim[i] = FMath::Lerp(Anim[i], i == Selected ? 1.f : 0.f, A);
	}
	Appear = FMath::FInterpTo(Appear, bShown ? 1.f : 0.f, DeltaTime, 7.f);
}
