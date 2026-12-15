#version 440
// Силует зоряної системи для «Орбіти» під halley (modules/halley/Orbit.qml): світна зоря
// свого типу на прозорому тлі. kind: 0 Сонце, 1 червоний карлик, 2 подвійна, 3 потрійна,
// 4 чорна діра з диском, 5 пульсар, 6 планетарна туманність, 7 протопланетний диск,
// 8 звичайна зоря, 9 надгігант.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float kind;
    float lit; // 0..1 -- наведено/вибрано, трохи яскравіше
    vec4 tint;
};

vec3 col = vec3(0.0);
float cover = 0.0; // непрозорість (для чорної діри), світіння додається окремо

void glow(vec2 p, vec2 c, float r, vec3 tone, float k) {
    float d = length(p - c);
    col += tone * exp(-d * d / (r * r)) * k;
}

// Диск зорі: біле ядро, колір до краю, м'який край, ореол
void star(vec2 p, vec2 c, float r, vec3 tone) {
    float d = length(p - c);
    float body = 1.0 - smoothstep(r * 0.92, r * 1.04, d);
    vec3 face = mix(vec3(1.0), tone, smoothstep(0.0, r * 0.75, d)) * (1.0 - 0.25 * smoothstep(r * 0.4, r, d));
    col = mix(col, face, body);
    cover = max(cover, body);
    glow(p, c, r * 1.9, tone, 0.45);
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0;
    p.y = -p.y;
    vec3 t = tint.rgb;
    int k = int(kind + 0.5);

    if (k == 0) {
        glow(p, vec2(0.0), 0.55, t, 0.22);
        star(p, vec2(0.0), 0.2, t);
    } else if (k == 1) {
        star(p, vec2(0.0), 0.11, t);
    } else if (k == 2) {
        float a = time * 0.4;
        vec2 o = vec2(cos(a), sin(a)) * 0.15;
        star(p, -o * 0.4, 0.13, t);
        star(p, o, 0.065, vec3(1.0, 0.36, 0.16));
    } else if (k == 3) {
        star(p, vec2(-0.09, 0.0), 0.14, t);
        star(p, vec2(0.13, -0.05), 0.09, vec3(1.0, 0.67, 0.4));
        star(p, vec2(0.22, 0.24), 0.035, vec3(1.0, 0.33, 0.15));
    } else if (k == 4) {
        // диск акреції -- нахилений еліпс, задня половина ховається за діру
        vec2 q = vec2(p.x, p.y * 3.2);
        float r = length(q);
        float ring = exp(-pow((r - 0.3) / 0.06, 2.0)) * (0.6 + 0.4 * sin(atan(q.y, q.x) * 3.0 - time * 2.0));
        vec3 hot = vec3(1.0, 0.62, 0.3);
        col += hot * ring * 0.9;
        glow(p, vec2(0.0), 0.5, t, 0.12);
        float hole = 1.0 - smoothstep(0.11, 0.125, length(p));
        float front = step(p.y, 0.0) * ring; // передня половина диска -- поверх діри
        col = mix(col, vec3(0.0), hole * (1.0 - front));
        cover = max(cover, hole);
        col += vec3(1.0, 0.85, 0.6) * exp(-pow((length(p) - 0.13) / 0.012, 2.0)) * 0.7; // фотонне кільце
    } else if (k == 5) {
        float a = time * 1.2;
        vec2 dir = vec2(cos(a), sin(a));
        float along = dot(p, dir), across = abs(dot(p, vec2(-dir.y, dir.x)));
        col += t * exp(-across * across / 0.0012) * exp(-abs(along) * 2.2) * 0.9;
        star(p, vec2(0.0), 0.075, t);
    } else if (k == 6) {
        vec2 q = vec2(p.x, p.y * 1.25);
        float r = length(q);
        float shell = exp(-pow((r - 0.32) / 0.09, 2.0));
        col += mix(vec3(0.44, 0.88, 0.82), vec3(0.78, 0.48, 0.87), smoothstep(0.24, 0.42, r)) * shell * 0.75;
        col += vec3(0.3, 0.7, 0.75) * (1.0 - smoothstep(0.0, 0.3, r)) * 0.15;
        star(p, vec2(0.0), 0.04, vec3(0.9, 0.96, 1.0));
    } else if (k == 7) {
        float r = length(p);
        float bands = 0.55 + 0.45 * sin(r * 70.0 - time * 0.3);
        float gaps = (1.0 - 0.8 * exp(-pow((r - 0.22) / 0.025, 2.0))) * (1.0 - 0.8 * exp(-pow((r - 0.38) / 0.03, 2.0)));
        col += t * bands * gaps * smoothstep(0.62, 0.15, r) * smoothstep(0.06, 0.14, r) * 0.55;
        star(p, vec2(0.0), 0.1, t);
    } else if (k == 9) {
        glow(p, vec2(0.0), 0.6, t, 0.25);
        star(p, vec2(0.0), 0.3, t);
    } else {
        star(p, vec2(0.0), 0.15, t);
    }

    col *= 1.0 + lit * 0.25;
    // ореоли гаснуть до краю квадрата, інакше видно його межу
    col *= 1.0 - smoothstep(0.55, 0.95, length(p));
    // Premultiplied: світіння -- адитивне з власною альфою, диск і діра -- непрозорі
    float a = clamp(max(cover, max(col.r, max(col.g, col.b))), 0.0, 1.0);
    fragColor = vec4(min(col, vec3(1.0)), a) * qt_Opacity;
}
