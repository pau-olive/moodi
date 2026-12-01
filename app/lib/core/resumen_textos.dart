/// ── LOS TEXTOS DEL RESUMEN DEL MES, EN LOS CINCO IDIOMAS ────────────────────
///
/// **Esto es un fichero PUENTE y hay que borrarlo.** Las claves de aquí tienen
/// que acabar en los cinco `.arb`, como todo lo demás (`docs/i18n.md`), y el
/// proyecto va justo en esa dirección: hace nada murieron los catálogos sueltos
/// de la arroba y de la música. No se han metido ya en los `.arb` porque los
/// `.arb` son territorio de otro agente y tocarlos a la vez que él es cómo se
/// pierden traducciones.
///
/// Está escrito con la MISMA forma que tendría en un `.arb` —una función por
/// clave, con sus parámetros— para que migrarlo sea copiar y cambiar
/// `RT.de(context)` por `context.t`. Las claves van listadas en
/// `docs/resumen-mensual.md` §7.13 para quien las pase.
///
/// Lo que NO es: castellano a fuego. Están los cinco idiomas, y el que falte
/// cae al inglés, no al castellano.
library;

import 'package:flutter/widgets.dart';

class RT {
  const RT._(this.l);
  final String l;

  /// El idioma de quien mira, sacado del `Locale` del árbol.
  static RT de(BuildContext c) {
    final code = Localizations.localeOf(c).languageCode;
    return RT._(const {'es', 'en', 'ca', 'fr', 'it'}.contains(code) ? code : 'en');
  }

  String _p(Map<String, String> m) => m[l] ?? m['en']!;

  // ── Portada ────────────────────────────────────────────────────────────
  String get tituloCorto => _p(const {
    'es': 'Tu mes', 'en': 'Your month', 'ca': 'El teu mes', 'fr': 'Ton mois', 'it': 'Il tuo mese',
  });

  /// «Tu agosto» — el mes en posesivo. Un mes es un calendario; *tu* agosto es
  /// algo que le pasó a alguien.
  String tuMes(String mes) => _p({
    'es': 'Tu $mes', 'en': 'Your $mes', 'ca': 'El teu $mes', 'fr': 'Ton $mes', 'it': 'Il tuo $mes',
  });

  String get portadaPie => _p(const {
    'es': 'Así fue', 'en': 'Here it is', 'ca': 'Així va anar', 'fr': 'Voilà', 'it': 'Ecco com\'è andata',
  });

  // ── Tarjeta · hora ─────────────────────────────────────────────────────
  String get horaTitulo => _p(const {
    'es': 'Tus noches empiezan a las', 'en': 'Your nights start at',
    'ca': 'Les teves nits comencen a les', 'fr': 'Tes soirées commencent à',
    'it': 'Le tue notti iniziano alle',
  });

  // ── Tarjeta · frase ────────────────────────────────────────────────────
  String get fraseTitulo => _p(const {
    'es': 'Lo que más escribiste', 'en': 'What you wrote most',
    'ca': 'El que més vas escriure', 'fr': 'Ce que tu as le plus écrit',
    'it': 'Quello che hai scritto di più',
  });

  String fraseVeces(int n) => _p({
    'es': n == 1 ? 'Una noche' : '$n noches',
    'en': n == 1 ? 'One night' : '$n nights',
    'ca': n == 1 ? 'Una nit' : '$n nits',
    'fr': n == 1 ? 'Un soir' : '$n soirs',
    'it': n == 1 ? 'Una notte' : '$n notti',
  });

  // ── Tarjeta · noche ────────────────────────────────────────────────────
  String get nocheTitulo => _p(const {
    'es': 'Tu noche más larga', 'en': 'Your longest night',
    'ca': 'La teva nit més llarga', 'fr': 'Ta plus longue nuit',
    'it': 'La tua notte più lunga',
  });

  /// El DÍA DE LA SEMANA, nunca la fecha: una fecha exacta en una imagen
  /// compartida es un horario (docs §5.3).
  String diaSemana(int dow) => _p({
    'es': const ['un domingo', 'un lunes', 'un martes', 'un miércoles', 'un jueves', 'un viernes', 'un sábado'][dow],
    'en': const ['a Sunday', 'a Monday', 'a Tuesday', 'a Wednesday', 'a Thursday', 'a Friday', 'a Saturday'][dow],
    'ca': const ['un diumenge', 'un dilluns', 'un dimarts', 'un dimecres', 'un dijous', 'un divendres', 'un dissabte'][dow],
    'fr': const ['un dimanche', 'un lundi', 'un mardi', 'un mercredi', 'un jeudi', 'un vendredi', 'un samedi'][dow],
    'it': const ['una domenica', 'un lunedì', 'un martedì', 'un mercoledì', 'un giovedì', 'un venerdì', 'un sabato'][dow],
  });

  String nocheCosas(int n) => _p({
    'es': '$n cosas en una sola noche', 'en': '$n things in a single night',
    'ca': '$n coses en una sola nit', 'fr': '$n choses en une seule nuit',
    'it': '$n cose in una sola notte',
  });

  // ── Tarjeta · corazones ────────────────────────────────────────────────
  String get corazonesTitulo => _p(const {
    'es': 'Corazones que te dieron', 'en': 'Hearts you got',
    'ca': 'Cors que et van donar', 'fr': 'Cœurs reçus', 'it': 'Cuori ricevuti',
  });

  String get corazonesPie => _p(const {
    'es': 'Y sigues sin saber de quién', 'en': 'And you still don\'t know from whom',
    'ca': 'I encara no saps de qui', 'fr': 'Et tu ne sais toujours pas de qui',
    'it': 'E ancora non sai da chi',
  });

  // ── Tarjeta · mood (el reveal) ─────────────────────────────────────────
  String get moodTitulo => _p(const {
    'es': 'Tu mood del mes', 'en': 'Your mood of the month',
    'ca': 'El teu mood del mes', 'fr': 'Ton mood du mois', 'it': 'Il tuo mood del mese',
  });

  String moodVeces(int n) => _p({
    'es': '$n veces', 'en': '$n times', 'ca': '$n vegades', 'fr': '$n fois', 'it': '$n volte',
  });

  // ── Sin resumen ────────────────────────────────────────────────────────
  String get sinResumenTitulo => _p(const {
    'es': 'Este mes no hay resumen', 'en': 'No recap this month',
    'ca': 'Aquest mes no hi ha resum', 'fr': 'Pas de résumé ce mois-ci',
    'it': 'Nessun riassunto questo mese',
  });

  /// Ni cifras ni cuánto ha faltado: eso es el reproche que este diseño evita.
  String get sinResumenPie => _p(const {
    'es': 'Sal, y el que viene sí.', 'en': 'Go out, and next month there will be.',
    'ca': 'Surt, i el que ve sí.', 'fr': 'Sors, et le mois prochain il y en aura un.',
    'it': 'Esci, e il prossimo ci sarà.',
  });

  // ── Acciones ───────────────────────────────────────────────────────────
  String get compartir => _p(const {
    'es': 'Compartir', 'en': 'Share', 'ca': 'Compartir', 'fr': 'Partager', 'it': 'Condividi',
  });

  String get cambiarMusica => _p(const {
    'es': 'Otra canción', 'en': 'Another song', 'ca': 'Una altra cançó',
    'fr': 'Une autre chanson', 'it': 'Un\'altra canzone',
  });

  String get cargando => _p(const {
    'es': 'Montando tu mes…', 'en': 'Building your month…', 'ca': 'Muntant el teu mes…',
    'fr': 'On prépare ton mois…', 'it': 'Stiamo montando il tuo mese…',
  });

  String get meses0 => '';
  String nombreMes(int m) => _p({
    'es': const ['', 'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'][m],
    'en': const ['', 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][m],
    'ca': const ['', 'gener', 'febrer', 'març', 'abril', 'maig', 'juny', 'juliol', 'agost', 'setembre', 'octubre', 'novembre', 'desembre'][m],
    'fr': const ['', 'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'][m],
    'it': const ['', 'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'][m],
  });
}
