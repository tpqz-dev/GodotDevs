shader_type canvas_item; // 1. Type
render_mode unshaded;    // 1. Mode de rendu

uniform float vitesse = 2.0; // 2. Variable modifiable dans Godot

void fragment() { // 3. Fonction Pixel
    // 4 & 5. Utilisation de types (vec4) et de variables intégrées (UV, TIME, COLOR)
    vec4 ma_texture = texture(TEXTURE, UV);
    COLOR = ma_texture * abs(sin(TIME * vitesse)); 
}