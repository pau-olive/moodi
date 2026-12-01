import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/telefono.dart';
import '../core/paleta.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';

/// Campo de teléfono del alta: selector de prefijo + número.
///
/// El prefijo es un botón que abre una hoja con buscador, y no un desplegable:
/// son 90 países y un `DropdownButton` de 90 filas no se puede usar con el
/// pulgar. La hoja es la misma `showMSheet` que el resto de la app.
///
/// El campo NO da error mientras escribes: sería decirte que te has equivocado
/// antes de que hayas terminado. El error lo enciende quien lo usa (el alta),
/// cuando la persona ya ha dejado de escribir o intenta continuar.
class CampoTelefono extends StatelessWidget {
  const CampoTelefono({
    super.key,
    required this.controller,
    required this.pais,
    required this.onPais,
    this.onChanged,
    this.error,
  });

  final TextEditingController controller;
  final PaisTelefono pais;
  final ValueChanged<PaisTelefono> onPais;
  final ValueChanged<String>? onChanged;
  final String? error;

  Future<void> _elegirPais(BuildContext context) async {
    final elegido = await showMSheet<PaisTelefono>(
      context,
      (c) => _HojaPaises(actual: pais),
    );
    if (elegido != null) onPais(elegido);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              button: true,
              label: '${context.t.phoneCountryTitle}: ${pais.nombre} ${pais.prefijo}',
              child: GestureDetector(
                onTap: () => _elegirPais(context),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: T.hInput,
                  padding: const EdgeInsets.symmetric(horizontal: T.s3),
                  decoration: BoxDecoration(
                    color: p.oscuro ? p.relleno : T.gray50,
                    borderRadius: T.brSm,
                    border: Border.all(color: error != null ? p.peligro : p.borde),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(pais.iso, style: T.caption.copyWith(color: p.tintaSuave, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 6),
                      Text(pais.prefijo, style: T.body.tinta(context)),
                      Icon(Icons.expand_more, size: 18, color: p.tintaSuave),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: T.s2),
            Expanded(
              child: MField(
                controller: controller,
                hint: context.t.profilePhoneHint,
                keyboardType: TextInputType.phone,
                onChanged: onChanged,
              ),
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: T.caption.copyWith(color: p.peligro)),
        ],
      ],
    );
  }
}

class _HojaPaises extends StatefulWidget {
  const _HojaPaises({required this.actual});

  final PaisTelefono actual;

  @override
  State<_HojaPaises> createState() => _HojaPaisesState();
}

class _HojaPaisesState extends State<_HojaPaises> {
  final _buscar = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  /// Busca por nombre, por código ISO y por prefijo, con y sin '+': quien sabe
  /// que lo suyo es el 34 no tiene por qué escribir "España".
  List<PaisTelefono> get _lista {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return paisesTelefono;
    final soloNumeros = soloDigitos(q);
    return paisesTelefono.where((p) {
      if (p.nombre.toLowerCase().contains(q)) return true;
      if (p.iso.toLowerCase().contains(q)) return true;
      if (soloNumeros.isNotEmpty && p.prefijo.substring(1).startsWith(soloNumeros)) return true;
      return false;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t.phoneCountryTitle, style: T.title.tinta(context)),
          const SizedBox(height: T.s3),
          MField(
            controller: _buscar,
            hint: context.t.phoneCountrySearch,
            keyboardType: TextInputType.text,
            onChanged: (v) => setState(() => _q = v),
          ),
          const SizedBox(height: T.s3),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: lista.length,
              itemBuilder: (_, i) {
                final p = lista[i];
                final elegido = p.iso == widget.actual.iso;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pop(context, p),
                  child: Container(
                    height: T.touchMin + 4,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 34,
                          child: Text(p.iso, style: T.caption.copyWith(color: context.p.tintaSuave, fontWeight: FontWeight.w600)),
                        ),
                        Expanded(child: Text(p.nombre, style: T.body.tinta(context), overflow: TextOverflow.ellipsis)),
                        Text(p.prefijo, style: T.body.copyWith(color: context.p.tintaSuave)),
                        if (elegido) ...[
                          const SizedBox(width: T.s2),
                          Icon(Icons.check, size: 18, color: context.p.accionTexto),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
