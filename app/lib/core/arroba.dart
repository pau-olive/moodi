// El IDENTIFICADOR ÚNICO de moodi: la arroba (`@pauolivee`).
//
// ── Qué problema resuelve ────────────────────────────────────────────────────
// Hasta hoy el nombre visible (`users.name`) era lo único que identificaba a
// alguien, y no es único: hay muchas Martas. Eso frenaba dos cosas a la vez —
// las menciones con `@` se descartaron por ambiguas, y el buscador global
// devuelve filas que no se pueden distinguir entre sí.
//
// Así que hay DOS campos y no uno, y hacen cosas distintas:
//
//  · `name` — el NOMBRE VISIBLE. Se repite, lleva mayúsculas, tildes, emoji y
//    espacios, y es lo que se lee. No cambia nada de lo que ya hacía.
//  · `arroba` — el IDENTIFICADOR. No se repite, es de un solo trozo, y es lo
//    que apunta a una persona sin ambigüedad.
//
// Este fichero es la REGLA de lo segundo, y sólo eso: qué es una arroba válida.
// Ni la reserva (eso es `data/arrobas.dart` + `firebase/functions/arrobas.js`)
// ni la pantalla (`widgets/campo_arroba.dart`).
//
// ── Lo mismo, dos veces, a propósito ─────────────────────────────────────────
// Todo lo de aquí está DUPLICADO en `firebase/functions/arrobas.js`. No es un
// descuido: el cliente valida para poder decirte "esa no vale" mientras
// escribes, sin ir a la red; el servidor valida porque un cliente hecho a mano
// se salta lo que diga la pantalla. Es la misma decisión que ya se tomó con
// `normalizaNombre` (servidor) y `normaliza` (app) en el buscador.
//
// **Si tocas una regla aquí, tócala allí.** `test/arroba_test.dart` comprueba
// esta mitad y `qa/arroba-carrera.mjs` la otra.
library;

// ─────────────────────────────────────────────────────────────────────────────
// 1 · Las medidas
// ─────────────────────────────────────────────────────────────────────────────

/// Mínimo de tres. Con dos hay 36² = 1.296 combinaciones: las acapararía un
/// guion en un minuto y son justo las que más valen (iniciales, marcas). Con
/// tres ya son 46.656 y encima se pueden leer en voz alta.
const int kArrobaMin = 3;

/// Máximo de veinte, el MISMO tope que el nombre visible
/// (`_CreateProfileScreenState.kNombreMax`). No por simetría: es lo que cabe
/// en una fila de resultado debajo del nombre sin partirse en dos líneas.
const int kArrobaMax = 20;

// ─────────────────────────────────────────────────────────────────────────────
// 2 · Qué letras se admiten, y por qué tan pocas
// ─────────────────────────────────────────────────────────────────────────────
//
// Se admite EXACTAMENTE esto:
//
//   a–z   0–9   .   _
//
// y nada más. En concreto NO se admiten:
//
//  · **Mayúsculas.** No es que se prohíban: se pasan a minúscula al escribirlas.
//    `@Pau` y `@pau` no pueden ser dos personas distintas — nadie distingue eso
//    leyendo, y menos oyéndolo por teléfono. Lo que se guarda es siempre la
//    forma en minúscula, y es la única que existe.
//  · **Tildes y `ñ`.** Duele, siendo una app en castellano y en catalán, pero
//    `@josé` y `@jose` son dos cuentas que se leen igual, y `@añez` / `@anez`
//    también. Cualquiera de esos pares es una suplantación servida. Además la
//    `ñ` no está en medio teclado del mundo: quien quiera escribirte desde un
//    móvil francés no podría.
//  · **Otros alfabetos.** Es lo mismo pero mucho peor. La `а` cirílica y la `a`
//    latina son el MISMO dibujo en cualquier tipografía, y con eso se clona
//    cualquier arroba de la app letra por letra sin que se note ni ampliando.
//    Es el ataque clásico de los dominios (`аpple.com`), y aquí no hay barra de
//    direcciones que lo delate. Se corta de raíz: sólo ASCII.
//  · **Espacios, guion normal, arrobas dentro, emoji.** El espacio rompe las
//    menciones (`@pau olive` no se sabe dónde acaba); el guion `-` se confunde
//    con el bajo `_` al dictarlo; y el emoji es lo mismo que otro alfabeto pero
//    con más dibujos.
//
// El punto y el bajo SÍ entran porque separan palabras (`@pau.olive`,
// `@pau_olive`) y eso es lo que la gente espera poder escribir. Lo que hacen
// AL LADO de la unicidad está en [claveArroba]: no distinguen a dos personas.
// El juego admitido, escrito aquí para leerlo de un vistazo; quien lo aplica es
// [validaArroba] con los tres `_es…` de abajo:
//
//     letras      a–z
//     dígitos     0–9
//     separadores .  _

/// La primera tiene que ser LETRA. Dos motivos:
///
///  · `@123` o `@0` se leen como un número, no como una persona, y en una
///    mención (`@123`) es indistinguible de un dato suelto;
///  · empezar por `.` o `_` es el truco de siempre para colarse el primero en
///    una lista ordenada, y encima `@_pau` y `@pau` se confunden al leerse.
bool _esLetra(int c) => c >= 0x61 && c <= 0x7a;
bool _esDigito(int c) => c >= 0x30 && c <= 0x39;
bool _esSeparador(int c) => c == 0x2e || c == 0x5f; // . _

// ─────────────────────────────────────────────────────────────────────────────
// 3 · Normalizar lo que se teclea
// ─────────────────────────────────────────────────────────────────────────────

/// Lo que se escribe → lo que se guarda.
///
/// Hace SÓLO lo que no puede sorprender a nadie: quita espacios de los bordes,
/// quita la `@` de delante (la gente la escribe, y el campo ya la pinta él) y
/// pasa a minúscula.
///
/// Lo que NO hace, y es deliberado: **no quita tildes ni arregla nada**. Si
/// alguien escribe `josé`, esto devuelve `josé` y [validaArroba] lo rechaza
/// con [FalloArroba.caracter]. Arreglárselo por detrás sería darle una arroba
/// que no es la que pidió y que no reconocería después.
String normalizaArroba(String s) {
  var t = s.trim().toLowerCase();
  while (t.startsWith('@')) {
    t = t.substring(1);
  }
  return t.trim();
}

// ─────────────────────────────────────────────────────────────────────────────
// 4 · La CLAVE DE CONFUSIÓN: dos arrobas que se leen igual son la misma
// ─────────────────────────────────────────────────────────────────────────────

/// Reduce una arroba a su "esqueleto": lo que queda cuando se borran las
/// diferencias que el ojo no ve.
///
/// **Esto es la pieza importante de todo el fichero.** Limitarse a ASCII
/// minúsculo quita los alfabetos raros, pero deja en pie la suplantación más
/// barata que hay, la que el propio dueño señaló:
///
///     @pauolive   ·   @pau0live   ·   @pauo1ive   ·   @pau.olive
///
/// Cuatro cuentas distintas para cualquier base de datos, la misma cuenta para
/// cualquier persona que las lea en una fila de 13 px. Comprobar sólo que la
/// cadena exacta esté libre es dejar la puerta abierta de par en par.
///
/// Así que la unicidad NO se guarda por la arroba: se guarda por su clave.
/// `arrobas/{clave}` es el documento, y el id de ese documento **es** el
/// esqueleto. Con eso:
///
///  1. Quien intente `@pau0live` teniendo alguien `@pauolive` choca contra el
///     mismo documento y se le dice que está cogida.
///  2. Quien busque `@pauo1ive` mal escrita cae en la misma clave y ENCUENTRA a
///     la persona buena. La red anti-suplantación sirve de paso para perdonar
///     erratas, gratis.
///
/// Las equivalencias son las clásicas y sólo esas:
///
///   o → 0        l → 1        i → 1        . y _ → nada
///
/// Lo que NO se colapsa, y conviene decirlo para que nadie lo "arregle" luego:
/// `rn`/`m` (se confunden en algunas tipografías, pero colapsarlo se lleva por
/// delante nombres legítimos a montones), `s`/`5`, `b`/`6`, `g`/`9`. La escala
/// es a propósito: cada pareja que se añade aquí también BLOQUEA a gente que no
/// se parecía a nadie, y estas tres son las únicas que confunden a simple vista
/// en la tipografía de la app.
///
/// Efecto colateral asumido: `@mario` y `@marlo` colapsan a `mar10` y sólo uno
/// de los dos puede existir. Es el precio, y es el correcto: si de verdad se
/// leen igual, tener los dos es el problema, no la solución.
String claveArroba(String arroba) {
  final b = StringBuffer();
  for (final c in arroba.toLowerCase().runes) {
    if (c == 0x6f) {
      b.write('0'); // o → 0
    } else if (c == 0x6c || c == 0x69) {
      b.write('1'); // l, i → 1
    } else if (c == 0x2e || c == 0x5f) {
      // Los separadores no distinguen a nadie: se van.
    } else {
      b.writeCharCode(c);
    }
  }
  return b.toString();
}

// ─────────────────────────────────────────────────────────────────────────────
// 5 · Los nombres que nadie puede coger
// ─────────────────────────────────────────────────────────────────────────────

/// Arrobas RESERVADAS.
///
/// Sin esta lista, la primera persona que se dé de alta puede llamarse
/// `@moodi` o `@soporte`, escribirle a cualquiera y pedirle la contraseña. No
/// hace falta ningún fallo técnico: le basta con el nombre.
///
/// **Se compara contra la CLAVE, no contra el texto.** Es lo que hace que
/// `@m00di`, `@mo0di`, `@moodi_`, `@m.o.o.d.i` y `@mo0d1` caigan todas dentro
/// sin tener que escribirlas una a una: todas tienen la clave `m00d1`, la misma
/// que `moodi`. Escribir aquí la palabra normal basta para tapar sus variantes.
///
/// **Está pensada para ampliarse.** Es una lista de cadenas y nada más: añadir
/// una línea es todo lo que hay que hacer. La copia del servidor está en
/// `firebase/functions/arrobas.js`; las dos tienen que decir lo mismo, y
/// `qa/arroba-carrera.mjs` prueba unas cuantas contra el servidor de verdad.
const List<String> kArrobasReservadas = [
  // La app y sus formas
  'moodi', 'moodiapp', 'moodies', 'moods', 'mood', 'appmoodi', 'moodioficial',
  // Quien te puede pedir algo "de parte de la app"
  'soporte', 'support', 'suport', 'supporto', 'assistance',
  'ayuda', 'help', 'aiuto', 'aide', 'ajuda',
  'admin', 'administrador', 'administrator', 'administracion',
  'moderador', 'moderator', 'moderacion', 'staff', 'equipo', 'equip', 'equipe',
  'team', 'squadra', 'oficial', 'official', 'officiel', 'ufficiale',
  'verificado', 'verified', 'verifie', 'verificat', 'verificato',
  'seguridad', 'security', 'securite', 'seguretat', 'sicurezza',
  'root', 'sistema', 'system', 'systeme', 'sysadmin', 'operador',
  // Correo y avisos
  'info', 'contacto', 'contact', 'contatto', 'correo', 'mail', 'email',
  'noreply', 'nopreply', 'avisos', 'notificaciones', 'notifications',
  'novedades', 'news', 'noticias', 'prensa', 'press',
  // Dinero
  'pago', 'pagos', 'pay', 'payment', 'pagament', 'pagamento', 'paiement',
  'facturacion', 'billing', 'cobros', 'ventas', 'sales', 'premium', 'pro',
  // Legal
  'legal', 'privacidad', 'privacy', 'privacitat', 'privacite', 'privacidade',
  'terminos', 'terms', 'condiciones', 'condicions', 'condizioni',
  'cookies', 'gdpr', 'rgpd', 'dpo',
  // Palabras que las MENCIONES van a querer para sí mismas.
  // Cuando `@` se monte de verdad, `@todos` tendrá que significar "todos" y no
  // una persona. Reservarlas ahora cuesta cero; quitárselas después a alguien
  // que ya se llama así, no.
  'todos', 'todo', 'all', 'everyone', 'here', 'channel', 'canal', 'grupo',
  'tothom', 'tutti', 'tous', 'aqui', 'aqu1',
  // Técnicas: si alguna acaba en una ruta o en un subdominio, mejor que no sea
  // de nadie.
  'api', 'www', 'app', 'web', 'cdn', 'static', 'assets', 'blob', 'null',
  'undefined', 'none', 'anonimo', 'anonymous', 'usuario', 'user', 'test', 'qa',
  'demo', 'bot', 'arroba', 'me', 'yo', 'tu', 'settings', 'ajustes', 'perfil',
  'profile', 'buscar', 'search', 'chat', 'home', 'inicio',
];

/// Las reservadas, ya en forma de clave. Se calcula una vez.
final Set<String> _clavesReservadas = {
  for (final r in kArrobasReservadas) claveArroba(r),
};

/// ¿Esta arroba (o cualquier disfraz suyo) está reservada?
bool esArrobaReservada(String arroba) =>
    _clavesReservadas.contains(claveArroba(normalizaArroba(arroba)));

// ─────────────────────────────────────────────────────────────────────────────
// 6 · Validar
// ─────────────────────────────────────────────────────────────────────────────

/// Por qué no vale una arroba. Un motivo CONCRETO y no un "no válido": quien
/// está eligiendo la suya tiene que saber qué corregir sin adivinar.
enum FalloArroba {
  vacia,
  corta,
  larga,
  empiezaMal,
  terminaMal,
  caracter,
  dobleSeparador,
  reservada,
}

/// Comprueba una arroba YA normalizada ([normalizaArroba]).
///
/// Devuelve `null` si vale. El orden de las comprobaciones es el orden en que
/// se le enseñan a quien escribe: primero lo que le falta (vacía, corta),
/// después lo que sobra (larga), y sólo al final lo fino.
FalloArroba? validaArroba(String arroba) {
  if (arroba.isEmpty) return FalloArroba.vacia;

  final r = arroba.runes.toList();
  if (r.length < kArrobaMin) return FalloArroba.corta;
  if (r.length > kArrobaMax) return FalloArroba.larga;

  for (final c in r) {
    if (!_esLetra(c) && !_esDigito(c) && !_esSeparador(c)) {
      return FalloArroba.caracter;
    }
  }

  if (!_esLetra(r.first)) return FalloArroba.empiezaMal;
  // Terminar en separador deja la mención partida: `@pau.` en medio de una
  // frase no se sabe si el punto es de la arroba o de la frase.
  if (_esSeparador(r.last)) return FalloArroba.terminaMal;

  for (var i = 1; i < r.length; i++) {
    if (_esSeparador(r[i]) && _esSeparador(r[i - 1])) {
      // `@pau..olive` y `@pau._olive` sólo existen para parecerse a
      // `@pau.olive`. Y como los separadores no cuentan para la clave, ni
      // siquiera serían arrobas distintas: se rechazan aquí para poder decir
      // POR QUÉ, en vez de soltar un "está cogida" que no se entiende.
      return FalloArroba.dobleSeparador;
    }
  }

  if (_clavesReservadas.contains(claveArroba(arroba))) {
    return FalloArroba.reservada;
  }
  return null;
}

/// Lo que se pinta: `@` + la arroba. Un solo sitio donde se decide que la
/// arroba se enseña con arroba delante y se guarda sin ella.
String arrobaVisible(String arroba) => '@$arroba';

// ─────────────────────────────────────────────────────────────────────────────
// 7 · Proponer una a partir del nombre
// ─────────────────────────────────────────────────────────────────────────────

/// Las palabras aprovechables de un nombre, en minúsculas y sin tildes.
///
/// Aquí SÍ se quitan las tildes (al revés que en [normalizaArroba]): esto no es
/// lo que ha tecleado nadie, es una sugerencia que se fabrica, y "María Ángeles
/// Ruiz" tiene que dar `maria.angeles.ruiz` y no un fallo.
///
/// Las palabras de UNA letra se caen: salen de iniciales y abreviaturas
/// ("Mª Carmen López", "Jordi Puigdemont i Casamajó") y sueltas en una arroba
/// no dicen nada — `@m.carmen.lopez` y `@jordi.puigdemont.i` son peores que lo
/// mismo sin ellas.
List<String> _partesDeNombre(String nombre) {
  const con = 'áàäâãåéèëêíìïîóòöôõøúùüûñçÿýšž';
  const sin = 'aaaaaaeeeeiiiioooooouuuuncyysz';
  final partes = <String>[];
  final b = StringBuffer();
  void cierra() {
    if (b.length > 1) partes.add(b.toString());
    b.clear();
  }
  for (final r in nombre.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = con.indexOf(c);
    final ch = i >= 0 ? sin[i] : c;
    final u = ch.codeUnitAt(0);
    if (_esLetra(u) || _esDigito(u)) {
      b.write(ch);
    } else {
      cierra();
    }
  }
  cierra();
  return partes;
}

/// ¿Vale esta candidata? Se usa para descartar sin repetir comprobaciones.
bool _sirve(String c) => c.length <= kArrobaMax && validaArroba(c) == null;

/// Una arroba de partida sacada del nombre visible, para no poner el campo del
/// alta en blanco.
///
/// Es una PROPUESTA: se rellena el campo y quien se da de alta la cambia si
/// quiere. No reserva nada — la reserva es siempre un paso aparte y explícito.
///
/// ── NUNCA se parte una palabra por la mitad ──────────────────────────────
/// Antes se juntaba el nombre entero y se cortaba por el carácter 20. Medido
/// con nombres de verdad, eso dejaba esto:
///
///     José Luis García Pérez          → @jose.luis.garcia.per
///     Juan Carlos Rodríguez Fernández → @juan.carlos.rodrigue
///     Jordi Puigdemont i Casamajó     → @jordi.puigdemont.i.c
///
/// O sea que a cualquiera con dos apellidos —que en España es cualquiera— la
/// app le ofrecía su propio nombre partido por la mitad. Eso no se acepta: se
/// borra y se escribe otra cosa, peleándose con el campo en el peor momento
/// posible, que es el alta.
///
/// Ahora se quitan PALABRAS ENTERAS por el final hasta que cabe:
///
///     José Luis García Pérez          → @jose.luis.garcia
///     Juan Carlos Rodríguez Fernández → @juan.carlos
///     Jordi Puigdemont i Casamajó     → @jordi.puigdemont
///
/// El único sitio donde todavía se corta es un nombre de una sola palabra que
/// pase de 20 letras, y ahí cortar es lo único que queda.
///
/// Devuelve `''` si del nombre no sale nada aprovechable (todo emoji, dos
/// letras, o una palabra reservada). El campo se queda vacío y ya está.
String proponArroba(String nombre) {
  final partes = _partesDeNombre(nombre);
  if (partes.isEmpty) return '';
  for (var n = partes.length; n >= 1; n--) {
    final c = partes.take(n).join('.');
    if (_sirve(c)) return c;
  }
  // Ni la primera palabra cabe: aquí sí se recorta, porque es UNA palabra y no
  // hay nada que quitar sin quedarse sin nada.
  var uno = partes.first;
  if (uno.length > kArrobaMax) uno = uno.substring(0, kArrobaMax);
  return _sirve(uno) ? uno : '';
}

/// Varias arrobas de partida, de mejor a peor.
///
/// ── Para qué ─────────────────────────────────────────────────────────────
/// Con nombres comunes la primera propuesta va a estar cogida constantemente:
/// hay muchas Martas, y `@marta` la tendrá una sola. Decirle a la segunda «ya
/// lo tiene otra persona» y dejarla mirando el campo es mandarla a inventarse
/// algo en la pantalla en la que menos ganas tiene de pensar.
///
/// ── Y por qué NO son `@marta2`, `@marta3` ────────────────────────────────
/// Porque un número pegado detrás no es un identificador de nadie, es un
/// número de orden: dice «llegaste tarde». Se ofrecen combinaciones del PROPIO
/// nombre —el otro apellido, sin punto, con guion bajo, la inicial delante—,
/// que siguen siendo esa persona.
///
/// Sólo se ofrecen las que **pueden** existir: las que colapsan en la misma
/// clave de confusión que otra ya ofrecida no se repiten, porque para el
/// sistema son la misma arroba y ofrecer las dos sería ofrecer dos veces lo
/// mismo.
///
/// Quien las use tiene que comprobar cuáles están libres: esto sólo dice qué
/// tendría sentido, no qué se puede coger.
List<String> proponArrobas(String nombre, {int cuantas = 5}) {
  final partes = _partesDeNombre(nombre);
  final out = <String>[];
  void ofrece(String c) {
    if (out.length >= cuantas || c.isEmpty || !_sirve(c)) return;
    // Dos que colapsan a la misma clave SON la misma arroba: si una está
    // cogida, la otra también. Ofrecer las dos es ofrecer una.
    final k = claveArroba(c);
    if (out.any((x) => claveArroba(x) == k)) return;
    out.add(c);
  }

  ofrece(proponArroba(nombre));
  if (partes.length >= 2) {
    final n = partes[0];
    final a1 = partes[1];
    ofrece('$n.$a1');
    ofrece('$n$a1');
    ofrece('${n}_$a1');
    if (partes.length >= 3) {
      final a2 = partes[2];
      ofrece('$n.$a2');
      ofrece('$n$a2');
      ofrece('$a1.$n');
    }
    ofrece('${n[0]}$a1');
    ofrece('$a1.$n');
  }
  ofrece(partes.isEmpty ? '' : partes.first);
  return out;
}
