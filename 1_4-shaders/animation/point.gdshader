shader_type canvas_item;

// Color of the center point
uniform vec4 point_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
// Radius of the point in pixels (0.5 makes it exactly 1 pixel wide overall)
uniform float point_size : hint_range(0.5, 10.0) =8;

void fragment() {
    // 1. Calculate total size of the sprite in pixels
    vec2 sprite_size = 1.0 / TEXTURE_PIXEL_SIZE;
    
    // 2. Find the exact center coordinate in pixels
    vec2 center = sprite_size * 0.5;
    
    // 3. Get current pixel coordinate
    vec2 current_pixel = UV * sprite_size;
    
    // 4. Calculate distance from the current pixel to the center
    float dist = distance(current_pixel, center);
    
    // 5. Create a sharp mask for the point
    // Using smoothstep with a tiny 0.5px margin keeps it clean without blur
    float point_mask = smoothstep(point_size + 0.5, point_size - 0.5, dist);
    
    // 6. Layer the point over the original texture
    vec4 tex_color = texture(TEXTURE, UV);
    COLOR = mix(tex_color, point_color, point_mask * point_color.a);
}