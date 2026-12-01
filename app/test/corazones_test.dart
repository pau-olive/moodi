import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:moodi/core/models.dart';
import 'package:moodi/l10n/app_localizations.dart';
import 'package:moodi/screens/corazones.dart';
import 'package:moodi/state.dart';

/// La bandeja de corazones, que dejó de ser anónima.
///
/// Ojo con el `MaterialApp` de abajo: lleva los delegados de idioma a mano. Sin
/// ellos `context.t` revienta con un `_TypeError` dentro de `build`, y el test
/// falla por un motivo que no tiene nada que ver con lo que mira. Estaba así
/// desde antes de este cambio: las dos pruebas de este fichero llevaban un rato
/// en rojo por eso.
///
/// Lo que se comprueba aquí es la convivencia de los DOS tipos de corazón, que
/// es la parte delicada del cambio: los nuevos traen remite y salen con nombre;
/// los de antes no lo traen —se dieron bajo promesa de anonimato— y se siguen
/// enseñando contados y sin nombre.
void main() {
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);

  CorazonRecibido con(String uid, DateTime cuando) =>
      CorazonRecibido(cuando: cuando, deUid: uid);

  /// Una ficha mínima: la bandeja sólo usa nombre, foto y mood.
  AppUser ficha(String uid, String nombre) => AppUser(
        uid: uid,
        name: nombre,
        bio: '',
        city: 'Barcelona',
        birthDate: DateTime(1996, 4, 2),
      );
  CorazonRecibido sin(DateTime cuando) => CorazonRecibido(cuando: cuando);

  testWidgets('los nuevos salen con nombre y los viejos contados', (tester) async {
    final hits = <CorazonRecibido>[
      con('u_rocio', ahora.subtract(const Duration(minutes: 4))),
      con('u_saray', ahora.subtract(const Duration(minutes: 26))),
      sin(hoy.add(const Duration(hours: 1, minutes: 12))),
      sin(hoy.add(const Duration(minutes: 50))),
      sin(hoy.subtract(const Duration(hours: 2))),
      sin(hoy.subtract(const Duration(hours: 3))),
    ];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        heartHitsProvider.overrideWith((ref) => Stream.value(hits)),
        // Las fichas se dan resueltas: el test es de la pantalla, no de la red.
        quienesDieronCorazonProvider.overrideWith((ref) async => {
              'u_rocio': ficha('u_rocio', 'Rocío'),
              'u_saray': ficha('u_saray', 'Saray'),
            }),
      ],
      child: const MaterialApp(
        locale: Locale('es'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: CorazonesScreen(),
      ),
    ));
    await tester.pump();
    await tester.pump();

    expect(find.text('corazones hoy'), findsOneWidget);
    expect(find.text('${hits.length}'), findsOneWidget);
    expect(find.text('HOY'), findsOneWidget);
    expect(find.text('AYER'), findsOneWidget);

    // Con remite: nombre delante.
    expect(find.textContaining('Rocío'), findsOneWidget);
    expect(find.textContaining('Saray'), findsOneWidget);

    // Sin remite: NUNCA con un nombre puesto.
    //
    // Ya no van contados en una sola linea: desde <<una fila por corazon>>,
    // cada uno tiene la suya. Este trozo seguia esperando el recuento viejo
    // (<<2 corazones>> y una unica linea sin nombre) y llevaba fallando desde
    // ese cambio; se actualiza a lo que la pantalla hace ahora.
    //
    // Y se pide <<al menos dos>> en vez de un numero exacto a proposito: la
    // lista solo CONSTRUYE las filas que caben en pantalla, asi que un numero
    // exacto no mide la pantalla, mide el alto del aparato con el que corres
    // la prueba.
    expect(find.textContaining('de antes, sin nombre'), findsAtLeastNWidgets(2));
  });

  testWidgets('sin ninguno, el estado vacío', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        heartHitsProvider.overrideWith((ref) => Stream.value(const <CorazonRecibido>[])),
        quienesDieronCorazonProvider.overrideWith((ref) async => const <String, AppUser>{}),
      ],
      child: const MaterialApp(
        locale: Locale('es'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: CorazonesScreen(),
      ),
    ));
    await tester.pump();
    expect(find.text('Aún no tienes corazones'), findsOneWidget);
  });
}
