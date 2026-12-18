#pragma once

#include "CoreMinimal.h"
#include "Widgets/SWidget.h"

/** Общие кирпичики интерфейса в едином стиле. */
namespace XMTUI
{
	/** Акцентный цвет интерфейса (тёплый янтарный). */
	FLinearColor Accent();
	FLinearColor Text();
	FLinearColor TextDim();

	/** Подсказка кнопки: кружок с буквой кнопки Xbox и подпись. Button: A, B, X, Y. */
	TSharedRef<SWidget> Prompt(const FString& Button, const FString& Label);

	/** Затемнение экрана слева направо (под меню). */
	TSharedRef<SWidget> SideShade(float MaxAlpha, float FillToCenter);

	/** Затемнение снизу вверх (под подсказки и надписи). */
	TSharedRef<SWidget> BottomShade(float MaxAlpha);

	/** Кинематографичные полосы сверху и снизу. */
	TSharedRef<SWidget> Letterbox(TAttribute<float> Height);
}
