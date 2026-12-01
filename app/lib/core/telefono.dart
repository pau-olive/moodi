/// Prefijos de país y validación de FORMATO del teléfono del alta.
///
/// **Qué se comprueba y qué no.** Que el número sea *plausible*: que tenga solo
/// dígitos, que no empiece por cero y que la cantidad de dígitos encaje con el
/// país elegido. No se comprueba que exista ni que sea de esa persona: eso solo
/// lo diría un SMS de verificación, y se descartó a propósito (cuesta dinero por
/// mensaje y añade fricción en el peor momento del alta). Así que el número
/// guardado es **declarado, no verificado**, y quien lo use más adelante tiene
/// que saberlo.
///
/// **Sin paquete de por medio.** Existe `libphonenumber` y hace esto mucho
/// mejor, pero tocaría `pubspec.yaml` (compartido, y hay agentes trabajando en
/// él) y arrastra código nativo. Para "que sea plausible" bastan los topes de
/// dígitos de cada país; lo que se pierde es rechazar un 9 dígitos español que
/// empiece por 4, y eso no lo pide nadie.
///
/// **Sin banderas de emoji.** En Flutter web no hay fuente de emoji en color y
/// las banderas salen invisibles o como dos letras sueltas (el mismo motivo por
/// el que las pegatinas del editor son imágenes). Se enseña el código ISO y el
/// prefijo, que además es lo que la gente busca.
///
/// **Los nombres de los países NO pasan por los .arb** y van en su propio idioma
/// cuando ese idioma se escribe en alfabeto latino (España, Deutschland,
/// Ireland, Österreich): son 90 nombres × 5 idiomas que nadie va a mantener, y
/// así se reconocen igual desde cualquiera de los cinco.
///
/// Los que NO se escriben en latino van en su nombre internacional (China,
/// Morocco, Japan) por dos razones, y la segunda es la que manda: la primera es
/// que Poppins no tiene esos glifos y saldrían cuadraditos; la segunda es que el
/// buscador de la hoja busca por nombre, y quien escriba "Marruecos" o "Maroc"
/// no encontraría nunca المغرب. De todas formas también se busca por código ISO
/// y por prefijo, que es lo que hace la mayoría.
library;

class PaisTelefono {
  const PaisTelefono(this.iso, this.prefijo, this.nombre, this.min, this.max, {this.troncoCero = false});

  /// Código ISO de dos letras ('ES').
  final String iso;

  /// Prefijo internacional, con el '+' delante ('+34').
  final String prefijo;

  /// Nombre en su propio idioma.
  final String nombre;

  /// Cuántos dígitos puede tener el número nacional (sin prefijo).
  final int min, max;

  /// El país usa un 0 delante al llamar dentro (Francia, Reino Unido…). Ese
  /// cero NO va en el número internacional, así que se quita solo.
  final bool troncoCero;

  @override
  String toString() => '$iso $prefijo';
}

/// Los países que se ofrecen. España primero por ser donde arranca moodi; el
/// resto por continente y, dentro, por tamaño de mercado.
const paisesTelefono = <PaisTelefono>[
  PaisTelefono('ES', '+34', 'España', 9, 9),
  // Europa
  PaisTelefono('AD', '+376', 'Andorra', 6, 9),
  PaisTelefono('AT', '+43', 'Österreich', 4, 13, troncoCero: true),
  PaisTelefono('BE', '+32', 'België', 8, 9, troncoCero: true),
  PaisTelefono('BG', '+359', 'Bulgaria', 8, 9, troncoCero: true),
  PaisTelefono('CH', '+41', 'Schweiz', 9, 9, troncoCero: true),
  PaisTelefono('CY', '+357', 'Cyprus', 8, 8),
  PaisTelefono('CZ', '+420', 'Česko', 9, 9),
  PaisTelefono('DE', '+49', 'Deutschland', 6, 11, troncoCero: true),
  PaisTelefono('DK', '+45', 'Danmark', 8, 8),
  PaisTelefono('EE', '+372', 'Eesti', 7, 8),
  PaisTelefono('FI', '+358', 'Suomi', 6, 10, troncoCero: true),
  PaisTelefono('FR', '+33', 'France', 9, 9, troncoCero: true),
  PaisTelefono('GB', '+44', 'United Kingdom', 9, 10, troncoCero: true),
  PaisTelefono('GR', '+30', 'Greece', 10, 10),
  PaisTelefono('HR', '+385', 'Hrvatska', 8, 9, troncoCero: true),
  PaisTelefono('HU', '+36', 'Magyarország', 8, 9, troncoCero: true),
  PaisTelefono('IE', '+353', 'Ireland', 7, 9, troncoCero: true),
  PaisTelefono('IS', '+354', 'Ísland', 7, 7),
  PaisTelefono('IT', '+39', 'Italia', 8, 11),
  PaisTelefono('LT', '+370', 'Lietuva', 8, 8, troncoCero: true),
  PaisTelefono('LU', '+352', 'Luxembourg', 6, 9),
  PaisTelefono('LV', '+371', 'Latvija', 8, 8),
  PaisTelefono('MC', '+377', 'Monaco', 8, 9),
  PaisTelefono('MT', '+356', 'Malta', 8, 8),
  PaisTelefono('NL', '+31', 'Nederland', 9, 9, troncoCero: true),
  PaisTelefono('NO', '+47', 'Norge', 8, 8),
  PaisTelefono('PL', '+48', 'Polska', 9, 9),
  PaisTelefono('PT', '+351', 'Portugal', 9, 9),
  PaisTelefono('RO', '+40', 'România', 9, 9, troncoCero: true),
  PaisTelefono('RS', '+381', 'Srbija', 8, 9, troncoCero: true),
  PaisTelefono('RU', '+7', 'Russia', 10, 10),
  PaisTelefono('SE', '+46', 'Sverige', 7, 9, troncoCero: true),
  PaisTelefono('SI', '+386', 'Slovenija', 8, 8, troncoCero: true),
  PaisTelefono('SK', '+421', 'Slovensko', 9, 9, troncoCero: true),
  PaisTelefono('TR', '+90', 'Türkiye', 10, 10, troncoCero: true),
  PaisTelefono('UA', '+380', 'Ukraine', 9, 9, troncoCero: true),
  // América
  PaisTelefono('US', '+1', 'United States', 10, 10),
  PaisTelefono('CA', '+1', 'Canada', 10, 10),
  PaisTelefono('MX', '+52', 'México', 10, 10),
  PaisTelefono('AR', '+54', 'Argentina', 10, 11),
  PaisTelefono('BO', '+591', 'Bolivia', 8, 8),
  PaisTelefono('BR', '+55', 'Brasil', 10, 11),
  PaisTelefono('CL', '+56', 'Chile', 9, 9),
  PaisTelefono('CO', '+57', 'Colombia', 10, 10),
  PaisTelefono('CR', '+506', 'Costa Rica', 8, 8),
  PaisTelefono('CU', '+53', 'Cuba', 8, 8),
  PaisTelefono('DO', '+1', 'República Dominicana', 10, 10),
  PaisTelefono('EC', '+593', 'Ecuador', 9, 9, troncoCero: true),
  PaisTelefono('GT', '+502', 'Guatemala', 8, 8),
  PaisTelefono('HN', '+504', 'Honduras', 8, 8),
  PaisTelefono('NI', '+505', 'Nicaragua', 8, 8),
  PaisTelefono('PA', '+507', 'Panamá', 8, 8),
  PaisTelefono('PE', '+51', 'Perú', 9, 9),
  PaisTelefono('PR', '+1', 'Puerto Rico', 10, 10),
  PaisTelefono('PY', '+595', 'Paraguay', 9, 9, troncoCero: true),
  PaisTelefono('SV', '+503', 'El Salvador', 8, 8),
  PaisTelefono('UY', '+598', 'Uruguay', 8, 9, troncoCero: true),
  PaisTelefono('VE', '+58', 'Venezuela', 10, 10, troncoCero: true),
  // África y Oriente Medio
  PaisTelefono('AE', '+971', 'United Arab Emirates', 9, 9, troncoCero: true),
  PaisTelefono('CI', "+225", "Côte d'Ivoire", 10, 10),
  PaisTelefono('CM', '+237', 'Cameroun', 9, 9),
  PaisTelefono('DZ', '+213', 'Algeria', 9, 9, troncoCero: true),
  PaisTelefono('EG', '+20', 'Egypt', 10, 10, troncoCero: true),
  PaisTelefono('GH', '+233', 'Ghana', 9, 9, troncoCero: true),
  PaisTelefono('IL', '+972', 'Israel', 8, 9, troncoCero: true),
  PaisTelefono('KE', '+254', 'Kenya', 9, 9, troncoCero: true),
  PaisTelefono('MA', '+212', 'Morocco', 9, 9, troncoCero: true),
  PaisTelefono('NG', '+234', 'Nigeria', 10, 10, troncoCero: true),
  PaisTelefono('QA', '+974', 'Qatar', 8, 8),
  PaisTelefono('SA', '+966', 'Saudi Arabia', 9, 9, troncoCero: true),
  PaisTelefono('SN', '+221', 'Sénégal', 9, 9),
  PaisTelefono('TN', '+216', 'Tunisia', 8, 8),
  PaisTelefono('ZA', '+27', 'South Africa', 9, 9, troncoCero: true),
  // Asia y Oceanía
  PaisTelefono('AU', '+61', 'Australia', 9, 9, troncoCero: true),
  PaisTelefono('BD', '+880', 'Bangladesh', 10, 10, troncoCero: true),
  PaisTelefono('CN', '+86', 'China', 11, 11),
  PaisTelefono('HK', '+852', 'Hong Kong', 8, 8),
  PaisTelefono('ID', '+62', 'Indonesia', 9, 12, troncoCero: true),
  PaisTelefono('IN', '+91', 'India', 10, 10),
  PaisTelefono('JP', '+81', 'Japan', 9, 10, troncoCero: true),
  PaisTelefono('KR', '+82', 'Korea', 8, 10, troncoCero: true),
  PaisTelefono('MY', '+60', 'Malaysia', 7, 10, troncoCero: true),
  PaisTelefono('NZ', '+64', 'New Zealand', 8, 10, troncoCero: true),
  PaisTelefono('PH', '+63', 'Philippines', 10, 10, troncoCero: true),
  PaisTelefono('PK', '+92', 'Pakistan', 10, 10, troncoCero: true),
  PaisTelefono('SG', '+65', 'Singapore', 8, 8),
  PaisTelefono('TH', '+66', 'Thailand', 9, 9, troncoCero: true),
  PaisTelefono('TW', '+886', 'Taiwan', 9, 9, troncoCero: true),
  PaisTelefono('VN', '+84', 'Vietnam', 9, 9, troncoCero: true),
];

/// El país con el que se estrena el campo, deducido del aparato.
///
/// Primero el país de la configuración regional (`es_ES` ⇒ España). Si no lo
/// trae —pasa mucho en web, donde el navegador manda solo el idioma—, se
/// deduce del idioma. Y si tampoco, España, que es donde arranca moodi.
PaisTelefono paisPorDefecto({String? pais, String? idioma}) {
  if (pais != null && pais.isNotEmpty) {
    final p = paisPorIso(pais.toUpperCase());
    if (p != null) return p;
  }
  const porIdioma = {'es': 'ES', 'ca': 'ES', 'fr': 'FR', 'it': 'IT', 'en': 'GB'};
  final iso = porIdioma[(idioma ?? '').toLowerCase()] ?? 'ES';
  return paisPorIso(iso) ?? paisesTelefono.first;
}

PaisTelefono? paisPorIso(String iso) {
  for (final p in paisesTelefono) {
    if (p.iso == iso) return p;
  }
  return null;
}

/// Resultado de mirar un número: o sale el E.164, o sale por qué no.
class TelefonoRevisado {
  const TelefonoRevisado.bien(this.e164) : vacio = false, mal = false;
  const TelefonoRevisado.vacio() : e164 = '', vacio = true, mal = false;
  const TelefonoRevisado.mal() : e164 = '', vacio = false, mal = true;

  /// El número en formato internacional (`+34` seguido de los nueve dígitos), listo para guardar.
  final String e164;
  final bool vacio, mal;

  bool get valido => !vacio && !mal;
}

/// Sólo dígitos: la gente escribe espacios, guiones y paréntesis.
String soloDigitos(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

/// Revisa lo escrito para el país elegido.
///
/// Se es generoso con lo que llega y estricto con lo que se guarda: se aceptan
/// espacios, el 0 de llamar dentro del país y hasta que la persona haya pegado
/// el número con su prefijo internacional delante; lo que sale siempre es E.164
/// o un fallo.
TelefonoRevisado revisarTelefono(String escrito, PaisTelefono pais) {
  var n = soloDigitos(escrito);
  if (n.isEmpty) return const TelefonoRevisado.vacio();

  // Pegado con prefijo internacional ("+34 …" o "0034…").
  final pref = pais.prefijo.substring(1);
  if (n.startsWith('00$pref')) {
    n = n.substring(2 + pref.length);
  } else if (n.length > pais.max && n.startsWith(pref)) {
    n = n.substring(pref.length);
  }

  // El cero de llamar dentro del país no viaja en el número internacional.
  if (pais.troncoCero && n.startsWith('0')) n = n.substring(1);

  if (n.isEmpty || n.startsWith('0')) return const TelefonoRevisado.mal();
  if (n.length < pais.min || n.length > pais.max) return const TelefonoRevisado.mal();
  return TelefonoRevisado.bien('${pais.prefijo}$n');
}

/// Parte un E.164 guardado en (país, número nacional) para volver a pintarlo en
/// el campo. Si no se reconoce el prefijo, devuelve null y el campo se queda
/// como estaba: nunca se enseña un número a medias.
(PaisTelefono, String)? desmontarE164(String e164) {
  if (!e164.startsWith('+')) return null;
  final digitos = soloDigitos(e164);
  // De más largo a más corto: '+1' no puede ganarle a '+1' de Canadá, pero
  // '+3' nunca debe ganarle a '+34'.
  final orden = [...paisesTelefono]..sort((a, b) => b.prefijo.length.compareTo(a.prefijo.length));
  for (final p in orden) {
    final pref = p.prefijo.substring(1);
    if (!digitos.startsWith(pref)) continue;
    final resto = digitos.substring(pref.length);
    if (resto.length < p.min || resto.length > p.max) continue;
    return (p, resto);
  }
  return null;
}
