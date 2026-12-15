#version 440

// Пульт, «Погода»: клапоть неба над температурою. Вночі -- синє сяйво місяця й зорі, вдень --
// тепле сонце; хмари, дощ, сніг і спалахи грози -- з коду погоди. Краї тануть у темряву пульта.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float time;
    float day;    // 0 -- ніч, 1 -- день
    float cloud;  // 0..1
    float rain;   // 0..1
    float snow;   // 0..1
    float storm;  // 0..1
    float fog;    // 0..1
    vec4 tint;    // колір місця, ледь підмішаний у світло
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

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * noise(p);
        p = p * 2.03 + vec2(17.1, 9.2);
        a *= 0.5;
    }
    return v;
}

void main() {
    float aspect = resolution.x / resolution.y;
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 orb = vec2(0.5 * aspect, 0.26);
    float d = length(p - orb);

    vec3 nightSky = vec3(0.22, 0.42, 0.85);
    vec3 daySky = vec3(1.0, 0.72, 0.42);
    vec3 sky = mix(mix(nightSky, daySky, day), tint.rgb, 0.18);

    // Сяйво світила: широке і тьмяніше під хмарами
    float veil = 1.0 - cloud * 0.55;
    float glow = (exp(-d * 3.0) * 0.85 + exp(-d * 9.0) * 0.6) * veil;
    vec3 col = sky * glow;
    float alpha = glow;

    // Зорі вночі, де небо чисте
    vec2 cell = floor(uv * resolution / 3.0);
    float star = step(0.9965, hash(cell)) * (1.0 - day) * (1.0 - cloud) * (0.5 + 0.5 * sin(time * 2.0 + hash(cell + 3.1) * 40.0));
    col += vec3(star);
    alpha += star;

    // Диск: місяць білий і чіткий, сонце -- м'якше й тепліше
    float r = mix(0.034, 0.05, day);
    float disk = smoothstep(r + 0.004, r - 0.004, d) * (1.0 - cloud * 0.6);
    col = mix(col, mix(vec3(1.0), vec3(1.0, 0.95, 0.85), day), disk);
    alpha = max(alpha, disk);

    // Хмари: пливуть, підсвічені світилом знизу
    vec2 cp = vec2(p.x * 1.6 + time * 0.012, p.y * 3.2);
    float shape = fbm(cp + fbm(cp * 0.7 + time * 0.006) * 0.8);
    float mask = smoothstep(0.62 - cloud * 0.32, 0.9 - cloud * 0.2, shape) * cloud;
    mask *= smoothstep(0.95, 0.35, uv.y) * smoothstep(0.0, 0.15, uv.y);
    vec3 lit = mix(vec3(0.1, 0.12, 0.16), sky * 1.3 + 0.15, clamp(exp(-d * 2.4) * 1.4, 0.0, 1.0));
    col = mix(col, lit, mask * 0.9);
    alpha = max(alpha, mask * 0.85);

    // Туман: рівна пелена донизу
    float mist = fog * smoothstep(0.25, 0.85, uv.y) * (0.45 + 0.25 * fbm(vec2(p.x * 2.0 + time * 0.03, uv.y * 4.0)));
    col = mix(col, vec3(0.55, 0.58, 0.64) * (0.4 + glow), mist);
    alpha = max(alpha, mist);

    // Дощ: косі риски
    vec2 rp = vec2(p.x * 90.0 + uv.y * 18.0, uv.y);
    float lane = floor(rp.x);
    float drop = fract(uv.y * 3.0 - time * (1.6 + hash(vec2(lane, 1.0))) + hash(vec2(lane, 7.0)));
    float streak = smoothstep(0.0, 0.02, drop) * smoothstep(0.3, 0.04, drop) * smoothstep(0.5, 0.1, abs(fract(rp.x) - 0.5) * 2.0 - 0.4);
    streak *= step(0.55, hash(vec2(lane, 3.0))) * rain * 0.55;
    col += vec3(0.75, 0.82, 0.95) * streak;
    alpha += streak;

    // Сніг: пластівці, що гойдаються
    for (int k = 0; k < 2; k++) {
        float s = 22.0 + float(k) * 14.0;
        vec2 sp = uv * vec2(aspect, 1.0) * s + vec2(sin(time * 0.6 + uv.y * 6.0 + float(k)) * 0.6, -time * (1.2 + float(k) * 0.5));
        vec2 id = floor(sp), f = fract(sp) - 0.5;
        vec2 off = vec2(hash(id), hash(id + 5.0)) - 0.5;
        float flake = smoothstep(0.09, 0.02, length(f - off * 0.6)) * step(0.6, hash(id + 9.0)) * snow;
        col += vec3(flake);
        alpha += flake * 0.9;
    }

    // Гроза: рідкісний спалах крізь хмари
    float beat = floor(time * 1.7);
    float flash = storm * step(0.93, hash(vec2(beat, 2.0))) * exp(-fract(time * 1.7) * 6.0);
    col += vec3(0.8, 0.82, 1.0) * flash * (0.3 + mask);
    alpha += flash * 0.4;

    // Краї тануть: еліпс навколо світила
    vec2 e = (uv - vec2(0.5, 0.42)) / vec2(0.5, 0.58);
    float fade = smoothstep(1.0, 0.45, length(e));
    alpha = clamp(alpha, 0.0, 1.0) * fade;
    fragColor = vec4(min(col, vec3(1.0)) * fade, alpha) * qt_Opacity;
}
