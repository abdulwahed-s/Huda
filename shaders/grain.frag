#version 460 core

#include <flutter/runtime_effect.glsl>


uniform vec2 uSize;
uniform float uFlip;
uniform float uStrength;
uniform sampler2D uFrame;
uniform sampler2D uGrain;

out vec4 fragColor;

vec3 softLight(vec3 d, vec3 s) {
  vec3 more = mix(((16.0 * d - 12.0) * d + 4.0) * d, sqrt(d), step(0.25, d));
  return mix(d - (1.0 - 2.0 * s) * d * (1.0 - d), d + (2.0 * s - 1.0) * (more - d), step(0.5, s));
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  if (uFlip > 0.5) uv.y = 1.0 - uv.y;
  vec4 c = texture(uFrame, uv);
  vec3 d = c.rgb / max(c.a, 0.001);
  vec3 s = texture(uGrain, uv).rgb;
  fragColor = vec4(mix(d, softLight(d, s), uStrength) * c.a, c.a);
}
