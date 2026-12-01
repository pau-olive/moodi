// Los enchufes del buscador a las cosas de moodi.
//
// `core/busqueda.dart` no sabe qué es un mood ni qué es una persona: sabe
// puntuar textos. Aquí se dice QUÉ textos de cada cosa se buscan y CUÁNTO pesa
// cada uno, que es la única decisión de producto que hay en todo esto. Vive
// aparte del motor para que el motor siga siendo probable sin arrastrar medio
// modelo de datos, y para que ampliar "por dónde se busca una persona" sea
// tocar diez líneas de un sitio y no siete pantallas.
//
// Todo lo de este fichero es de un solo uso desde las pantallas: una llamada,
// una lista ya ordenada.

import 'arroba.dart';
import 'busqueda.dart';
import 'estados.dart';
import 'models.dart';
import 'mood.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Moods del catálogo
// ─────────────────────────────────────────────────────────────────────────────

/// El índice de los 1.439 moods, calculado la primera vez que se busca y
/// reutilizado siempre. El catálogo es `const`: no cambia en toda la sesión,
/// así que rehacerlo por pulsación sería tirar el trabajo a la basura.
final IndiceBusqueda<Estado> indiceEstados =
    IndiceBusqueda<Estado>(estados, (e) => [Campo(e.texto)]);

/// Sustituto directo de `buscarEstados`: misma firma, mismo contrato —consulta
/// vacía devuelve el catálogo entero— y encima erratas, sinónimos y orden por
/// relevancia.
List<Estado> buscaMoods(String consulta, {Mood? mood, int limite = 0}) =>
    soloItems(indiceEstados.busca(
      consulta,
      limite: limite,
      filtro: mood == null ? null : (e) => e.mood == mood,
    ));

/// La misma búsqueda troceada, para pantallas que quieran teclear sin tirones.
/// `cancelado` sale de [AntiRebote.pide].
Future<List<Estado>> buscaMoodsAsync(
  String consulta, {
  Mood? mood,
  int limite = 0,
  bool Function()? cancelado,
}) async =>
    soloItems(await indiceEstados.buscaAsync(
      consulta,
      limite: limite,
      cancelado: cancelado,
      filtro: mood == null ? null : (e) => e.mood == mood,
    ));

// ─────────────────────────────────────────────────────────────────────────────
// Personas
// ─────────────────────────────────────────────────────────────────────────────

/// Por dónde se busca a una persona, y cuánto vale cada sitio.
///
/// El nombre manda: quien escribe "marta" busca a Marta, no a quien puso
/// "mi amiga Marta" en la biografía. Debajo va **su mood de hoy** —que es la
/// razón de ser de la app: buscar "birra" tiene que sacar a quien hoy está de
/// cañas—, y por último ciudad y biografía, que ayudan pero no deciden.
List<Campo> camposDePersona({
  required String nombre,
  String? arroba,
  String? estadoTexto,
  String? moodPropio,
  String? ciudad,
  String? bio,
}) =>
    [
      Campo(nombre),
      // EL IDENTIFICADOR ÚNICO, y pesa como el nombre.
      //
      // No es un campo más: es el único que **no se repite**. Con dos Martas,
      // el nombre las empata y la arroba las desempata, así que quien escribe
      // `marta.ruiz` sabe exactamente a quién busca y tiene que salirle ella.
      //
      // Pesa 1.0 y no más: por encima del nombre, escribir "marta" pondría
      // delante a `@martacorrea` antes que a una Marta que se llama Marta, y
      // eso no es lo que se estaba buscando.
      if (arroba != null && arroba.isNotEmpty) Campo(arroba),
      if (estadoTexto != null && estadoTexto.isNotEmpty)
        Campo(estadoTexto, peso: 0.78),
      if (moodPropio != null && moodPropio.isNotEmpty)
        Campo(moodPropio, peso: 0.78),
      if (ciudad != null && ciudad.isNotEmpty) Campo(ciudad, peso: 0.55),
      if (bio != null && bio.isNotEmpty) Campo(bio, peso: 0.45),
    ];

/// Busca entre las personas que la pantalla YA tiene cargadas (Cerca, la fila
/// de la Home, seguidores…).
///
/// **No estrena ninguna consulta al servidor**, y es a propósito: las reglas
/// sólo dejan listar `users` con mood vigente y con tope de documentos, así que
/// un buscador que preguntase por cada letra tecleada se comería la cuota y
/// además daría error en cuanto la lista pasara del tope. Se busca sobre lo que
/// hay en pantalla; si hace falta más alcance, es una decisión de servidor, no
/// de esta función.
List<NearbyUser> buscaPersonas(
  String consulta,
  Iterable<NearbyUser> gente, {
  int limite = 0,
}) =>
    soloItems(buscaEn<NearbyUser>(
      consulta,
      gente,
      (p) => camposDePersona(
        nombre: p.name,
        estadoTexto: p.estadoTexto,
        moodPropio: p.moodPropio?.texto,
        ciudad: p.city,
        bio: p.bio,
      ),
      limite: limite,
    ));

/// Igual, para las listas que manejan `AppUser` (perfil, seguidores resueltos).
List<AppUser> buscaUsuarios(
  String consulta,
  Iterable<AppUser> gente, {
  int limite = 0,
}) =>
    soloItems(buscaEn<AppUser>(
      consulta,
      gente,
      (u) => camposDePersona(
        nombre: u.name,
        arroba: u.arroba,
        estadoTexto: u.estado,
        moodPropio: u.moodPropio?.texto,
        ciudad: u.city,
        bio: u.bio,
      ),
      limite: limite,
    ));

/// Como [buscaUsuarios], pero **la arroba manda**.
///
/// ── Para qué ──────────────────────────────────────────────────────────────
/// Es lo que hace inequívoco mencionar a alguien. Con dos Martas, escribir
/// `marta` deja empate; escribir `marta.ruiz` no puede dejarlo: esa arroba es
/// de una sola persona y tiene que salir la primera, por encima de cualquier
/// parecido de nombre. Si quedara por debajo de la otra Marta, el identificador
/// único no serviría para lo único que existe.
///
/// ── Se compara por CLAVE DE CONFUSIÓN, no por el texto ────────────────────
/// Quien escriba `claud1a.dem0` con unos y ceros cae en la misma clave que
/// `claudia.demo` y encuentra a quien buscaba. Escribir mal el identificador de
/// otro es lo más fácil del mundo, y la misma red que impide suplantar (ver
/// `claveArroba` en `core/arroba.dart`) sirve aquí para perdonar la errata.
///
/// La `@` de delante es opcional: se escriba o no, se busca lo mismo.
///
/// Para todo lo que no sea una arroba, esto es exactamente [buscaUsuarios].
List<AppUser> buscaUsuariosConArroba(
  String consulta,
  Iterable<AppUser> gente, {
  int limite = 0,
}) {
  final q = consulta.trim();
  if (q.isEmpty) return gente.toList();
  final a = normalizaArroba(q);
  if (a.isNotEmpty && validaArroba(a) == null) {
    final k = claveArroba(a);
    final exactos = gente
        .where((u) => (u.arroba ?? '').isNotEmpty && claveArroba(u.arroba!) == k)
        .toList();
    if (exactos.isNotEmpty) {
      final ids = exactos.map((e) => e.uid).toSet();
      final resto = buscaUsuarios(a, gente, limite: limite)
          .where((u) => !ids.contains(u.uid));
      return [...exactos, ...resto];
    }
  }
  // Con `@` delante se busca por lo de detrás: ninguna arroba lleva la arroba
  // dentro, así que `@marta` no casaría con nada.
  return buscaUsuarios(q.startsWith('@') ? a : q, gente, limite: limite);
}

// ─────────────────────────────────────────────────────────────────────────────
// Conversaciones
// ─────────────────────────────────────────────────────────────────────────────

/// El buscador de la lista de chats: por nombre de la otra persona y por el
/// último mensaje, igual que antes, pero perdonando erratas.
///
/// Los chats temporales no aportan su último mensaje —era la regla de antes y
/// se respeta—: para ellos sólo cuenta el nombre.
List<Chat> buscaChats(String consulta, Iterable<Chat> chats, {int limite = 0}) =>
    soloItems(buscaEn<Chat>(
      consulta,
      chats,
      (c) => [
        Campo(c.otherName),
        if (!c.esTemporal && c.lastMessage.isNotEmpty)
          Campo(c.lastMessage, peso: 0.6),
      ],
      limite: limite,
    ));
