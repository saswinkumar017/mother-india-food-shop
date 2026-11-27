"use client";

import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { useTexture } from "@react-three/drei";
import { useEffect, useMemo } from "react";
import * as THREE from "three";

const vertex = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`;

const fragment = /* glsl */ `
  uniform sampler2D uFrom;
  uniform sampler2D uTo;
  uniform float uProgress;
  uniform float uTime;
  varying vec2 vUv;

  float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
  }

  float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
  }

  float fbm(vec2 p) {
    float value = 0.0;
    float amplitude = 0.5;
    for (int i = 0; i < 4; i++) {
      value += amplitude * noise(p);
      p *= 2.03;
      amplitude *= 0.5;
    }
    return value;
  }

  void main() {
    float grain = fbm(vUv * 3.2 + vec2(uTime * 0.03, 0.0));
    float p = smoothstep(0.0, 1.0, uProgress);
    vec2 fromUv = clamp(vUv + vec2(grain * 0.28 * p, 0.0), 0.0, 1.0);
    vec2 toUv = clamp(vUv - vec2(grain * 0.28 * (1.0 - p), 0.0), 0.0, 1.0);
    vec4 from = texture2D(uFrom, fromUv);
    vec4 to = texture2D(uTo, toUv);
    gl_FragColor = mix(from, to, p);
  }
`;

const uniforms = {
  uFrom: { value: null as THREE.Texture | null },
  uTo: { value: null as THREE.Texture | null },
  uProgress: { value: 1 },
  uTime: { value: 0 },
};

const displacementState = { index: 0 };

function DisplacedPhoto({ images, active }: { images: string[]; active: number }) {
  const textures = useTexture(images) as THREE.Texture[];
  const viewport = useThree((state) => state.viewport);
  const material = useMemo(() => new THREE.ShaderMaterial({
    vertexShader: vertex,
    fragmentShader: fragment,
    uniforms,
    transparent: false,
  }), []);
  useEffect(() => {
    if (displacementState.index === active) return;
    uniforms.uFrom.value = textures[displacementState.index];
    uniforms.uTo.value = textures[active];
    uniforms.uProgress.value = 0;
    displacementState.index = active;
  }, [active, textures]);

  useEffect(() => {
    uniforms.uFrom.value = textures[0];
    uniforms.uTo.value = textures[0];
  }, [textures]);

  useFrame((_, delta) => {
    uniforms.uTime.value += delta;
    if (uniforms.uProgress.value < 1) {
      uniforms.uProgress.value = Math.min(1, uniforms.uProgress.value + delta * 1.4);
    }
  });

  return (
    <mesh scale={[viewport.width, viewport.height, 1]} material={material}>
      <planeGeometry args={[1, 1]} />
    </mesh>
  );
}

export default function DisplacementGallery({ images, active }: { images: string[]; active: number }) {
  return (
    <Canvas orthographic camera={{ position: [0, 0, 5], zoom: 1 }} dpr={[1, 1.5]} gl={{ antialias: false }} style={{ position: "absolute", inset: 0 }}>
      <DisplacedPhoto images={images} active={active} />
    </Canvas>
  );
}
