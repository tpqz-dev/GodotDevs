shader_type canvas_item;

// Color of the line
uniform vec4 line_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
// Target Y position in pixels (from the top edge)
uniform float target_y : hint_range(0.0, 1000.0) = 20.0;
// Line thickness in pixels
uniform float thickness : hint_range(0.0, 50.0) = 2.0;

void fragment() {
    // 1. Calculate the total vertical size of the sprite in pixels
    float sprite_height = 1.0 / TEXTURE_PIXEL_SIZE.y;
    
    // 2. Get the current pixel's Y coordinate (from 0 to sprite_height)
    float current_y = UV.y * sprite_height;
    
    // 3. Define the top and bottom boundaries of the line
    float half_thick = thickness * 0.5;
    float top_bound = target_y - half_thick;
    float bottom_bound = target_y + half_thick;
    
    // 4. Check if the current pixel falls within the bounds
    // smoothstep prevents jagged pixel edges (anti-aliasing)
    float inside_top = smoothstep(top_bound - 0.5, top_bound + 0.5, current_y);
    float inside_bottom = smoothstep(bottom_bound + 0.5, bottom_bound - 0.5, current_y);
    
    float line_mask = inside_top * inside_bottom;
    
    // 5. Blend the original texture color with the red line based on the mask
    vec4 tex_color = texture(TEXTURE, UV);
    COLOR = mix(tex_color, line_color, line_mask * line_color.a);
}