"use client";

import { Canvas, useFrame } from "@react-three/fiber";
import { Float, MeshDistortMaterial, Sparkles } from "@react-three/drei";
import { useMemo, useRef } from "react";
import * as THREE from "three";

const steamVertex = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`;

const steamFragment = /* glsl */ `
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
    for (int i = 0; i < 5; i++) {
      value += amplitude * noise(p);
      p = p * 2.02 + 11.7;
      amplitude *= 0.5;
    }
    return value;
  }

  void main() {
    vec2 uv = vUv;
    float drift = fbm(vec2(uv.x * 2.4, uv.y * 1.6 - uTime * 0.055));
    float curl = fbm(vec2(uv.x * 4.2 + drift * 1.8, uv.y * 3.0 - uTime * 0.09));
    float wisp = smoothstep(0.38, 0.86, curl) * smoothstep(1.0, 0.15, uv.y);
    vec3 warm = vec3(0.90, 0.64, 0.11);
    vec3 deep = vec3(0.65, 0.07, 0.12);
    vec3 colour = mix(deep, warm, curl);
    gl_FragColor = vec4(colour, wisp * 0.22);
  }
`;

const steamUniforms = { uTime: { value: 0 } };

function Steam() {
  const material = useMemo(() => new THREE.ShaderMaterial({
    vertexShader: steamVertex,
    fragmentShader: steamFragment,
    uniforms: steamUniforms,
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
  }), []);
  useFrame((_, delta) => {
    steamUniforms.uTime.value += delta;
  });
  return <mesh position={[0, 0, -4.5]} material={material}><planeGeometry args={[16, 10]} /></mesh>;
}

function Sweet({ position, color, scale, speed }: { position: [number, number, number]; color: string; scale: number; speed: number }) {
  const mesh = useRef<THREE.Mesh>(null);
  const geometry = useMemo(() => new THREE.IcosahedronGeometry(scale, 4), [scale]);
  useFrame((_, delta) => {
    if (mesh.current) {
      mesh.current.rotation.y += delta * speed;
      mesh.current.rotation.x += delta * speed * 0.35;
    }
  });
  return (
    <Float speed={1.4} rotationIntensity={0.5} floatIntensity={1.1}>
      <mesh ref={mesh} position={position} geometry={geometry}>
        <MeshDistortMaterial color={color} speed={1.6} distort={0.32} radius={1.05} metalness={0.55} roughness={0.28} emissive={color} emissiveIntensity={0.12} />
      </mesh>
    </Float>
  );
}

function PointerLight() {
  const light = useRef<THREE.PointLight>(null);
  useFrame(({ pointer }) => {
    if (light.current) {
      light.current.position.x += (pointer.x * 6 - light.current.position.x) * 0.04;
      light.current.position.y += (pointer.y * 4 - light.current.position.y) * 0.04;
    }
  });
  return <pointLight ref={light} position={[0, 0, 3]} intensity={48} color="#ffd98a" distance={12} />;
}

export default function SweetScene() {
  return (
    <Canvas camera={{ position: [0, 0, 7], fov: 50 }} dpr={[1, 1.5]} gl={{ antialias: true, alpha: true }} style={{ pointerEvents: "none" }}>
      <ambientLight intensity={0.5} />
      <directionalLight position={[4, 5, 6]} intensity={2.2} color="#fff3d0" />
      <pointLight position={[-5, -2, 4]} intensity={40} color="#a5121f" distance={14} />
      <PointerLight />
      <Steam />
      <Sweet position={[-2.9, 1.25, -1]} color="#e6a41c" scale={0.72} speed={0.18} />
      <Sweet position={[2.7, 1.5, -2]} color="#b81525" scale={0.58} speed={-0.22} />
      <Sweet position={[3.5, -1.7, -1]} color="#e6a41c" scale={0.42} speed={0.26} />
      <Sweet position={[-3.3, -1.9, -2]} color="#d9911a" scale={0.5} speed={-0.16} />
      <Sweet position={[0.6, -2.5, -3]} color="#a5121f" scale={0.66} speed={0.13} />
      <Sparkles count={160} scale={[12, 7, 4]} size={2.2} speed={0.22} color="#ffe3a3" opacity={0.6} />
    </Canvas>
  );
}
