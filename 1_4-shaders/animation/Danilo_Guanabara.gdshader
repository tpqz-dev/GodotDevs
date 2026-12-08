shader_type canvas_item;

// Crédits obligatoires : Danilo Guanabara
// Traduit pour Godot 4

void fragment() {
    // 1. Équivalents Godot pour Shadertoy :
    // t (iTime) devient TIME
    float t = TIME;
    
    // r (iResolution) : En Godot 2D, on utilise 1.0 / TEXTURE_PIXEL_SIZE 
    // pour obtenir la taille en pixels du sprite ou de la texture.
    vec2 r = 1.0 / TEXTURE_PIXEL_SIZE;
    
    // fragCoord : En Godot, UV * r nous donne la position du pixel actuel en pixels.
    vec2 fragCoord = UV * r;

    // 2. Le cœur de l'algorithme original
    vec3 c;
    float l;
    float z = t;
    
    for(int i = 0; i < 3; i++) {
        vec2 uv;
        vec2 p = fragCoord.xy / r;
        
        uv = p;
        p -= 0.5;
        p.x *= r.x / r.y;
        z += 0.07;
        l = length(p);
        
        // Note : mod() en Godot s'utilise comme en GLSL
        uv += p / l * (sin(z) + 1.0) * abs(sin(l * 9.0 - z - z));
        c[i] = 0.01 / length(mod(uv, 1.0) - 0.5);
    }
    
    // 3. Sortie de la couleur finale
    // Dans l'original, l'alpha (le 4e canal) utilise 't', mais en 2D Godot, 
    // on veut généralement une opacité pleine (1.0) pour que le shader soit bien visible.
    COLOR = vec4(c / l, 1.0);
}