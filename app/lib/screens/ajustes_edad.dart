import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../state.dart';

/// S·Franja de edad — **a qué edades sales**.
///
/// Ojo con leerlo al revés, que es lo natural y es justo lo contrario: esto NO
/// recorta a quién ves tú en Cerca. Recorta a QUIÉN LE SALES. Es un ajuste de
/// privacidad —de la familia del perfil privado—, no un buscador.
///
/// De serie no filtra nada (18 a 120), como el resto de ajustes de privacidad:
/// se empieza abierto y se cierra a mano.
///
/// **Un menor (14 a 17) no la puede mover**: la suya es 14-17, fija, y es lo
/// que lo separa del mundo de los adultos en Cerca (las dos franjas no se
/// tocan nunca; las reglas y el servidor la clavan igual). Así que a un menor
/// se le explica eso y no se le enseña ningún control.
///
/// **Lo aplica el servidor.** La consulta de Cerca lleva los dos filtros y la
/// regla de `list` de `users` los exige comparando contra la edad que el
/// servidor le ha sellado en el token a quien consulta. Si esto viviera sólo
/// aquí, cualquiera se lo saltaría con un cliente hecho a mano y la promesa
/// sería falsa. Ver `cercaDe` (functions), `Repo.asegurarSelloMundo` y el comentario de
/// `match /users` en firestore.rules.
class FranjaEdadScreen extends ConsumerStatefulWidget {
  const FranjaEdadScreen({super.key});

  @override
  ConsumerState<FranjaEdadScreen> createState() => _FranjaEdadScreenState();
}

/// El tope de arriba se enseña como "y más" a partir de aquí: nadie quiere
/// elegir 97 en una ruedecilla, y por arriba lo que se dice de verdad es "no
/// me importa".
const _kTopeVisible = 80;

class _FranjaEdadScreenState extends ConsumerState<FranjaEdadScreen> {
  RangeValues? _rango;
  bool _guardando = false;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    if (me == null) return const Scaffold(body: SizedBox.shrink());
    if (me.esMenor) return _franjaFijaDeMenor(context);

    // La primera vez se toma lo que hay en la ficha; a partir de ahí manda lo
    // que se esté tocando, o mover el control se desharía solo en cuanto
    // llegara un repintado de `meProvider`.
    final r = _rango ??= RangeValues(
      me.verMeEdadMin.clamp(kMayoriaEdad, _kTopeVisible).toDouble(),
      me.verMeEdadMax.clamp(kMayoriaEdad, _kTopeVisible).toDouble(),
    );
    final min = r.start.round();
    final max = r.end.round();
    final sinFiltrar = min <= kMayoriaEdad && max >= _kTopeVisible;
    final t = context.t;
    final tope = max >= _kTopeVisible;
    // La frase entera, con las dos edades DENTRO. Antes se pegaban cuatro
    // cadenas sueltas ('Desde' + min + 'Hasta' + max), que es la manera de
    // que en francés y en italiano salga en un orden que allí no se dice.
    final franja = tope
        ? t.settingsAgeRangeSpanUp(min, _kTopeVisible)
        : t.settingsAgeRangeSpan(min, max);

    Future<void> guardar() async {
      if (_guardando) return;
      setState(() => _guardando = true);
      try {
        // Arriba del tope visible se guarda el tope de verdad: "80 y más" es
        // 120, que es lo que significa. Guardar 80 dejaría fuera a quien tiene
        // 81 sin que nadie lo haya pedido.
        await ref.read(repoProvider).setFranjaEdad(min, max >= _kTopeVisible ? kEdadMaxima : max);
        if (mounted) showToast(context, t.toastSaved);
      } catch (_) {
        if (mounted) showToast(context, t.toastSaveError);
      } finally {
        if (mounted) setState(() => _guardando = false);
      }
    }

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          children: [
            MHeader(
              back: true,
              title: t.settingsAgeRange,
              titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: [
                  const SizedBox(height: T.s4),
                  Text(t.settingsAgeRangeHelp, style: T.caption),
                  const SizedBox(height: T.s5),
                  // El resumen, en grande: es lo único que se mira de verdad.
                  Semantics(
                    label: sinFiltrar ? t.settingsAgeRangeAll : franja,
                    excludeSemantics: true,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: T.s4),
                      decoration: BoxDecoration(color: T.gray50, borderRadius: T.brMd),
                      child: Column(
                        children: [
                          Text(
                            sinFiltrar
                                ? t.settingsAgeRangeAll
                                : (tope ? t.settingsAgeRangeShortUp(min, _kTopeVisible) : '$min – $max'),
                            style: T.title.copyWith(fontSize: 20, letterSpacing: -0.3),
                            textAlign: TextAlign.center,
                          ),
                          if (!sinFiltrar) ...[
                            const SizedBox(height: 2),
                            Text(franja, style: T.caption),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: T.s4),
                  RangeSlider(
                    values: r,
                    min: kMayoriaEdad.toDouble(),
                    max: _kTopeVisible.toDouble(),
                    divisions: _kTopeVisible - kMayoriaEdad,
                    activeColor: T.pink,
                    inactiveColor: T.gray200,
                    labels: RangeLabels('$min', max >= _kTopeVisible ? '$_kTopeVisible+' : '$max'),
                    onChanged: (v) => setState(() => _rango = v),
                  ),
                  const SizedBox(height: T.s2),
                  // El mínimo no baja de 18 y conviene decir por qué: si no,
                  // parece que el control está roto. (Por debajo está el
                  // mundo de los menores, que no se cruza con éste.)
                  Text(t.settingsAgeRangeMinNote, style: T.caption.copyWith(color: T.gray500)),
                  const SizedBox(height: T.s6),
                  PrimaryButton(t.commonSave, onTap: _guardando ? null : guardar),
                  const SizedBox(height: T.s6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Lo que ve un menor: su franja, fija, y por qué. Sin control que mover.
  Widget _franjaFijaDeMenor(BuildContext context) {
    final t = context.t;
    final f = franjaDelMundo(kMundoMenor);
    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          children: [
            MHeader(
              back: true,
              title: t.settingsAgeRange,
              titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: [
                  const SizedBox(height: T.s5),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: T.s4),
                    decoration: BoxDecoration(color: T.gray50, borderRadius: T.brMd),
                    child: Text(
                      '${f.min} – ${f.max}',
                      style: T.title.copyWith(fontSize: 20, letterSpacing: -0.3),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: T.s4),
                  Text(t.settingsAgeRangeMinorFixed, style: T.caption),
                  const SizedBox(height: T.s6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
