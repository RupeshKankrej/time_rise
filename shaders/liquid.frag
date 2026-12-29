#version 460 core
// Water in a glass tank against a sunlit wall. One pass:
// wall and painted digits, bent and tinted where the water covers them.
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;     // seconds of ripple
uniform float uFlow;     // 0 still, 1 rippling
uniform float uSurface;  // resting surface, px from the top
uniform float uSlope;    // rise across the width, left side up
uniform vec4 uModes;     // standing waves, fractions of the width
uniform float uDark;     // 1 for the dark theme
uniform vec3 uWall;
uniform vec3 uInk;
uniform vec3 uWetInk;
uniform vec3 uShallow;
uniform vec3 uDeep;
uniform sampler2D uDigits;

out vec4 fragColor;

const float PI = 3.14159265;

float hash(vec2 p) {
  p = fract(p * vec2(0.12334, 0.45621));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
             mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Light focused by the ripples above, as it lands on the wall. Each ripple
// bends the light sideways; where neighbouring rays cross, the area they cover
// shrinks and the light gets bright. focus is how far the light has travelled:
// 0 is even light, about 1 is sharp lines.
float lightNet(vec2 p, float focus, float t) {
  const mat2 turn = mat2(-0.737, 0.676, -0.676, -0.737);
  float bendBy = 0.36 * focus;
  vec2 dir = vec2(0.966, 0.259);
  float k = 0.030;
  vec2 q = p;
  for (int i = 0; i < 6; i++) {
    q -= dir * (bendBy / k) * cos(dot(p, dir) * k + t * (0.55 + 9.0 * k) + float(i) * 1.9);
    dir = turn * dir;
    k *= 1.27;
  }
  dir = vec2(0.966, 0.259);
  k = 0.030;
  float xx = 1.0, yy = 1.0, xy = 0.0;
  for (int i = 0; i < 6; i++) {
    float h = bendBy * sin(dot(q, dir) * k + t * (0.55 + 9.0 * k) + float(i) * 1.9);
    xx -= h * dir.x * dir.x;
    yy -= h * dir.y * dir.y;
    xy -= h * dir.x * dir.y;
    dir = turn * dir;
    k *= 1.27;
  }
  float gathered = 1.0 / (abs(xx * yy - xy * xy) + 0.16);
  return clamp((gathered - 0.55) * 0.30, 0.0, 1.5);
}

// Same formula as WaterPhysics.heightAt, plus small ripples.
float surfaceAt(float x) {
  float u = x / uSize.x;
  float h = -uSlope * (u - 0.5) + uModes.x * cos(PI * u) +
            uModes.y * cos(2.0 * PI * u) + uModes.z * cos(3.0 * PI * u) +
            uModes.w * cos(4.0 * PI * u);
  float ripple = 1.5 * sin(u * 8.0 + uTime * 1.5) +
                 0.8 * sin(u * 19.0 - uTime * 2.4) +
                 0.4 * sin(u * 43.0 + uTime * 3.9);
  return uSurface - h * uSize.x - ripple * mix(0.35, 1.0, uFlow);
}

// Plain wall with daylight from the top left, crossed by soft window bars.
vec3 wall(vec2 p) {
  vec2 fromLight = (p - uSize * vec2(0.18, 0.12)) / (uSize * vec2(1.3, 1.0));
  float light = smoothstep(1.25, -0.1, length(fromLight));
  vec3 c = uWall * mix(mix(0.84, 0.70, uDark), mix(1.06, 1.55, uDark), light);
  // the same few bars on any screen, not more on a bigger one
  float across = (p.x * 0.8 + p.y * 0.42) * 860.0 / max(uSize.x, uSize.y);
  float bars = smoothstep(0.0, 34.0, abs(mod(across, 230.0) - 115.0) - 7.0);
  return c * mix(mix(0.93, 0.80, uDark), 1.02, bars);
}

// wall with the digits painted on it; its light falls on the paint too
vec3 back(vec2 p) {
  vec3 c = wall(p);
  vec2 uv = p / uSize;
  if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return c;
  float paint = texture(uDigits, uv).a;
  float shade = dot(c, vec3(1)) / max(dot(uWall, vec3(1)), 0.01);
  return mix(c, uInk * mix(0.86, 1.0, clamp(shade, 0.0, 1.0)), paint);
}

// light caught on the rims of rising bubbles
float bubbles(vec2 p) {
  float light = 0.0;
  for (int i = 0; i < 9; i++) {
    float k = float(i);
    float r = 1.2 + 2.8 * pow(hash(vec2(k, 2.0) * 7.3), 2.0);
    float span = uSize.y + 60.0;
    float x = hash(vec2(k, 9.0) * 5.1) * uSize.x + sin(uTime * 1.4 + k * 2.0) * 4.0;
    float y = mod(hash(vec2(k, 5.0) * 3.7) * span - uTime * (16.0 + r * 9.0), span);
    float d = length(p - vec2(x, y));
    light += smoothstep(r, r - 0.8, d) * smoothstep(r * 0.4, r, d);
    light += smoothstep(r * 0.4, 0.0, length(p - vec2(x - r * 0.35, y - r * 0.4)));
  }
  return light;
}

// dry wall, with light thrown up from the water
vec3 dryWall(vec2 p, float surface) {
  float d = max(surface - p.y, 0.0);
  vec3 col = back(p);
  col += uShallow * lightNet(vec2(p.x, d * 0.45), 0.8, uTime) *
         mix(0.16, 0.10, uDark) * exp(-d / 70.0);
  return col * (1.0 - 0.10 * exp(-d / 9.0));
}

vec3 underWater(vec2 p, float surface, float edge) {
  float depth = max(p.y - surface, 0.0);
  vec2 n = vec2(noise(p * 0.020 + vec2(uTime * 0.25, 0.0)),
                noise(p * 0.024 + vec2(4.0, uTime * 0.2))) - 0.5;
  // Glass on one side, wall on the other: things shift and swell a little,
  // most just below the moving surface.
  float stir = 0.35 + 0.65 * exp(-depth / 60.0);
  vec2 bend = n * 9.0 * stir + stir *
      vec2(1.6 * sin(p.y * 0.045 + uTime * 1.3), 1.2 * cos(p.x * 0.040 - uTime * 1.1));
  vec2 r = p + bend;
  r.x = (r.x - uSize.x * 0.5) * 0.97 + uSize.x * 0.5;  // water magnifies
  r.y -= 7.0 * smoothstep(0.0, 30.0, depth);

  // Light comes in through the surface, so the net hangs from it: soft at
  // first, sharp a little way down, then washed out in the deep.
  vec2 lit = vec2(r.x + uSlope * depth * 0.7, (r.y - uSurface) * 0.62);
  float focus = 0.35 + 0.65 * (1.0 - exp(-depth / 90.0));
  float net = lightNet(lit, focus, uTime);
  float fade = 0.12 + 0.88 * exp(-depth / 260.0);

  vec3 col = mix(uShallow, uDeep, smoothstep(0.0, uSize.y * 0.85, depth));
  float shade = dot(wall(r), vec3(1)) / dot(uWall, vec3(1));
  col *= mix(1.0, shade, 0.45) * (0.93 + 0.30 * net * fade);
  col += uShallow * net * fade * 0.32;

  // shafts of light falling from the surface
  float s = p.x + depth * 0.32;
  float shaft = noise(vec2(s * 0.030 + uTime * 0.18, uTime * 0.26)) *
                noise(vec2(s * 0.075 - uTime * 0.22, 3.0));
  col += uShallow * smoothstep(0.18, 0.62, shaft) * 0.32 * exp(-depth / 300.0);

  // The paint turns pale under water, so the water can be deep in colour.
  vec2 uv = r / uSize;
  float paint = uv.y < 1.0 && uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 ? texture(uDigits, uv).a : 0.0;
  col = mix(col, mix(uWetInk * (0.96 + 0.08 * net * fade), col, 0.03 + 0.05 * depth / uSize.y), paint);

  col += mix(uShallow, vec3(1), 0.6) * bubbles(p) * 0.45 * step(8.0, depth);
  col *= 1.0 - 0.30 * exp(-edge / 16.0);

  col *= 1.0 - 0.42 * exp(-depth / 3.2);  // dark line under the surface
  col += mix(uShallow, vec3(1), 0.7) * 0.75 * smoothstep(1.9, 0.2, depth);
  col += uShallow * 0.12 * exp(-depth / 26.0);
  return col;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float edge = min(p.x, uSize.x - p.x);
  float climb = 6.0 * exp(-edge / 7.0);  // water climbs the glass at the sides
  float surface = surfaceAt(p.x) - climb;

  // Blended over a pixel, so the surface line is smooth.
  float wet = smoothstep(surface - 0.5, surface + 0.5, p.y);
  vec3 col = vec3(0);
  if (wet < 1.0) col = dryWall(p, surface);
  if (wet > 0.0) col = mix(col, underWater(p, surface, edge), wet);

  // Too bright to show: keep the hue and move toward white, instead of
  // clipping one channel at a time, which tints highlights pink.
  float peak = max(col.r, max(col.g, col.b));
  if (peak > 1.0) col = mix(col / peak, vec3(1), min((peak - 1.0) * 0.8, 0.7));

  col += (hash(p) - 0.5) / 160.0;  // dither, against banding
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
