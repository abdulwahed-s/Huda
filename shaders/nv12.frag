#version 460 core

#include <flutter/runtime_effect.glsl>


uniform vec2 uSize;
uniform float uFlip;
uniform float uStrength;
uniform float uTop;
uniform float uWhole;
uniform sampler2D uFrame;
uniform sampler2D uGrain;

out vec4 fragColor;

vec3 softLight(vec3 d, vec3 s) {
  vec3 more = mix(((16.0 * d - 12.0) * d + 4.0) * d, sqrt(d), step(0.25, d));
  return mix(d - (1.0 - 2.0 * s) * d * (1.0 - d), d + (2.0 * s - 1.0) * (more - d), step(0.5, s));
}

vec3 at(vec2 p) {
  vec2 uv = (p + 0.5) / uSize;
  if (uFlip > 0.5) uv.y = 1.0 - uv.y;
  vec3 d = texture(uFrame, uv).rgb;
  if (uStrength > 0.0) {
    vec3 s = texture(uGrain, (p + vec2(0.5, 0.5 + uTop)) / vec2(uSize.x, uWhole)).rgb;
    d = mix(d, softLight(d, s), uStrength);
  }
  return floor(d * 255.0 + 0.5);
}

float luma(vec2 p) {
  return floor((dot(at(p), vec3(11966.0, 40254.0, 4064.0)) + 32768.0) / 65536.0) + 16.0;
}

vec2 chroma(vec2 cell) {
  vec2 p = cell * 2.0;
  vec3 c = at(p) + at(p + vec2(1.0, 0.0)) + at(p + vec2(0.0, 1.0)) + at(p + vec2(1.0, 1.0));
  vec2 uv = vec2(dot(c, vec3(-6596.0, -22189.0, 28785.0)), dot(c, vec3(28785.0, -26145.0, -2640.0)));
  return clamp(floor((uv + 131072.0) / 262144.0) + 128.0, 16.0, 240.0);
}

void main() {
  vec2 o = floor(FlutterFragCoord().xy);
  vec4 four;
  if (o.y < uSize.y) {
    vec2 p = vec2(o.x * 4.0, o.y);
    four = vec4(luma(p), luma(p + vec2(1.0, 0.0)), luma(p + vec2(2.0, 0.0)), luma(p + vec2(3.0, 0.0)));
  } else {
    vec2 cell = vec2(o.x * 2.0, o.y - uSize.y);
    four = vec4(chroma(cell), chroma(cell + vec2(1.0, 0.0)));
  }
  fragColor = four / 255.0;
}
