/**
 * Renderiza modelos 3D (.glb) a PNG con transparencia, en varias vistas.
 *
 * No hay que renderizar en tiempo real para que un filtro parezca 3D: basta
 * con tener el mismo objeto fotografiado desde tres ángulos y elegir la vista
 * según hacia dónde mire la cabeza (que ya lo sabemos por MediaPipe). Es lo
 * que hacen muchos filtros que parecen tridimensionales.
 *
 * Se renderiza con three.js dentro de Chromium (headless, WebGL): es el único
 * motor 3D que hay en el servidor y da PBR, luces y sombreado de verdad.
 *
 *   node tools/render3d.mjs   # lee tools/modelos.json y escribe app/assets/filtros/
 */
import { chromium } from 'playwright';
import { readFileSync, writeFileSync, mkdirSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { execFileSync } from 'node:child_process';
import { AYUDAS, GENERADORES } from './piezas3d.mjs';

const RAIZ = join(dirname(new URL(import.meta.url).pathname), '..');
const MODELOS = JSON.parse(readFileSync(join(RAIZ, 'tools/modelos.json'), 'utf8'));
// Los renders en crudo van a un cajón aparte; al bundle sólo pasan los que
// están marcados con `empaquetar`, ya recortados. Así se pueden probar modelos
// nuevos sin engordar la app, y la galería de filtros de más adelante tiene de
// dónde tirar.
const CRUDOS = join(RAIZ, 'tools/render-3d');
const SALIDA = join(RAIZ, 'app/assets/filtros');
mkdirSync(CRUDOS, { recursive: true });
mkdirSync(SALIDA, { recursive: true });

const LADO = 512;

const nav = await chromium.launch({
  args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
});
const page = await nav.newPage({ viewport: { width: LADO, height: LADO } });
page.on('console', (m) => console.log('   🖥 ', m.text().slice(0, 300)));
page.on('pageerror', (e) => console.log('   ❌', String(e).slice(0, 300)));

// El mapa de importaciones tiene que estar ANTES de cualquier `import`:
// `GLTFLoader` pide "three" a secas y sin mapa el navegador no sabe resolverlo.
await page.setContent(
  '<!doctype html><meta charset="utf-8">' +
    '<script type="importmap">' +
    JSON.stringify({
      imports: {
        three: 'https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js',
        'three/addons/': 'https://cdn.jsdelivr.net/npm/three@0.160.0/examples/jsm/',
      },
    }) +
    '<\/script><body style="margin:0"></body>',
);

// three.js desde jsdelivr como módulo ES. El renderer va con alpha para que el
// fondo salga transparente, que es lo que necesita un adorno que se pega
// encima de una cara.
await page.evaluate(async () => {
  const THREE = await import('three');
  const { GLTFLoader } = await import('three/addons/loaders/GLTFLoader.js');
  const { RoomEnvironment } = await import('three/addons/environments/RoomEnvironment.js');
  window.__THREE = THREE;
  window.__GLTFLoader = GLTFLoader;
  window.__RoomEnvironment = RoomEnvironment;
});

const render = async (opciones) =>
  page.evaluate(
    async ([o]) => {
      const THREE = window.__THREE;
      const escena = new THREE.Scene();

      // Dos orígenes posibles para la pieza: un .glb de un banco libre, o un
      // generador nuestro (`tools/piezas3d.mjs`) que la construye con
      // geometría. A partir de aquí da igual cuál de los dos: el mismo
      // material PBR, las mismas luces y las mismas vistas.
      let raiz;
      if (o.generadorSrc) {
        const fabrica = new Function('THREE', `${o.ayudas}\nreturn (${o.generadorSrc})(THREE);`);
        raiz = fabrica(THREE);
      } else {
        const gltf = await new Promise((res, rej) =>
          new window.__GLTFLoader().load(o.url, res, undefined, rej),
        );
        raiz = gltf.scene;
      }

      // Los modelos de Poly Pizza vienen con materiales planos (a veces sin
      // luz siquiera): tal cual se ven tan pobres como un emoji. Se pasan
      // todos a PBR para que reciban el entorno y tengan brillos y volumen —
      // que es justo lo que se pedía.
      raiz.traverse((n) => {
        if (!n.isMesh || !n.material) return;
        const viejos = Array.isArray(n.material) ? n.material : [n.material];
        const nuevos = viejos.map((m) => {
          // Las máscaras de oclusión (`colorWrite: false`) se quedan como
          // están: pasarlas a PBR las haría visibles, y su gracia es justo que
          // no se vean — sólo tapan.
          if (m.colorWrite === false) return m;
          if (m.isMeshStandardMaterial || m.isMeshPhysicalMaterial) {
            m.roughness = o.rugosidad ?? m.roughness;
            m.metalness = o.metal ?? m.metalness;
            return m;
          }
          return new THREE.MeshStandardMaterial({
            color: m.color ? m.color.clone() : new THREE.Color(0xcccccc),
            map: m.map || null,
            roughness: o.rugosidad ?? 0.38,
            metalness: o.metal ?? 0.25,
            side: THREE.DoubleSide,
          });
        });
        n.material = Array.isArray(n.material) ? nuevos : nuevos[0];
      });

      // Centrar y normalizar: cada modelo viene en su propia escala y con su
      // propio origen, y aquí todos tienen que caber igual en el cuadrado.
      const caja = new THREE.Box3().setFromObject(raiz);
      const centro = caja.getCenter(new THREE.Vector3());
      const medida = caja.getSize(new THREE.Vector3());
      raiz.position.sub(centro);
      const grupo = new THREE.Group();
      grupo.add(raiz);
      grupo.rotation.set(
        (o.girarX || 0) * Math.PI / 180,
        (o.girarY || 0) * Math.PI / 180,
        (o.girarZ || 0) * Math.PI / 180,
      );
      escena.add(grupo);
      const radio = Math.max(medida.x, medida.y, medida.z) / 2;

      // Luz: una clave fuerte arriba-izquierda, un relleno frío por el otro
      // lado y un contraluz. Es lo que le da el volumen; con luz plana un
      // modelo 3D se ve tan pobre como un dibujo.
      escena.add(new THREE.AmbientLight(0xffffff, 0.30));
      const clave = new THREE.DirectionalLight(0xffffff, 2.6);
      clave.position.set(-2, 3, 3);
      escena.add(clave);
      const relleno = new THREE.DirectionalLight(0xbcd4ff, 1.0);
      relleno.position.set(3, 0.5, 2);
      escena.add(relleno);
      const contra = new THREE.DirectionalLight(0xffffff, 1.4);
      contra.position.set(0, 2, -3);
      escena.add(contra);

      const lado = 512;
      const camara = new THREE.PerspectiveCamera(28, 1, 0.01, 1000);
      const dist = radio / Math.tan((28 * Math.PI) / 360) * 1.18;
      // Un poco por encima: una corona o un sombrero, puestos, se ven desde
      // algo más abajo, así que asomar la tapa los hace parecer apoyados.
      const alto = dist * Math.tan(((o.alturaCamara ?? 8) * Math.PI) / 180);

      const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
      renderer.setSize(lado, lado);
      renderer.setPixelRatio(2);
      renderer.setClearColor(0x000000, 0);
      renderer.outputColorSpace = THREE.SRGBColorSpace;
      renderer.toneMapping = THREE.ACESFilmicToneMapping;
      renderer.toneMappingExposure = 1.05;

      // Entorno de estudio generado (no hace falta bajar ningún HDRI): es lo
      // que da los reflejos del oro y el brillo del plástico. Sin esto un
      // modelo PBR se ve mate y muerto.
      const pmrem = new THREE.PMREMGenerator(renderer);
      escena.environment = pmrem.fromScene(new window.__RoomEnvironment(), 0.04).texture;

      const vistas = {};
      for (const [nombre, grados] of Object.entries(o.vistas)) {
        const a = (grados * Math.PI) / 180;
        camara.position.set(Math.sin(a) * dist, alto, Math.cos(a) * dist);
        camara.lookAt(0, 0, 0);
        renderer.render(escena, camara);
        vistas[nombre] = renderer.domElement.toDataURL('image/png');
      }
      pmrem.dispose();
      renderer.dispose();
      return vistas;
    },
    [opciones],
  );

/// El rectángulo que ocupa lo dibujado dentro del PNG (fuera el margen
/// transparente), como [x, y, ancho, alto].
function cajaDeContenido(fichero) {
  // `%@` de `identify` es justo la caja que usaría `-trim`, sin recortar nada.
  const s = execFileSync('magick', ['identify', '-format', '%@', fichero]).toString();
  const m = s.match(/(\d+)x(\d+)\+(-?\d+)\+(-?\d+)/);
  if (!m) throw new Error(`no se pudo medir ${fichero}: "${s}"`);
  return { w: +m[1], h: +m[2], x: +m[3], y: +m[4] };
}

// Manifiesto de vistas: qué sufijos tiene cada pieza y a cuántos grados se
// renderizó cada uno. Lo leen la app (`core/filtros.dart`) y el puente de JS
// para elegir la vista según el giro de la cabeza, en vez de tener los ángulos
// escritos a mano en tres sitios. Aquí es donde se sabe, así que aquí se
// escribe.
const manifiesto = {};

// `SOLO=perro-orejas,cascos node tools/render3d.mjs` para iterar sobre una
// pieza sin volver a bajarse y renderizar las diez.
const SOLO = (process.env.SOLO || '').split(',').filter(Boolean);

for (const m of MODELOS) {
  if (SOLO.length && !SOLO.includes(m.nombre)) continue;
  try {
    if (m.generador && !GENERADORES[m.generador]) throw new Error(`no existe el generador ${m.generador}`);
    const vistas = await render({
      ...m,
      generadorSrc: m.generador ? String(GENERADORES[m.generador]) : null,
      ayudas: m.generador ? AYUDAS : null,
    });
    const ficheros = [];
    for (const [nombre, datos] of Object.entries(vistas)) {
      const f = join(CRUDOS, `${m.nombre}-${nombre}.png`);
      writeFileSync(f, Buffer.from(datos.split(',')[1], 'base64'));
      ficheros.push([nombre, f]);
    }
    if (m.empaquetar) {
      // Recorte COMÚN a las tres vistas, no uno por vista.
      //
      // Recortando cada PNG por su cuenta, cada vista queda encuadrada a su
      // propia silueta: la corona de frente es más ancha y menos alta que la
      // girada, así que el mismo `ancla` de `core/filtros.dart` cae en un
      // punto distinto del objeto en cada una y al girar la cabeza el adorno
      // pegaba un salto justo al cambiar de vista. Con la caja unión las tres
      // comparten encuadre y proporción, y el cambio de vista no se nota.
      const cajas = ficheros.map(([, f]) => cajaDeContenido(f));
      const x0 = Math.min(...cajas.map((c) => c.x));
      const y0 = Math.min(...cajas.map((c) => c.y));
      const x1 = Math.max(...cajas.map((c) => c.x + c.w));
      const y1 = Math.max(...cajas.map((c) => c.y + c.h));
      const corte = `${x1 - x0}x${y1 - y0}+${x0}+${y0}`;
      // `lado` por modelo: una nariz o una lengua ocupan un palmo en pantalla
      // y a 512 px sólo engordan el bundle. La corona sí necesita los 512.
      const lado = `${m.lado || 512}x${m.lado || 512}`;
      for (const [nombre, f] of ficheros) {
        execFileSync('magick', [f, '-crop', corte, '+repage', '-resize', lado,
                                '-strip', join(SALIDA, `${m.nombre}-${nombre}.png`)]);
      }
      manifiesto[m.nombre] = m.vistas;
      console.log(`✅ ${m.nombre}: ${ficheros.map(([n]) => n).join(', ')} → app/assets/filtros (recorte ${corte}, ${lado})`);
    } else {
      console.log(`✅ ${m.nombre}: ${ficheros.map(([n]) => n).join(', ')}`);
    }
  } catch (e) {
    console.log(`❌ ${m.nombre}: ${String(e).slice(0, 200)}`);
  }
}

// El manifiesto se FUNDE con el que ya hubiera: `SOLO=` renderiza una pieza
// suelta y no puede llevarse por delante las vistas de las demás.
const rutaManifiesto = join(SALIDA, 'vistas.json');
let anterior = {};
try { anterior = JSON.parse(readFileSync(rutaManifiesto, 'utf8')); } catch { /* la primera vez no hay */ }
writeFileSync(rutaManifiesto, JSON.stringify({ ...anterior, ...manifiesto }, null, 1) + '\n');
console.log(`\n🧾 vistas.json con ${Object.keys({ ...anterior, ...manifiesto }).length} piezas`);

await nav.close();
