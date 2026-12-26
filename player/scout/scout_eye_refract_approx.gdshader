shader_type spatial;
render_mode cull_back;

uniform sampler2D iris_texture : source_color, filter_linear_mipmap;
uniform sampler2D ambient_occlusion_texture : source_color, filter_linear_mipmap;
uniform sampler2D cornea_texture : filter_linear_mipmap;
uniform float cornea_normal_strength : hint_range(0.0, 2.0) = 0.35;
uniform float eye_roughness : hint_range(0.0, 1.0) = 0.16;

void fragment() {
    vec4 iris = texture(iris_texture, UV);
    vec3 ao = texture(ambient_occlusion_texture, UV).rgb;
    vec4 cornea = texture(cornea_texture, UV);

    ALBEDO = iris.rgb * ao;
    SPECULAR = 0.8;
    ROUGHNESS = mix(eye_roughness, 0.06, clamp(cornea.a, 0.0, 1.0));

    // Source EyeRefract stores the 2D cornea normal in the texture's RG channels.
    vec2 normal_xy = cornea.rg * 2.0 - 1.0;
    float normal_z = sqrt(max(0.001, 1.0 - dot(normal_xy, normal_xy)));
    NORMAL_MAP = normalize(vec3(normal_xy, normal_z));
    NORMAL_MAP_DEPTH = cornea_normal_strength;
}

uniform sampler2D lightwarp_texture : source_color, filter_linear;
void light() {
    float ndotl = max(dot(NORMAL, LIGHT), 0.0);
    vec3 warp = texture(lightwarp_texture, vec2(ndotl, 0.5)).rgb;
    DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * warp * ndotl;

    vec3 half_vector = normalize(LIGHT + VIEW);
    float highlight = pow(max(dot(NORMAL, half_vector), 0.0), 48.0);
    SPECULAR_LIGHT += highlight * LIGHT_COLOR * ATTENUATION * 0.25;
}
