#pragma once

#include "CoreMinimal.h"
#include "Widgets/SCompoundWidget.h"

class AXMTStage;
class SXMTListMenu;
class SWidgetSwitcher;
class UXMTGameInstance;

/**
 * Главное меню игры поверх 3D-витрины.
 *  Заставка (нажмите любую кнопку) → Главное меню → Выбор героев → бой.
 *  Настройки и «Авторы» открываются из главного меню.
 * Второй игрок присоединяется на экране выбора кнопкой A на втором джойстике.
 */
class SXMTFrontEnd : public SCompoundWidget
{
public:
	SLATE_BEGIN_ARGS(SXMTFrontEnd) {}
		SLATE_ARGUMENT(AXMTStage*, Stage)
		SLATE_ARGUMENT(UXMTGameInstance*, GameInstance)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);

	virtual bool SupportsKeyboardFocus() const override { return true; }
	virtual FReply OnKeyDown(const FGeometry& Geometry, const FKeyEvent& KeyEvent) override;
	virtual FNavigationReply OnNavigation(const FGeometry& Geometry, const FNavigationEvent& Event) override;
	virtual FReply OnMouseButtonDown(const FGeometry& Geometry, const FPointerEvent& MouseEvent) override;
	virtual void Tick(const FGeometry& Geometry, const double CurrentTime, const float DeltaTime) override;

private:
	enum class EPage : uint8 { Title, Main, Settings, Select, Credits, Loading };

	void GoTo(EPage Page);
	void StartGame();
	TSharedRef<SWidget> BuildTitle();
	TSharedRef<SWidget> BuildSelect();
	TSharedRef<SWidget> BuildCredits();
	TSharedRef<SWidget> HeroTile(int32 Index);
	TSharedRef<SWidget> StatRow(const FString& Label, TFunction<float()> Value);
	TSharedRef<SWidget> HeroInfo(int32 Slot);

	void SelectMove(int32 Player, int32 Delta);
	void SelectAccept(int32 Player);
	void SelectBack(int32 Player);
	int32 PlayerFromUser(int32 UserIndex) const;
	float PageAlpha(EPage P) const;

	TWeakObjectPtr<AXMTStage> Stage;
	TWeakObjectPtr<UXMTGameInstance> GI;
	TSharedPtr<SXMTListMenu> MainMenu;
	TSharedPtr<SXMTListMenu> SettingsMenu;

	EPage Page = EPage::Title;
	TMap<uint8, float> PageFade;
	float Time = 0.f;
	float Intro = 0.f;        // затемнение при старте
	float Letterbox = 0.f;
	float LoadTimer = -1.f;
	float FocusTimer = 0.f;

	// выбор героев
	int32 Cursor[2] = { 0, 1 };
	bool bJoined[2] = { true, false };
	bool bReady[2] = { false, false };
	TArray<float> TileAnim;
	float ScrollX = 0.f;
};
