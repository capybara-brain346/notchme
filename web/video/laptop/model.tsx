import { useThree } from "@react-three/fiber";
import { useLayoutEffect, useMemo, useRef } from "react";
import { CanvasTexture, PMREMGenerator, ShapeGeometry, type InstancedMesh, type Matrix4, type PerspectiveCamera } from "three";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import { keyMatrices, keySize, keyboard, roundedRect, slab } from "./geometry";
import { body } from "./size";

const metal = { color: "#c3c8d1", metalness: 0.95, roughness: 0.3 } as const;

const baseShape = slab(body.width, body.depth, body.base, body.corner, 0.022);
const lidShape = slab(body.width, body.depth, body.lid, body.corner, 0.016).translate(0, 0, body.depth / 2);
const keyShape = slab(keySize, keySize, 0.018, 0.024, 0.006);
const wellShape = new ShapeGeometry(roundedRect(keyboard.width, keyboard.depth, 0.04)).rotateX(-Math.PI / 2);
const padShape = new ShapeGeometry(roundedRect(1.42, 0.82, 0.05)).rotateX(-Math.PI / 2);

/** Pixel eyes of the logo on the back of the lid: column and row of each pixel. */
const eye = ["XXX.", "X..X", "X..X", ".XXX"].flatMap((row, r) => [...row].flatMap((cell, c) => (cell === "X" ? [[c, r]] : [])));
const eyePixels = [-6, 2].flatMap((left) => eye.map(([c, r]) => [left + c, r]));

function Keys() {
  const ref = useRef<InstancedMesh>(null);

  useLayoutEffect(() => {
    const mesh = ref.current;
    if (!mesh) return;

    keyMatrices.forEach((matrix, i) => mesh.setMatrixAt(i, matrix));
    mesh.instanceMatrix.needsUpdate = true;
  }, []);

  return (
    <instancedMesh ref={ref} args={[keyShape, undefined, keyMatrices.length]} frustumCulled={false}>
      <meshStandardMaterial color="#101114" roughness={0.85} envMapIntensity={0.35} />
    </instancedMesh>
  );
}

function shadowTexture() {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 256;

  const context = canvas.getContext("2d");
  if (context) {
    const gradient = context.createRadialGradient(128, 128, 0, 128, 128, 128);
    gradient.addColorStop(0, "rgba(13,30,66,0.5)");
    gradient.addColorStop(0.5, "rgba(13,30,66,0.24)");
    gradient.addColorStop(1, "rgba(13,30,66,0)");
    context.fillStyle = gradient;
    context.fillRect(0, 0, 256, 256);
  }

  return new CanvasTexture(canvas);
}

/** Copies the camera of the frame and lights the metal with a soft studio room. */
function Stage({ camera }: { camera: PerspectiveCamera }) {
  const get = useThree((state) => state.get);

  useLayoutEffect(() => {
    const { gl, scene } = get();
    const generator = new PMREMGenerator(gl);
    const target = generator.fromScene(new RoomEnvironment(), 0.03);
    scene.environment = target.texture;
    scene.environmentIntensity = 0.62;

    return () => {
      target.dispose();
      generator.dispose();
    };
  }, [get]);

  useLayoutEffect(() => {
    const own = get().camera as PerspectiveCamera;
    own.copy(camera);
    own.updateProjectionMatrix();
  }, [camera, get]);

  return null;
}

type LaptopModelProps = { camera: PerspectiveCamera; body: Matrix4; lid: Matrix4; glow: number };

export function LaptopModel({ camera, body: bodyMatrix, lid, glow }: LaptopModelProps) {
  const shadow = useMemo(() => shadowTexture(), []);

  return (
    <>
      <Stage camera={camera} />
      <directionalLight position={[-4, 7, 5]} intensity={1.5} />
      <directionalLight position={[5, 3, -4]} intensity={0.9} color="#9cc3ff" />

      <group matrix={bodyMatrix} matrixAutoUpdate={false}>
        <mesh position={[0, -0.02, 0.1]} rotation={[-Math.PI / 2, 0, 0]} scale={[5.6, 4.1, 1]} renderOrder={-1}>
          <planeGeometry />
          <meshBasicMaterial map={shadow} transparent depthWrite={false} />
        </mesh>

        <mesh geometry={baseShape}>
          <meshStandardMaterial {...metal} />
        </mesh>
        <mesh geometry={wellShape} position={[0, body.base + 0.001, keyboard.z]}>
          <meshStandardMaterial color="#050506" roughness={1} envMapIntensity={0.2} />
        </mesh>
        <Keys />
        <mesh geometry={padShape} position={[0, body.base + 0.001, 0.74]}>
          <meshStandardMaterial {...metal} color="#bfc4cd" roughness={0.42} />
        </mesh>

        <pointLight position={[0, 1, -0.6]} intensity={glow * 0.9} distance={4} color="#5b98ff" />
      </group>

      <group matrix={lid} matrixAutoUpdate={false}>
        <mesh geometry={lidShape}>
          <meshStandardMaterial {...metal} />
        </mesh>
        {eyePixels.map(([c, r]) => (
          <mesh key={`${c} ${r}`} position={[(c + 0.5) * 0.085, body.lid + 0.001, body.depth / 2 + (r - 1.5) * 0.085]}>
            <boxGeometry args={[0.086, 0.004, 0.086]} />
            <meshStandardMaterial color="#0a66ff" roughness={0.25} metalness={0.3} />
          </mesh>
        ))}
      </group>
    </>
  );
}
