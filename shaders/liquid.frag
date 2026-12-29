#version 460 core
// Water in a tiled pool, seen through its front glass. One pass:
// wall and painted digits, bent and tinted where the water covers them.
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;     // seconds of ripple
uniform float uFlow;     // 0 still, 1 rippling
uniform float uSurface;  // resting surface, px from the top
uniform float uSlope;    // rise across the width, left side up
uniform vec4 uModes;     // standing waves, fractions of the width
uniform float uTile;     // tile size in px
uniform float uDark;     // 1 for the dark theme
uniform vec3 uWall;
uniform vec3 uInk;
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

// The net of light on a pool floor: three turned cell layers, bright where
// cells meet.
float caustic(vec2 p, float t) {
  mat3 m = mat3(-2.0, -1.0, 2.0, 3.0, -2.0, 1.0, 1.0, 2.0, 2.0);
  vec3 a = vec3(p * 0.62, t * 0.16) * m;
  vec3 b = a * m * 0.4;
  vec3 c = b * m * 0.3;
  float d = min(min(length(0.5 - fract(a)), length(0.5 - fract(b))),
                length(0.5 - fract(c)));
  return clamp(pow(d, 6.0) * 34.0, 0.0, 1.6);
}

// Same formula as WaterPhysics.heightAt. z is 0 at the front glass and 1 at
// the back wall, which sits higher because we look slightly down on the water.
float surfaceAt(float x, float z) {
  float u = x / uSize.x;
  float h = -uSlope * (u - 0.5) + uModes.x * cos(PI * u) +
            uModes.y * cos(2.0 * PI * u) + uModes.z * cos(3.0 * PI * u) +
            uModes.w * cos(4.0 * PI * u);
  float ripple = 1.6 * sin(u * 9.0 + uTime * 1.7 + z * 2.6) +
                 sin(u * 17.0 - uTime * 2.3 + z * 4.1);
  return uSurface - h * uSize.x - ripple * mix(0.35, 1.0, uFlow) - z * 32.0;
}

vec3 tiles(vec2 p) {
  vec2 g = p / uTile;
  vec2 id = floor(g);
  vec2 f = fract(g);
  vec2 q = f * uTile;
  float e = min(min(q.x, uTile - q.x), min(q.y, uTile - q.y));
  vec3 c = uWall * (0.95 + 0.08 * hash(id));
  // every tile is set at its own slight angle, so each catches light alone
  vec2 lean = vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5;
  c *= 1.0 + mix(0.07, 0.22, uDark) * dot(f - 0.5, lean * 2.0 + vec2(-0.5, -0.7));
  float bevel = smoothstep(3.4, 1.6, e) * smoothstep(0.9, 1.6, e);
  c += mix(0.10, 0.07, uDark) * bevel * smoothstep(0.7, 0.0, f.y);
  vec3 grout = uWall * mix(0.80, 0.50, uDark);
  return mix(grout, c, smoothstep(0.7, 1.7, e)) * mix(1.05, 0.92, p.y / uSize.y);
}

// wall with the digits painted on it; the glaze shows through the paint
vec3 back(vec2 p) {
  vec3 c = tiles(p);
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
vec3 dryWall(vec2 p, float rear) {
  float d = max(rear - p.y, 0.0);
  vec3 col = back(p);
  col += uShallow * caustic(vec2(p.x * 0.012, p.y * 0.007 + 1.0), uTime) *
         mix(0.16, 0.10, uDark) * exp(-d / 90.0);
  return col * (1.0 - 0.10 * exp(-d / 9.0));
}

// the surface itself, seen from above
vec3 waterTop(vec2 p, float rear, float front, vec3 absorb) {
  float z = clamp((front - p.y) / (front - rear), 0.0, 1.0);
  float bump = 0.13 * cos(p.x * 0.045 + uTime * 1.1 + z * 2.5) +
               0.10 * cos(p.x * 0.083 - uTime * 1.6 + z * 4.0) +
               0.06 * cos(p.x * 0.151 + uTime * 2.1 - z * 3.0);
  vec3 sky = mix(mix(uWall, vec3(1), 0.55), mix(uWall, uShallow, 0.45), uDark);
  vec3 through = back(p + vec2(bump * 26.0, 18.0 * (1.0 - z))) *
                 exp(-absorb * 0.35) + uShallow * 0.12;
  vec3 mirror = mix(sky, back(vec2(p.x + bump * 36.0, 2.0 * rear - p.y - 4.0)), 0.55);
  vec3 col = mix(through, mirror, clamp(mix(0.20, 0.78, pow(z, 1.4)) + bump * 0.7, 0.0, 1.0));
  // glints: long and soft, fading at both edges of the band
  col += mix(uShallow, vec3(1), 0.75) * smoothstep(0.13, 0.29, bump) *
         4.0 * z * (1.0 - z) * mix(0.55, 0.35, uDark);
  return col * (1.0 - 0.20 * smoothstep(0.88, 1.0, z));
}

vec3 underWater(vec2 p, float front, float edge, vec3 absorb) {
  float depth = max(p.y - front, 0.0);
  vec2 n = vec2(noise(p * 0.020 + vec2(uTime * 0.25, 0.0)),
                noise(p * 0.024 + vec2(4.0, uTime * 0.2))) - 0.5;
  vec2 bend = n * 12.0 + 2.0 * exp(-depth / 420.0) *
      vec2(sin(p.y * 0.055 + uTime * 1.3), cos(p.x * 0.045 - uTime * 1.1));
  vec2 r = p + bend;
  r.x = (r.x - uSize.x * 0.5) * 0.97 + uSize.x * 0.5;  // water magnifies
  r.y -= 7.0 * smoothstep(0.0, 30.0, depth);

  // The light comes through the surface, so its net rises and leans with it.
  vec2 lit = vec2(r.x + uSlope * depth * 0.7, r.y - uSurface * 0.7);
  float net = caustic(lit * vec2(0.0085, 0.0100) + n * 0.10, uTime);
  float fade = 0.35 + 0.65 * exp(-depth / 520.0);
  vec3 bottom = back(r);
  bottom *= 0.86 + 0.50 * net * fade;
  bottom += uShallow * net * fade * 0.20 * uDark;

  float path = 0.30 + depth / mix(900.0, 1500.0, uDark);
  vec3 col = bottom * exp(-absorb * path * mix(0.95, 0.65, uDark));
  col += uShallow * (1.0 - exp(-path * 0.9)) * mix(0.30, 0.52, uDark) *
         mix(1.0, 0.45, clamp(depth / 700.0, 0.0, 1.0));

  // shafts of light falling from the surface
  float s = p.x + depth * 0.32;
  float shaft = noise(vec2(s * 0.030 + uTime * 0.05, uTime * 0.13)) *
                noise(vec2(s * 0.075 - uTime * 0.07, 3.0));
  col += uShallow * smoothstep(0.18, 0.62, shaft) * 0.26 * exp(-depth / 210.0);

  col += mix(uShallow, vec3(1), 0.6) * bubbles(p) * 0.45 * step(8.0, depth);
  col *= 1.0 - 0.30 * exp(-edge / 16.0);

  col *= 1.0 - 0.42 * exp(-depth / 3.2);  // dark line under the surface
  col += mix(uShallow, vec3(1), 0.7) * 0.75 * smoothstep(1.9, 0.2, depth);
  col += uShallow * 0.22 * exp(-depth / 26.0);
  return col;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float edge = min(p.x, uSize.x - p.x);
  float climb = 9.0 * exp(-edge / 7.0);  // water climbs the glass at the sides
  float front = surfaceAt(p.x, 0.0) - climb;
  float rear = surfaceAt(p.x, 1.0) - climb * 0.4;
  vec3 absorb = -log(clamp(uDeep, 0.03, 0.97));

  // Each part is only worked out where it shows, plus a sliver at the borders
  // to blend them smoothly.
  const float SOFT = 0.5;
  vec3 col = vec3(0);
  if (p.y < rear + SOFT) col = dryWall(p, rear);
  if (p.y > rear - SOFT && p.y < front + SOFT) {
    col = mix(col, waterTop(p, rear, front, absorb),
              smoothstep(rear - SOFT, rear + SOFT, p.y));
  }
  if (p.y > front - SOFT) {
    col = mix(col, underWater(p, front, edge, absorb),
              smoothstep(front - SOFT, front + SOFT, p.y));
  }

  // Too bright to show: keep the hue and move toward white, instead of
  // clipping one channel at a time, which tints highlights pink.
  float peak = max(col.r, max(col.g, col.b));
  if (peak > 1.0) col = mix(col / peak, vec3(1), min((peak - 1.0) * 0.8, 0.7));

  col += (hash(p) - 0.5) / 160.0;  // dither, against banding
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
