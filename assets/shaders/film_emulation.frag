#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;          // viewport size in pixels
uniform sampler2D uFrame;    // camera frame to be styled (provided by AnimatedSampler)
uniform sampler2D uLut;      // HaldCLUT PNG (1728x1728, level 12)

out vec4 fragColor;

const float kLevel = 12.0;
const float kCube = 144.0;      // kLevel * kLevel
const float kAtlas = 1728.0;    // kCube * kLevel

vec3 sampleHald(vec3 rgb) {
  // Clamp to avoid sampling outside the LUT
  vec3 c = clamp(rgb, 0.0, 1.0);

  // Map blue channel to a slice index in [0, cube_size - 1]
  float bIndex = c.b * (kCube - 1.0);
  float bLow = floor(bIndex);
  float bHigh = min(bLow + 1.0, kCube - 1.0);
  float bFrac = bIndex - bLow;

  // Standard HaldCLUT layout: i = B·cube² + G·cube + R, unrolled into a
  // row-major atlas of width `cube * level`. Coordinates:
  //   atlas_x = (G % level) * cube + R
  //   atlas_y = B * level + (G / level)   (B selects a block of `level` rows;
  //                                        G's high bits choose the row in it)
  float rIdx = floor(c.r * (kCube - 1.0) + 0.5);
  float gIdx = floor(c.g * (kCube - 1.0) + 0.5);

  float xPix = mod(gIdx, kLevel) * kCube + rIdx;
  float yPixLow  = bLow  * kLevel + floor(gIdx / kLevel);
  float yPixHigh = bHigh * kLevel + floor(gIdx / kLevel);

  float xUv     = (xPix     + 0.5) / kAtlas;
  float yUvLow  = (yPixLow  + 0.5) / kAtlas;
  float yUvHigh = (yPixHigh + 0.5) / kAtlas;

  vec3 low  = texture(uLut, vec2(xUv, yUvLow)).rgb;
  vec3 high = texture(uLut, vec2(xUv, yUvHigh)).rgb;
  return mix(low, high, bFrac);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 src = texture(uFrame, uv);
  vec3 styled = sampleHald(src.rgb);
  fragColor = vec4(styled, src.a);
}
