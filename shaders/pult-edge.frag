#version 440

// Край бічної панелі в мові Пульта: хвиляста сяюча лінія кольором місця, по якій біжать
// іскри. Вузька смуга вздовж того боку панелі, що дивиться в екран.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float time;
    vec4 tint;
    vec4 second; // другий колір гами: іскри
};

float hash(float n) {
    return fract(sin(n * 127.1) * 43758.5453);
}

void main() {
    vec2 p = qt_TexCoord0 * resolution; // у пікселях
    float mid = resolution.x * 0.5;
    // Хвиля: дві синусоїди, що повільно пливуть
    float wave = mid + 5.0 * sin(p.y * 0.018 + time * 0.9) + 3.0 * sin(p.y * 0.047 - time * 1.4);
    float d = abs(p.x - wave);
    float line = exp(-d * 0.9) * 0.9 + exp(-d * 0.18) * 0.35;
    // Яскравість дихає вздовж краю
    line *= 0.65 + 0.35 * sin(p.y * 0.006 - time * 0.7);

    // Іскри: біжать уздовж хвилі, кожна своєю швидкістю
    float sparks = 0.0;
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        float speed = 40.0 + hash(fi) * 70.0;
        float y = mod(hash(fi + 3.0) * resolution.y + time * speed, resolution.y + 80.0) - 40.0;
        float x = mid + 5.0 * sin(y * 0.018 + time * 0.9) + 3.0 * sin(y * 0.047 - time * 1.4);
        vec2 q = abs(p - vec2(x, y));
        // Чотирипроменева: тонкі промені хрестом і ядро
        float star = exp(-length(q) * 0.45) + exp(-q.x * 1.6) * exp(-q.y * 0.18) * 0.6 + exp(-q.y * 1.6) * exp(-q.x * 0.18) * 0.6;
        sparks += star * (0.6 + 0.4 * sin(time * 3.0 + fi * 2.1));
    }

    vec3 col = tint.rgb * line + mix(vec3(1.0), second.rgb, 0.55) * sparks * 0.9 + tint.rgb * sparks * 0.3;
    float alpha = clamp(line + sparks, 0.0, 1.0);
    // Кінці смуги тануть
    float fade = smoothstep(0.0, 40.0, p.y) * smoothstep(resolution.y, resolution.y - 40.0, p.y);
    fragColor = vec4(min(col, vec3(1.0)) * fade, alpha * fade) * qt_Opacity;
}
