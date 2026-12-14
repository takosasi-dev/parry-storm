// 倒した敵を白く塗る 1 コマの材質(ui/stage_view.gd の白い光の層)。色を白にし、形(透けている所)だけ残す。
shader_type canvas_item;

void fragment() {
	COLOR = vec4(1.0, 1.0, 1.0, COLOR.a);
}
