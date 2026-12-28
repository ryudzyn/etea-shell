#version 440

// Глобус для радіо: Земля, яку можна крутити в будь-який бік (довгота й широта в центрі),
// з наближенням, справжнім сонцем (день і ніч як зараз), вогнями міст на нічному боці й
// тонкою атмосферою по краю. Точки станцій малює QML поверх.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec2 centre;   // у пікселях
    float radius;  // у пікселях
    float lat0;    // широта в центрі, радіани
    float lon0;    // довгота в центрі, радіани
    vec3 sun;      // напрям на сонце у світових координатах (як у place нижче)
    vec4 rim;
};

layout(binding = 1) uniform sampler2D surface;

const float PI = 3.14159265;

float hash3(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise3(p);
        p = p * 2.03 + 17.1;
        a *= 0.5;
    }
    return v;
}

void main() {
    vec2 px = qt_TexCoord0 * resolution;
    vec2 p = (px - centre) / radius;
    p.y = -p.y; // угору -- північ
    float r = length(p);
    float aa = 1.5 / radius;
    vec4 out_ = vec4(0.0);

    // Атмосфера: тонке сяйво за краєм, яскравіше з денного боку
    if (r >= 1.0) {
        float halo = exp(-(r - 1.0) * 28.0) * 0.5;
        out_ = vec4(rim.rgb * halo, halo);
    }

    if (r < 1.0 + aa) {
        vec3 n = vec3(p, sqrt(max(0.0, 1.0 - r * r)));
        // Із погляду -- у світ: нахил на широту центру, потім поворот на його довготу
        float cl = cos(lat0), sl = sin(lat0);
        vec3 t = vec3(n.x, n.y * cl + n.z * sl, -n.y * sl + n.z * cl);
        float co = cos(lon0), so = sin(lon0);
        vec3 w = vec3(t.x * co + t.z * so, t.y, -t.x * so + t.z * co);

        float lat = asin(clamp(w.y, -1.0, 1.0));
        float lon = atan(w.x, w.z);
        vec2 uv = vec2(lon / (2.0 * PI) + 0.5, 0.5 - lat / PI);
        // Без мип-мапи шов на 180° дає смужку, тож текстура -- як є
        vec3 albedo = texture(surface, uv).rgb;

        float day = dot(w, sun);
        float light = smoothstep(-0.12, 0.2, day);
        // Ніч не чорна: глобус для вибору міста, а не для краси
        vec3 body = albedo * mix(0.2, 1.0, light);

        // Вогні міст уночі: лише суходіл, скупчення з шуму
        float land = smoothstep(0.02, 0.08, albedo.r + albedo.g * 0.5 - albedo.b * 1.2) * (1.0 - smoothstep(0.55, 0.75, min(albedo.r, albedo.b)));
        float grain = pow(noise3(w * 280.0), 4.0) * 4.0 + pow(noise3(w * 70.0), 3.0) * 0.5;
        float city = smoothstep(0.5, 0.7, fbm(w * 9.0)) * grain;
        body += vec3(1.0, 0.70, 0.36) * land * city * (1.0 - light) * 0.5;

        // Об'єм: темніше до краю, підсвітка атмосферою
        body *= mix(0.72, 1.0, n.z);
        body += rim.rgb * pow(1.0 - n.z, 3.0) * (0.12 + 0.25 * light);

        float a = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
        out_ = vec4(body * a, a) + out_ * (1.0 - a);
    }

    fragColor = out_ * qt_Opacity;
}
