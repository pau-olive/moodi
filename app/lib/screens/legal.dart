import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/legal.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';

/// Textos legales dentro de la app.
///
/// Se muestran aquí en vez de abrir el navegador: así funcionan sin conexión y
/// no hace falta ningún plugin extra. El texto sale de `core/legal.dart`, que
/// se genera desde la misma fuente que las páginas de la web, **en los cinco
/// idiomas**.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.privacidad, this.idioma});

  const LegalScreen.privacidad({super.key, this.idioma}) : privacidad = true;

  const LegalScreen.terminos({super.key, this.idioma}) : privacidad = false;

  /// Cuál de los dos documentos. El título ya no puede ir en el constructor:
  /// es texto de pantalla y depende del idioma, así que se resuelve en el
  /// `build`, que es el primer sitio donde hay contexto.
  final bool privacidad;

  /// Idioma forzado del documento. Normalmente es nulo y manda el idioma de la
  /// app; solo se usa para el enlace «leer la versión en castellano», que abre
  /// el original sin cambiar el idioma de toda la app.
  final String? idioma;

  @override
  Widget build(BuildContext context) {
    final titulo = privacidad ? context.t.legalPrivacyTitle : context.t.legalTermsTitle;
    final lang = legalIdioma(idioma ?? Localizations.localeOf(context).languageCode);
    final secciones = (privacidad ? politicaPrivacidad : terminosCondiciones)[lang]!;
    final esOriginal = lang == legalIdiomaOrigen;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: titulo, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [
                  // La fecha viaja escrita en el idioma del documento ("9 August
                  // 2026", "9 août 2026"): la etiqueta traducida y la fecha en
                  // castellano era justo la mezcla que sacó QA.
                  Text(context.t.legalLastUpdated(legalActualizado[lang]!), style: T.caption),
                  const SizedBox(height: T.s4),
                  Container(
                    padding: const EdgeInsets.all(T.s4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5F8),
                      borderRadius: T.brMd,
                      border: Border.all(color: const Color(0xFFFFD8E5)),
                    ),
                    child: Text(legalAviso[lang]!, style: T.caption.copyWith(color: T.pinkOn)),
                  ),
                  const SizedBox(height: T.s3),
                  // Qué versión es esta. En las traducciones, además, el enlace
                  // al original: un texto legal traducido no protege igual y
                  // hay que poder llegar al que manda. Mismo recuadro que en la
                  // web, para que digan lo mismo en los dos sitios.
                  Container(
                    padding: const EdgeInsets.all(T.s4),
                    decoration: BoxDecoration(
                      color: T.gray50,
                      borderRadius: T.brMd,
                      border: Border.all(color: T.gray200),
                    ),
                    child: Text.rich(
                      TextSpan(
                        style: T.caption.copyWith(color: T.gray700),
                        children: [
                          TextSpan(text: legalNotaIdioma[lang]!),
                          if (!esOriginal) ...[
                            const TextSpan(text: ' '),
                            ..._enlaceOriginal(context, lang),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: T.s6),
                  for (final (encabezado, parrafos) in secciones) ...[
                    Text(encabezado, style: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: T.s2),
                    for (final p in parrafos)
                      Padding(
                        padding: const EdgeInsets.only(bottom: T.s3),
                        child: Text(p, style: T.body.copyWith(fontSize: 15, height: 1.55, color: T.gray700)),
                      ),
                    const SizedBox(height: T.s4),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// «Read the Spanish version» como enlace de verdad: abre el mismo documento
  /// forzado a castellano, sin tocar el idioma de la app.
  List<InlineSpan> _enlaceOriginal(BuildContext context, String lang) {
    return spansConEnlaces(
      '[[original]].',
      estiloBase: T.caption.copyWith(color: T.gray700),
      estiloEnlace: const TextStyle(color: T.pink, fontWeight: FontWeight.w600),
      enlaces: {
        'original': (
          legalVerOriginal[lang]!,
          () => abrirLegal(context, privacidad: privacidad, idioma: legalIdiomaOrigen),
        ),
      },
    );
  }
}

/// Fila para abrir cualquiera de los dos textos.
void abrirLegal(BuildContext context, {required bool privacidad, String? idioma}) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => privacidad
        ? LegalScreen.privacidad(idioma: idioma)
        : LegalScreen.terminos(idioma: idioma),
  ));
}
