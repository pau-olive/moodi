/// **Todo lo que en moodi convierte una fecha en texto, en un solo sitio.**
///
/// Estaba repartido: `_hhmm` en la lista de chats, otro `_hhmm` en Corazones,
/// `_hastaLas` en Home —los tres la misma línea—, `_dias` copiado en Home y en
/// Corazones, `_meses` en Corazones y otra vez en el Archivo, y **cuatro
/// escalas distintas de "hace X"** que ya no decían lo mismo:
///
///  · `historia.dart` se paraba en las HORAS, así que una historia de hace tres
///    semanas ponía "hace 504 h";
///  · `descubre_personas.dart` llegaba hasta semanas —y su comentario decía
///    expresamente que no reutilizaba la de arriba por eso;
///  · `home.dart` llegaba hasta semanas pero saltaba a semanas al séptimo día;
///  · `models.dart` (`NearbyUser.actividad`) se paraba en horas otra vez.
///
/// La misma antigüedad se leía distinta según la pantalla. Aquí hay UNA escala.
library;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' as intl;
import 'i18n.dart';

/// Días de la semana y meses salen del ARB y **no de `intl`**: la app no carga
/// datos de localización, así que un `DateFormat` sin inicializar los devuelve
/// en inglés. El índice es `DateTime.weekday - 1` (lunes = 0).
List<String> diasSemana(AppLocalizations t) => [
      t.weekdayMonday,
      t.weekdayTuesday,
      t.weekdayWednesday,
      t.weekdayThursday,
      t.weekdayFriday,
      t.weekdaySaturday,
      t.weekdaySunday,
    ];

/// El nombre del día de un `DateTime.weekday` (1 = lunes), sin poder salirse.
String diaSemana(AppLocalizations t, int weekday) =>
    diasSemana(t)[(weekday - 1).clamp(0, 6)];

List<String> mesesDelAno(AppLocalizations t) => [
      t.monthJanuary,
      t.monthFebruary,
      t.monthMarch,
      t.monthApril,
      t.monthMay,
      t.monthJune,
      t.monthJuly,
      t.monthAugust,
      t.monthSeptember,
      t.monthOctober,
      t.monthNovember,
      t.monthDecember,
    ];

/// El nombre del mes de un `DateTime.month` (1 = enero), sin poder salirse.
String mesDelAno(AppLocalizations t, int mes) =>
    mesesDelAno(t)[(mes - 1).clamp(0, 11)];

/// La hora con los dos dígitos siempre ("09:05", no "9:05"): una hora a medio
/// rellenar se lee como un error de la app.
String hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// "hace 4 min", "hace 3 h", "hace 2 d", "hace 3 sem".
///
/// **Una sola escala para toda la app.** El salto a días entra a las 24 h y el
/// salto a semanas **al mes**, no a la semana: "hace 10 d" se lee de un vistazo
/// y "hace 1 sem" pierde la mitad del dato, mientras que "hace 34 días" ya deja
/// de leerse como una cantidad y pasa a ser un número que hay que dividir.
///
/// Sin claves nuevas: `agoNow`, `agoMinutes`, `agoHours`, `agoDays` y `agoWeeks`
/// están en los cinco idiomas y son las mismas que compone
/// `discoverRequestedAgo`.
///
/// Recibe el `AppLocalizations` y no el `BuildContext` porque la llaman también
/// funciones sueltas, sin contexto (ver docs/i18n.md).
String haceTexto(AppLocalizations t, DateTime cuando) {
  final m = DateTime.now().difference(cuando).inMinutes;
  if (m < 1) return t.agoNow;
  if (m < 60) return t.agoMinutes(m);
  if (m < 60 * 24) return t.agoHours(m ~/ 60);
  final dias = m ~/ (60 * 24);
  if (dias < 30) return t.agoDays(dias);
  return t.agoWeeks(dias ~/ 7);
}

/// **La marca de tiempo de una FILA de una lista de conversaciones.**
///
/// Hoy, la hora. Esta semana, el día. Más atrás, la fecha corta.
///
/// Antes era siempre `hh:mm` **sin el día**, y eso hacía que la lista pareciera
/// mal ordenada: salía 08:09, 07:59, 07:28 y un 14:16 al final. No estaba mal
/// ordenada —el de las 14:16 era de ayer— pero se leía como si fuera de hoy más
/// tarde, y una lista que parece desordenada hace dudar de toda la pantalla.
///
/// Los nombres de día y la fecha corta salen de `intl` con el idioma de quien
/// mira, no de claves nuevas: "lun", "Mon", "lun." los sabe ya la librería, y el
/// orden de día y mes también cambia solo donde toca.
///
/// **Vive aquí porque la usan DOS listas**: las conversaciones y los grupos, que
/// desde el 21-ago van mezclados en la misma —un grupo es un chat más—. Nació
/// como `_cuando` dentro de `chat.dart`; mientras esa copia siga allí, las dos
/// tienen que decir lo mismo, así que lo suyo es que aquélla llame a ésta.
String marcaDeFila(BuildContext context, DateTime? d) {
  if (d == null) return '';
  final idioma = Localizations.localeOf(context).toLanguageTag();
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(d.year, d.month, d.day);
  final atras = hoy.difference(dia).inDays;
  if (atras <= 0) return hhmm(d);
  // Hasta una semana, el día dice más que la fecha: "mar" se sitúa solo.
  if (atras < 7) return intl.DateFormat.E(idioma).format(d);
  return intl.DateFormat.yMd(idioma).format(d);
}
