/**
 * PIEZAS 3D DIBUJADAS A MEDIDA (las que no salen de ningún banco).
 *
 * Todo lo demás del catálogo sale de un modelo libre de Poly Pizza. Estas no:
 * para el perrito no hay modelo libre decente —los de cabeza de perro vienen
 * con la cabeza entera y recortar el hocico canta— y de los cascos había uno,
 * pero se veía como un juguete y de perfil no había forma de colocarlo. Así que
 * estas cuatro piezas están **modeladas aquí**, con geometría de verdad
 * (esferas deformadas vértice a vértice, toros, cilindros), y pasan por el
 * MISMO renderizador que las demás: materiales PBR, luces de estudio y las
 * mismas vistas. No son dibujos planos; son objetos que reciben la luz.
 *
 * Cada generador es una función `(THREE) => Object3D` que se serializa y se
 * ejecuta DENTRO del Chromium de `render3d.mjs` (allí es donde vive three.js).
 * Por eso no puede cerrar sobre nada de este fichero: todo lo que necesita
 * entra por `THREE` o está en `AYUDAS`.
 */

/** Preámbulo que se inyecta junto al generador, dentro del navegador. */
export const AYUDAS = `
// Mueve los vértices de una geometría uno a uno. Es lo que convierte una
// esfera en una oreja caída: escalar, abrir hacia fuera y curvar hacia
// delante son tres cuentas sobre la posición de cada punto. Al acabar se
// recalculan las normales, que es lo que hace que la luz caiga bien y la
// pieza tenga volumen en vez de parecer un recorte.
function deformar(geo, fn) {
  const pos = geo.attributes.position;
  const v = new THREE.Vector3();
  for (let i = 0; i < pos.count; i++) {
    v.fromBufferAttribute(pos, i);
    fn(v);
    pos.setXYZ(i, v.x, v.y, v.z);
  }
  pos.needsUpdate = true;
  geo.computeVertexNormals();
  return geo;
}
function mat(THREE, color, rug, met) {
  return new THREE.MeshStandardMaterial({ color: color, roughness: rug, metalness: met || 0 });
}
`;

export const GENERADORES = {
  // ── Perrito ──────────────────────────────────────────────────────────────

  /// Las DOS orejas caídas, en una sola pieza (como las de conejo del
  /// catálogo): se anclan por arriba, en el borde del cráneo, y cuelgan a los
  /// lados. Cada una es una esfera aplastada que se abre hacia fuera y se
  /// curva hacia delante según baja, con el pabellón interior en rosa un poco
  /// hundido — que es lo que hace que se lea como una oreja y no como una hoja.
  perroOrejas: (THREE) => {
    const grupo = new THREE.Group();
    const pardo = mat(THREE, 0x7e4f2c, 0.66, 0.02);
        const rosa = mat(THREE, 0xd08a86, 0.52, 0.0);

    // La oreja es una LÁMINA ANCHA de cara al que mira, no de canto: el ancho
    // va en X y el grosor en Z. Puesta al revés (que fue el primer intento) se
    // ve desde delante como una almendra vertical y no se lee como una oreja.
    //
    // Y se parte de una CÁPSULA, no de una esfera: la esfera se afila en los
    // dos polos y salía una hoja de laurel. La cápsula tiene los extremos
    // romos, que es la silueta de una oreja caída (y de una lengua).
    const flap = (largo, ancho, grueso, sale, curva) => (p) => {
      const u = (1 - p.y / 1.6) / 2; // 0 donde nace, 1 en la punta (cápsula: ±1.6)
      p.x *= ancho * (0.74 + 0.42 * u - 0.16 * u * u); // fina arriba, ancha abajo
      p.y *= largo / 1.6;
      p.z *= grueso;
      p.x += sale * u * u; // se separa de la cabeza al caer
      p.z += curva * u * u; // y se viene hacia delante
    };
    const capsula = () => new THREE.CapsuleGeometry(1, 1.2, 18, 48);

    const oreja = (lado) => {
      const g = new THREE.Group();
      g.add(new THREE.Mesh(deformar(capsula(), flap(1.22, 0.60, 0.16, lado * 0.24, 0.26)), pardo));

      // Pabellón interior en rosa: recorre casi toda la oreja y va por
      // DELANTE. Si se queda corto parece una mancha, no un pabellón.
      const mi = new THREE.Mesh(deformar(capsula(), flap(0.76, 0.27, 0.05, lado * 0.26, 0.26)), rosa);
      mi.position.set(0, -0.19, 0.142);
      g.add(mi);

      // Sin rodete de nacimiento: con las orejas a los lados de la cabeza (y
      // no encima) un bulto en lo alto se lee como un pomo, no como el sitio
      // por donde sale la oreja.

      g.position.x = lado * 1.30;
      g.rotation.z = -lado * 0.16; // salen abiertas, no a plomo
      g.rotation.y = lado * 0.26; // y giradas hacia fuera, como las de verdad
      return g;
    };

    grupo.add(oreja(-1), oreja(1));
    return grupo;
  },

  /// La nariz: un óvalo redondeado, oscuro y con brillo de húmedo, con el
  /// borde de arriba en corazón (el hundido del centro), dos ventanas y el
  /// tabique. Va en la punta de la nariz de verdad, no a ojo: la coloca
  /// `core/filtros.dart` sobre el landmark de la nariz.
  perroNariz: (THREE) => {
    const grupo = new THREE.Group();
    // Rugosidad media-alta: con un 0.2 la esfera se llenaba de brillos blancos
    // enormes y parecía un caramelo, no un hocico.
    const cuero = mat(THREE, 0x3a2f33, 0.44, 0.04);
    const agujero = mat(THREE, 0x0b0809, 0.92, 0.0);

    const bulbo = deformar(new THREE.SphereGeometry(1, 56, 40), (p) => {
      p.x *= 0.50;
      p.y *= 0.44;
      p.z *= 0.40;
      // Escote suave en el borde de arriba: la nariz de un perro no es una
      // bola, pero si se hunde mucho parecen dos labios.
      const t = Math.max(0, p.y / 0.44);
      p.y -= 0.07 * t * t * Math.exp(-Math.pow(p.x / 0.20, 2));
    });
    grupo.add(new THREE.Mesh(bulbo, cuero));

    // Dos ventanas en coma y el surco del tabique, HUNDIDOS en la superficie
    // (no colgando por debajo: el primer intento dejaba un rabito raro).
    for (const lado of [-1, 1]) {
      const v = new THREE.Mesh(new THREE.SphereGeometry(1, 28, 20), agujero);
      v.scale.set(0.105, 0.205, 0.11);
      v.position.set(lado * 0.245, 0.02, 0.255);
      v.rotation.z = lado * 0.45;
      grupo.add(v);
    }
    const tabique = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 14), agujero);
    tabique.scale.set(0.032, 0.115, 0.055);
    tabique.position.set(0, -0.155, 0.305);
    grupo.add(tabique);
    return grupo;
  },

  /// La lengua: una lámina rosa que se ensancha y se curva hacia delante al
  /// caer, con el surco del centro. Cuelga por debajo de la boca y se balancea
  /// (la animación va en `core/filtros.dart`).
  perroLengua: (THREE) => {
    const grupo = new THREE.Group();
    const carne = mat(THREE, 0xe4677f, 0.30, 0.0);
    const surco = mat(THREE, 0xc44a63, 0.34, 0.0);

    // Cápsula y no esfera, por lo mismo que las orejas: la punta de una lengua
    // es ROMA. Con una esfera salía un pétalo acabado en pico.
    const lamina = deformar(new THREE.CapsuleGeometry(1, 1.1, 18, 48), (p) => {
      const u = (1 - p.y / 1.55) / 2; // 0 la raíz, 1 la punta
      p.x *= 0.42 * (0.72 + 0.56 * u - 0.26 * u * u);
      p.y *= 0.34; // ≈1,05 de alto
      p.z *= 0.075; // plana de verdad: es una lámina, no un huevo
      p.z += 0.22 * u * u; // y se curva hacia fuera
    });
    grupo.add(new THREE.Mesh(lamina, carne));

    // Surco central, bien marcado: sin él la lámina se lee como un pétalo.
    const linea = deformar(new THREE.CapsuleGeometry(1, 1.0, 12, 24), (p) => {
      const u = (1 - p.y / 1.5) / 2;
      p.x *= 0.030;
      p.y *= 0.31;
      p.z *= 0.045;
      p.z += 0.22 * u * u + 0.05;
      p.y += 0.055;
    });
    grupo.add(new THREE.Mesh(linea, surco));
    return grupo;
  },

  // ── Cascos ───────────────────────────────────────────────────────────────

  /// Auriculares de diadema. El modelo libre que había se veía de juguete
  /// (naranja, facetado) y, sobre todo, era CHATO: al girar la cabeza una
  /// cazoleta se plantaba en mitad de la cara. Estos están hechos con las
  /// proporciones que hacen falta —las cazoletas separadas de verdad, a la
  /// anchura de una cabeza— y se renderizan con CINCO vistas en vez de tres,
  /// que es lo que arregla el perfil: a 62° la vista ya enseña los cascos de
  /// lado, con la cazoleta cercana en el centro y el arco yéndose hacia atrás.
  cascos: (THREE) => {
    const grupo = new THREE.Group();

    // CABEZA INVISIBLE, y las cazoletas POR FUERA de ella. Es lo que arregla el
    // perfil de verdad.
    //
    // El adorno se pega como una imagen plana sobre la cara, así que no hay
    // nada que pueda tapar la cazoleta del lado de allá: al girar la cabeza se
    // pintaba entera encima del carrillo, como si el casco estuviera delante de
    // la cara. Aquí se mete un elipsoide del tamaño de una cabeza que escribe
    // PROFUNDIDAD pero no color (`colorWrite: false`): no se ve en el PNG, pero
    // esconde lo que quede detrás de ella. Es el truco de siempre para las
    // máscaras de oclusión, y con él la vista de perfil sale ya con la cazoleta
    // lejana tapada, como en la vida real.
    //
    // Y las cazoletas van a 1,20 del eje, fuera del elipsoide: metidas a 1,02
    // (como estaban) la cabeza invisible se comía media cazoleta también de
    // frente y quedaban dos pestañas en vez de dos cascos. Fuera de la cabeza
    // se ven enteras de frente y desaparecen detrás en el perfil, que es justo
    // lo que hace una cabeza de verdad.
    //
    // El elipsoide es bastante más PROFUNDO que ancho (1,28 contra 0,97), como
    // una cabeza de verdad: eso no cambia nada de frente —la silueta es la
    // misma— pero en tres cuartos tapa mucho más de la cazoleta de detrás, que
    // es donde se veía el pegote.
    const cabeza = new THREE.Mesh(
      new THREE.SphereGeometry(1, 32, 24),
      new THREE.MeshBasicMaterial({ colorWrite: false }),
    );
    cabeza.scale.set(0.97, 1.14, 1.28);
    cabeza.position.set(0, -0.10, 0);
    cabeza.renderOrder = -1; // primero la profundidad, luego lo que se ve
    grupo.add(cabeza);
    const grafito = mat(THREE, 0x33363d, 0.34, 0.42);
    const espuma = mat(THREE, 0x17191d, 0.88, 0.0);
    const rosa = mat(THREE, 0xff3e7f, 0.30, 0.15);

    // Diadema: medio toro aplastado, con su almohadilla arriba.
    const arco = new THREE.Mesh(new THREE.TorusGeometry(1.20, 0.085, 20, 120, Math.PI), grafito);
    arco.scale.set(1, 1, 0.55);
    grupo.add(arco);
    const almohada = new THREE.Mesh(
      new THREE.TorusGeometry(1.185, 0.075, 16, 60, Math.PI * 0.52),
      espuma,
    );
    almohada.rotation.z = Math.PI * 0.24;
    almohada.scale.set(1, 1, 0.75);
    grupo.add(almohada);

    for (const lado of [-1, 1]) {
      // Horquilla: une el extremo del arco con la cazoleta.
      const horq = new THREE.Mesh(new THREE.BoxGeometry(0.085, 0.40, 0.17), grafito);
      horq.position.set(lado * 1.185, 0.06, 0);
      grupo.add(horq);

      // Cazoleta: cilindro tumbado sobre el eje X (mira hacia FUERA de la
      // cabeza, que es como se lleva), con el aro de espuma por dentro y el
      // anillo de color por fuera.
      const cuerpo = new THREE.Mesh(new THREE.CylinderGeometry(0.44, 0.47, 0.30, 48), grafito);
      cuerpo.rotation.z = Math.PI / 2;
      cuerpo.position.set(lado * 1.20, -0.10, 0);
      grupo.add(cuerpo);

      const tapa = new THREE.Mesh(new THREE.CylinderGeometry(0.30, 0.30, 0.055, 40), rosa);
      tapa.rotation.z = Math.PI / 2;
      tapa.position.set(lado * 1.36, -0.10, 0);
      grupo.add(tapa);

      const pad = new THREE.Mesh(new THREE.TorusGeometry(0.31, 0.115, 18, 44), espuma);
      pad.rotation.y = Math.PI / 2;
      pad.position.set(lado * 1.05, -0.10, 0);
      grupo.add(pad);
    }
    return grupo;
  },
};
