shader_type spatial;
// Тот же дом, но полупрозрачный: когда он закрывает героев от камеры.
render_mode blend_mix, depth_draw_never, cull_back;
#define FADE
#include "res://shaders/building.gdshaderinc"
