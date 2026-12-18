#pragma once

#include "CoreMinimal.h"
#include "Widgets/SCompoundWidget.h"

/** Пункт меню. Если задан Value — справа показывается значение, меняется стрелками влево/вправо. */
struct FXMTMenuItem
{
	FString Label;
	FString Desc;
	TFunction<void()> OnAccept;
	TFunction<FString()> Value;
	TFunction<void(int32)> OnChange;   // -1 влево, +1 вправо
	bool bLocked = false;

	FXMTMenuItem() {}
	FXMTMenuItem(const FString& InLabel, const FString& InDesc, TFunction<void()> InAccept)
		: Label(InLabel), Desc(InDesc), OnAccept(MoveTemp(InAccept)) {}

	static FXMTMenuItem Option(const FString& InLabel, const FString& InDesc, TFunction<FString()> InValue, TFunction<void(int32)> InChange)
	{
		FXMTMenuItem I;
		I.Label = InLabel;
		I.Desc = InDesc;
		I.Value = MoveTemp(InValue);
		I.OnChange = MoveTemp(InChange);
		return I;
	}
};

/**
 * Вертикальное меню в стиле больших консольных игр: крупные буквы с разрядкой,
 * выбранный пункт выезжает вправо и подсвечивается янтарной чертой, снизу описание.
 * Управление: крестовина/стик/стрелки, A/Enter — выбрать, B/Esc — назад.
 */
class SXMTListMenu : public SCompoundWidget
{
public:
	SLATE_BEGIN_ARGS(SXMTListMenu)
		: _Backdrop(true)
	{}
		SLATE_ARGUMENT(FString, Title)
		SLATE_ARGUMENT(FString, Subtitle)
		SLATE_ARGUMENT(TArray<FXMTMenuItem>, Items)
		SLATE_ARGUMENT(TFunction<void()>, OnBack)
		/** true — само затемняет экран (пауза, конец уровня). false — часть другого экрана. */
		SLATE_ARGUMENT(bool, Backdrop)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);

	virtual bool SupportsKeyboardFocus() const override { return true; }
	virtual FReply OnKeyDown(const FGeometry& Geometry, const FKeyEvent& KeyEvent) override;
	virtual FNavigationReply OnNavigation(const FGeometry& Geometry, const FNavigationEvent& Event) override;
	virtual void Tick(const FGeometry& Geometry, const double CurrentTime, const float DeltaTime) override;

	/** Для встраивания: обработать ввод снаружи. */
	bool HandleNav(EUINavigation Nav);
	bool HandleAccept();
	bool HandleBack();

	/** Появление: 0 — скрыто, 1 — показано. */
	void SetShown(bool bInShown) { bShown = bInShown; }
	float GetAppear() const { return Appear; }
	int32 GetSelected() const { return Selected; }

private:
	void Move(int32 Delta);

	TArray<FXMTMenuItem> Items;
	TArray<float> Anim;
	TFunction<void()> OnBack;
	int32 Selected = 0;
	float Appear = 0.f;
	bool bShown = true;
	float Time = 0.f;
};
