shader_type canvas_item;

uniform vec4 line_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
// Thickness of the moving line in pixels
uniform float thickness : hint_range(0.0, 50.0) = 2.0;
// Speed of the downward movement (pixels per second)
uniform float speed : hint_range(0.0, 500.0) = 100.0;

void fragment() {
    // 1. Calculate the total vertical size of the sprite in pixels
    float sprite_height = 1.0 / TEXTURE_PIXEL_SIZE.y;
    
    // 2. Calculate the moving Y position
    // (TIME * speed) increases infinitely. 
    // mod(..., sprite_height) forces it to reset to 0 the moment it hits the bottom.
    float target_y = mod(TIME * speed, sprite_height);
    
    // 3. Get the current pixel's Y coordinate
    float current_y = UV.y * sprite_height;
    
    // 4. Define the boundaries for our 2px line
    float half_thick = thickness * 0.5;
    float top_bound = target_y - half_thick;
    float bottom_bound = target_y + half_thick;
    
    // 5. Create the anti-aliased mask for the line
    float inside_top = smoothstep(top_bound - 0.5, top_bound + 0.5, current_y);
    float inside_bottom = smoothstep(bottom_bound + 0.5, bottom_bound - 0.5, current_y);
    
    float line_mask = inside_top * inside_bottom;
    
    // 6. Draw the line on top of the original texture
    vec4 tex_color = texture(TEXTURE, UV);
    COLOR = mix(tex_color, line_color, line_mask * line_color.a);
}