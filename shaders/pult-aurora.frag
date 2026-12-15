#version 440

// Пульт, «Мережа»: полярне сяйво над назвою з'єднання. Є зв'язок -- світить кольором місця,
// немає -- ледь жевріє сірим; що більше даних іде, то жвавіше колишеться завіса.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float time;
    float alive;  // 0..1: є зв'язок
    vec4 tint;
};

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float aspect = resolution.x / resolution.y;
    float x = uv.x * aspect;
    vec3 col = vec3(0.0);
    float alpha = 0.0;
    vec3 light = mix(vec3(0.55, 0.57, 0.62), tint.rgb, alive);

    // Три завіси на різній глибині: хвиляста нижня кромка, промені вгору
    for (int k = 0; k < 3; k++) {
        float fk = float(k);
        float t = time * (0.05 + 0.03 * fk);
        float edge = 0.62 + 0.1 * sin(x * (1.3 + fk * 0.4) + t * 3.0 + fk * 2.0) + 0.06 * (noise(vec2(x * 2.2 + t * 2.0, fk * 7.0)) - 0.5);
        float below = smoothstep(edge + 0.02, edge - 0.01, uv.y);         // світиться над кромкою
        float rise = exp(-(edge - uv.y) * (3.0 + fk));                   // і тане вгору
        float rays = 0.55 + 0.45 * noise(vec2(x * (14.0 + fk * 6.0) + t * 6.0, fk));
        float band = below * rise * rays * (0.75 - fk * 0.18);
        vec3 c = mix(light, light * vec3(0.7, 1.15, 1.25), fk * 0.35);  // дальші -- холодніші
        col += c * band;
        alpha += band;
    }

    float strength = mix(0.22, 1.0, alive);
    float fade = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x) * smoothstep(1.0, 0.7, uv.y) * smoothstep(0.0, 0.45, uv.y);
    alpha = clamp(alpha * strength * fade, 0.0, 1.0);
    fragColor = vec4(min(col * strength * fade, vec3(1.0)), alpha) * qt_Opacity;
}
