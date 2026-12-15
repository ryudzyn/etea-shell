#version 440

// Пульт: темний диск у сяйві. hole = 0 -- затемнення (корона з променями навколо аватара),
// hole = 1 -- чорна діра: вихор акреції закручується, уламки летять у неї.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float time;
    float hole;   // 0..1
    float disk;   // радіус диска, частка половини квадрата
    vec4 tint;
};

const float PI = 3.14159265;

float hash(float n) {
    return fract(sin(n * 91.3458) * 47453.5453);
}

float noise(float x) {
    float i = floor(x), f = fract(x);
    return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0;
    float r = length(p);
    float a = atan(p.y, p.x);
    float d = disk * (1.0 + hole * 0.35);
    float edge = max(r - d, 0.0);
    vec3 white = vec3(1.0);
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    // Корона: тонке біле кільце і промені, що мерехтять
    float rays = noise(a * 9.0 / PI * 3.0 + time * 0.15) * 0.6 + noise(a * 31.0 + time * 0.4) * 0.4;
    float corona = exp(-edge * (14.0 - 6.0 * rays)) * (0.55 + 0.45 * rays);
    corona += exp(-edge * 60.0) * 0.9;
    col += mix(white, tint.rgb, clamp(edge * 3.0, 0.0, 1.0)) * corona * (1.0 - hole * 0.4);
    alpha += corona * (1.0 - hole * 0.4);

    // Акреція: рукави закручуються до диска, ближче -- швидше
    float swirl = a + 2.2 / (r + 0.15) - time * (0.8 + hole * 2.4);
    float arms = pow(0.5 + 0.5 * sin(swirl * 3.0 + log(r + 0.01) * 6.0), 3.0);
    float dust = noise(swirl * 4.0 + r * 9.0) * 0.6 + 0.4;
    float ring = smoothstep(1.0, d, r) * exp(-edge * 2.4);
    float acc = arms * dust * ring * hole * 1.4;
    col += mix(tint.rgb, white, exp(-edge * 10.0)) * acc;
    alpha += acc;

    // Уламки: рисочки по радіусах, що падають у діру
    float lanes = 70.0;
    float lane = floor((a + PI) / (2.0 * PI) * lanes);
    float la = (lane + 0.5) / lanes * 2.0 * PI - PI;
    float speed = 0.25 + hash(lane) * 0.35;
    float phase = fract(hash(lane + 7.0) + time * speed * (0.4 + hole * 1.6));
    float rp = mix(1.0, d, phase * phase);
    float bend = la; // прямо до центру: закрут дають рукави акреції
    float across = abs(sin(a - bend)) * r * 90.0;
    float along = smoothstep(0.09, 0.0, abs(r - rp - 0.045));
    float streak = along * smoothstep(1.4, 0.0, across) * step(0.55, hash(lane + 3.0)) * smoothstep(0.0, 0.3, hole);
    col += white * streak * 0.9;
    alpha += streak * 0.9;

    // Сам диск: чорний, з м'яким краєм
    float inside = smoothstep(d + 0.006, d - 0.006, r);
    col *= 1.0 - inside;
    alpha = max(alpha, inside);

    // Затухання до краю квадрата
    float fade = smoothstep(1.0, 0.82, r);
    alpha = clamp(alpha, 0.0, 1.0) * fade;
    col = min(col, vec3(1.0)) * fade;
    fragColor = vec4(col, alpha) * qt_Opacity;
}
