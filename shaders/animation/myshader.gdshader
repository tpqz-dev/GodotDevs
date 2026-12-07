shader_type canvas_item;

// On crée un paramètre réglable depuis l'inspecteur de Godot
uniform float amount : hint_range(0.0, 5.0) = 2.0;

void fragment() {
    // Récupération de la texture originale (l'icône)
    vec4 color = vec4(0.0);
    float total_weight = 0.0;
    
    // Une petite boucle pour échantillonner les pixels voisins (Flou Box basique)
    for (float x = -2.0; x <= 2.0; x++) {
        for (float y = -2.0; y <= 2.0; y++) {
            // Calcule le décalage basé sur la taille du pixel de la texture
            vec2 offset = vec2(x, y) * amount * TEXTURE_PIXEL_SIZE;
            color += texture(TEXTURE, UV + offset);
            total_weight += 1.0;
        }
    }
    
    // On applique la couleur moyenne calculée
    COLOR = color / total_weight;
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
