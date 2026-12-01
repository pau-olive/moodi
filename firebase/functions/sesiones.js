/**
 * moodi — FASE 3: la sala en vivo («sacar el grupo a la calle un rato»).
 * Diseño: docs/sala-en-vivo.md · docs/grupos.md §3.2 y §5.7.
 *
 * ESQUELETO. Todavía NO está enganchado en index.js a propósito: falta el
 * visto bueno de seguridad y de los dueños de nearby.dart/home.dart.
 * Para activarlo:  Object.assign(exports, require("./sesiones"));
 *
 * Regla de oro: sesionesGrupo NO la lee ningún cliente. Todo pasa por estas
 * invocables, que devuelven tarjetas con distancia por TRAMOS, nunca la celda.
 */
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onDocumentDeleted } = require("firebase-functions/v2/firestore");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");

const db = getFirestore();

const RADIO_SALA_M = 500;          // se ve en Cerca a menos de esto
const CELDA_M = 250;               // misma rejilla que radarLejano
const HORAS_POR_DEFECTO = 3;
const HORAS_MAX = 6;
const SESIONES_POR_DIA_Y_GRUPO = 3; // freno anti-rastreo: no se puede encender/apagar en bucle
const TRAMOS = [100, 250, 500];     // distancias que ve el cliente

// ---------- utilidades (copias mínimas de grupos.js / index.js; unificar al enganchar) ----------
const uidDe = (req) => { const u = req.auth && req.auth.uid; if (!u) throw new HttpsError("unauthenticated", "sin sesion"); return u; };
const esMiembro = async (g, u) => (await db.doc(`miembrosGrupo/${g}_${u}`).get()).exists;
const manda = (grupo, u) => grupo.creador === u || (grupo.admins || []).includes(u);
function metrosEntre(aLat, aLng, bLat, bLng) {
  const R = 6371000, r = (x) => x * Math.PI / 180;
  const dLat = r(bLat - aLat), dLng = r(bLng - aLng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(r(aLat)) * Math.cos(r(bLat)) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}
function celdaDe(lat, lng) {
  // TODO: usar la MISMA función de celda que radarLejano (index.js ~2094) para no tener dos rejillas.
  const mLat = 111320, mLng = 111320 * Math.cos(lat * Math.PI / 180);
  const cLat = (Math.floor(lat * mLat / CELDA_M) + 0.5) * CELDA_M / mLat;
  const cLng = (Math.floor(lng * mLng / CELDA_M) + 0.5) * CELDA_M / mLng;
  return { lat: cLat, lng: cLng };
}
const tramo = (m) => TRAMOS.find((t) => m <= t) || null;
function coordsValidas(lat, lng) {
  return typeof lat === "number" && typeof lng === "number" && Math.abs(lat) <= 90 && Math.abs(lng) <= 180;
}

// ---------- abrir ----------
/** Un admin saca el grupo a la calle. Una sesión por grupo: el id ES el grupoId. */
exports.abrirSesionGrupo = onCall(async (req) => {
  const u = uidDe(req);
  const { grupoId, lat, lng } = req.data || {};
  const horas = Math.min(Math.max(Number(req.data && req.data.horas) || HORAS_POR_DEFECTO, 1), HORAS_MAX);
  if (!grupoId || !coordsValidas(lat, lng)) throw new HttpsError("invalid-argument", "datos");

  const gs = await db.doc(`grupos/${grupoId}`).get();
  if (!gs.exists) throw new HttpsError("not-found", "no-existe");
  const grupo = gs.data();
  if (!manda(grupo, u)) throw new HttpsError("permission-denied", "no-mandas");
  // TODO seguridad: ¿la posición que manda el admin es creíble? Contrastar con su
  // último `positions` (mismo problema que radarLejano, docs/grupos.md §3.2).
  // TODO freno: contar sesiones de hoy de este grupo (SESIONES_POR_DIA_Y_GRUPO).

  const ahora = Timestamp.now();
  const sesion = {
    grupoId,
    nombre: grupo.nombre,               // copias inocuas para la tarjeta
    mood: grupo.mood,
    miembrosCount: grupo.miembrosCount || 0,
    celda: celdaDe(lat, lng),           // redondeada; NUNCA sale al cliente
    abiertaPor: u,                      // solo servidor (reglas: lectura cerrada)
    createdAt: ahora,
    expiresAt: Timestamp.fromMillis(ahora.toMillis() + horas * 3600 * 1000),
  };
  await db.doc(`sesionesGrupo/${grupoId}`).set(sesion); // reabrir = mover/alargar
  // TODO: aviso a los miembros del grupo («X ha sacado el grupo a la calle»).
  return { expiresAt: sesion.expiresAt.toMillis() };
});

// ---------- cerrar (a mano) ----------
exports.cerrarSesionGrupo = onCall(async (req) => {
  const u = uidDe(req);
  const { grupoId } = req.data || {};
  if (!grupoId) throw new HttpsError("invalid-argument", "datos");
  const gs = await db.doc(`grupos/${grupoId}`).get();
  if (!gs.exists || !manda(gs.data(), u)) throw new HttpsError("permission-denied", "no-mandas");
  await db.doc(`sesionesGrupo/${grupoId}`).delete();
  return { ok: true };
});

// ---------- cerrar (sola) ----------
/** Barrido: borra ENTERA toda sesión caducada. Respaldo: política TTL de Firestore sobre expiresAt. */
exports.cerrarSesionesCaducadas = onSchedule("every 5 minutes", async () => {
  const viejas = await db.collection("sesionesGrupo")
    .where("expiresAt", "<=", Timestamp.now()).limit(400).get();
  if (viejas.empty) return;
  const lote = db.batch();
  viejas.docs.forEach((d) => lote.delete(d.ref));
  await lote.commit();
});

/** Si el grupo desaparece, su sesión también. */
exports.onGrupoBorradoSesion = onDocumentDeleted("grupos/{g}", async (event) => {
  await db.doc(`sesionesGrupo/${event.params.g}`).delete().catch(() => {});
});

// ---------- ver en Cerca ----------
/** Tarjetas de salas a < 500 m. Sin uids, sin celda: nombre, mood, gente, tramo, minutos que quedan. */
exports.sesionesCerca = onCall(async (req) => {
  const u = uidDe(req);
  const { lat, lng } = req.data || {};
  if (!coordsValidas(lat, lng)) throw new HttpsError("invalid-argument", "datos");
  // TODO: igual que radarLejano, usar la posición del servidor y no la del cliente.
  // TODO rendimiento: con volumen, añadir geohash de la celda y consultar por prefijo.
  const abiertas = await db.collection("sesionesGrupo")
    .where("expiresAt", ">", Timestamp.now()).limit(500).get();
  const ahora = Date.now();
  const out = [];
  for (const d of abiertas.docs) {
    const s = d.data();
    const m = metrosEntre(lat, lng, s.celda.lat, s.celda.lng);
    if (m > RADIO_SALA_M) continue;
    if (await esMiembro(s.grupoId, u)) continue;
    // TODO: excluir si hay bloqueo entre u y cualquier admin, y si u está vetado en el grupo.
    out.push({
      grupoId: s.grupoId, nombre: s.nombre, mood: s.mood, miembrosCount: s.miembrosCount,
      tramoM: tramo(m), quedanMin: Math.max(0, Math.round((s.expiresAt.toMillis() - ahora) / 60000)),
    });
  }
  return { salas: out };
});

// ---------- unirse ----------
/** El botón de unirse. Solo vale con la sesión abierta y estando a < 500 m. */
exports.unirseDesdeSesion = onCall(async (req) => {
  const u = uidDe(req);
  const { grupoId, lat, lng } = req.data || {};
  if (!grupoId || !coordsValidas(lat, lng)) throw new HttpsError("invalid-argument", "datos");
  const ss = await db.doc(`sesionesGrupo/${grupoId}`).get();
  if (!ss.exists || ss.data().expiresAt.toMillis() <= Date.now()) throw new HttpsError("failed-precondition", "cerrada");
  const s = ss.data();
  if (metrosEntre(lat, lng, s.celda.lat, s.celda.lng) > RADIO_SALA_M + CELDA_M / 2) throw new HttpsError("permission-denied", "lejos");
  if (await esMiembro(grupoId, u)) throw new HttpsError("already-exists", "ya-esta");
  // TODO: reusar de grupos.js los frenos de invitarAGrupo: lleno (MAX_MIEMBROS),
  // bloqueos con creador/admins, vetado, demasiado-deprisa.
  // Decisión pendiente (producto): ¿entrar directo o «pedir entrar» y que acepte un admin?
  await db.doc(`miembrosGrupo/${grupoId}_${u}`).set({
    grupoId, uid: u, rol: "miembro", origen: "sesion", createdAt: FieldValue.serverTimestamp(),
  });
  // onMiembroGrupoCreado (grupos.js) ya sube el contador y avisa al grupo.
  return { ok: true };
});
