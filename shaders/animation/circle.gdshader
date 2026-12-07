shader_type canvas_item;

// Color of the circle
uniform vec4 circle_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
// Target diameter in pixels
uniform float diameter : hint_range(0.0, 500.0) = 50.0;
// Thickness of the outline in pixels
uniform float thickness : hint_range(0.0, 50.0) = 3.0;

void fragment() {
    // 1. Calculate the total size of the sprite in pixels
    vec2 sprite_size = 1.0 / TEXTURE_PIXEL_SIZE;
    
    // 2. Get the current pixel coordinate (from 0 to sprite_size)
    vec2 pixel_coord = UV * sprite_size;
    
    // 3. Find the center of the sprite in pixels
    vec2 center = sprite_size * 0.5;
    
    // 4. Calculate the distance from the current pixel to the center
    float dist = distance(pixel_coord, center);
    
    // 5. Define the inner and outer radii for our 3px border
    float outer_radius = diameter * 0.5;
    float inner_radius = outer_radius - thickness;
    
    // 6. Check if the current pixel falls inside the ring
    // We use smoothstep to prevent aliasing (jagged pixel edges)
    float inside_outer = smoothstep(outer_radius + 0.5, outer_radius - 0.5, dist);
    float inside_inner = smoothstep(inner_radius + 0.5, inner_radius - 0.5, dist);
    
    float ring_alpha = inside_outer - inside_inner;
    
    // 7. Apply the color and transparency
   //COLOR = vec4(circle_color.rgb, ring_alpha * circle_color.a);

// --- CORRECTION ICI ---
    
    // 1. On récupère la couleur d'origine du sprite (ton image en dessous)
    vec4 tex_color = texture(TEXTURE, UV);
    
    // 2. On mélange l'image d'origine et la couleur du cercle.
    // Si ring_alpha vaut 0, mix() garde l'image. Si ring_alpha vaut 1, mix() dessine le cercle.
    COLOR = mix(tex_color, circle_color, ring_alpha * circle_color.a);
}