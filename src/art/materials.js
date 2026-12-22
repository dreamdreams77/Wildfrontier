import * as THREE from 'three';
import {
  canPaint,
  bodyTexture,
  clothTexture
} from './paint.js';

const cache = new Map();
const memo = (key, factory) => {
  if (!cache.has(key)) cache.set(key, factory());
  return cache.get(key);
};

let physical = false;
export const setPhysical = value => { physical = !!value; };

const unsupported = new Set([
  'sheen', 'sheenRoughness', 'sheenColor',
  'clearcoat', 'clearcoatRoughness', 'ior'
]);

function materialOptions(options) {
  if (physical) return options;
  return Object.fromEntries(
    Object.entries(options).filter(([key]) => !unsupported.has(key))
  );
}

function surfaceMaterial(options) {
  return physical
    ? new THREE.MeshPhysicalMaterial(options)
    : new THREE.MeshStandardMaterial(materialOptions(options));
}

function setupTexture(texture, repeat = null) {
  if (!texture) return null;
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = THREE.RepeatWrapping;
  texture.wrapT = THREE.RepeatWrapping;
  if (repeat) texture.repeat.set(repeat, repeat);
  texture.anisotropy = Math.max(texture.anisotropy || 1, 4);
  return texture;
}

export const bodyMaterial = coat => memo(
  `body:${JSON.stringify(coat)}:${physical}`,
  () => {
    const map = canPaint ? setupTexture(bodyTexture(coat)) : null;
    return surfaceMaterial({ vertexColors: true, roughness: 0.78, metalness: 0, map, envMapIntensity: 0.62 });
  }
);

export const limbMaterial = () => memo(
  `limb:${physical}`,
  () => surfaceMaterial({ vertexColors: true, roughness: 0.78, metalness: 0, envMapIntensity: 0.62 })
);

export const eyeMaterial = () => memo(
  `eye:${physical}`,
  () => surfaceMaterial({
    vertexColors: true,
    roughness: 0.08,
    metalness: 0,
    clearcoat: 1,
    clearcoatRoughness: 0.08,
    ior: 1.42,
    envMapIntensity: 1.45
  })
);

export const wind = {
  uTime: { value: 0 },
  uStrength: { value: 0.7 }
};

export function addWind(
  material,
  { amp = 0.05, freq = 1.4, heightRef = 1 } = {}
) {
  const previous = material.onBeforeCompile;
  material.onBeforeCompile = shader => {
    if (previous) previous(shader);
    shader.uniforms.uTime = wind.uTime;
    shader.uniforms.uStrength = wind.uStrength;
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        '#include <common>\nuniform float uTime;uniform float uStrength;'
      )
      .replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
{
  vec4 wp = modelMatrix * vec4(transformed, 1.0);
  #ifdef USE_INSTANCING
    wp = modelMatrix * instanceMatrix * vec4(transformed, 1.0);
  #endif
  float ph = wp.x * 0.35 + wp.z * 0.27;
  float h = clamp(transformed.y / ${heightRef.toFixed(2)}, 0.0, 1.0);
  float gust = sin(uTime * 0.19 + wp.x * 0.025 + wp.z * 0.018) * 0.5 + 0.5;
  float wave = sin(uTime * ${freq.toFixed(2)} + ph)
    + 0.42 * sin(uTime * ${(freq * 2.17).toFixed(2)} + ph * 1.61);
  float w = wave * (0.72 + gust * 0.28) * uStrength * ${amp.toFixed(3)} * h * h;
  transformed.x += w;
  transformed.z += w * 0.58;
}`
      );
  };
  material.customProgramCacheKey = () => `wind:${amp}:${freq}:${heightRef}`;
  return material;
}

export const painted = (key, textureFactory, options = {}) => memo(
  `painted:${key}:${physical}`,
  () => {
    const { bump, repeat, ...rest } = options;
    const map = canPaint && textureFactory
      ? setupTexture(textureFactory(), repeat || null)
      : null;
    const material = surfaceMaterial({
      roughness: 0.92,
      metalness: 0,
      vertexColors: rest.vertexColors ?? false,
      color: rest.color ?? '#ffffff',
      map,
      ...rest
    });
    if (bump && map) {
      material.bumpMap = map;
      material.bumpScale = bump;
    }
    return material;
  }
);

export const mats = {
  leaf: () => memo('leaf:green', () => {
    const material = surfaceMaterial({
      vertexColors: true,
      roughness: 0.84,
      metalness: 0,
      side: THREE.DoubleSide,
      envMapIntensity: 0.45
    });
    return addWind(material, { amp: 0.075, freq: 1.45, heightRef: 5 });
  }),

  leafDry: () => memo('leaf:dry', () => {
    const material = surfaceMaterial({
      vertexColors: true,
      roughness: 0.91,
      metalness: 0,
      side: THREE.DoubleSide,
      envMapIntensity: 0.32
    });
    return addWind(material, { amp: 0.055, freq: 1.15, heightRef: 5 });
  }),

  cloth: () => painted('cloth', clothTexture, {
    vertexColors: true,
    roughness: 0.98,
    sheen: 0.18,
    sheenRoughness: 0.95
  }),

  plain: () => memo('plain:vc', () => new THREE.MeshStandardMaterial({
    vertexColors: true,
    roughness: 0.84,
    metalness: 0
  }))
};
