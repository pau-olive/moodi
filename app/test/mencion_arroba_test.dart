// ── MENCIONAR POR IDENTIFICADOR ─────────────────────────────────────────────
//
// El etiquetado de personas se diseñó SIN menciones `@`, y el motivo está en
// `docs/etiquetar.md`: «no hay identificador único: hay muchas Martas». Este
// fichero comprueba lo que hace que eso ya no sea verdad.
//
// Lo que NO se prueba aquí, porque no es de esta capa: que sólo se pueda
// etiquetar entre mutuos. Eso lo exige el servidor y está probado contra él en
// `qa/etiquetas-reglas.mjs`; la lista que se busca aquí ya viene filtrada a
// mutuos por `Repo.mutuos()`.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/busqueda_moodi.dart';
import 'package:moodi/core/models.dart';

AppUser _u(String uid, String nombre, String? arroba) => AppUser(
      uid: uid,
      name: nombre,
      arroba: arroba,
      city: '',
      bio: '',
      birthDate: DateTime(1990, 1, 1),
    );

void main() {
  // DOS MARTAS. Es el caso que bloqueó las menciones en su día.
  final marta1 = _u('u1', 'Marta', 'marta.ruiz');
  final marta2 = _u('u2', 'Marta', 'marta.lopez');
  final claudia = _u('u3', 'Claudia', 'claudia.demo');
  final sinArroba = _u('u4', 'Nuria', null);
  final gente = [marta1, marta2, claudia, sinArroba];

  group('la arroba desempata a dos que se llaman igual', () {
    test('por el nombre, las dos Martas siguen empatadas', () {
      final r = buscaUsuariosConArroba('marta', gente);
      expect(r.map((u) => u.uid), containsAll(['u1', 'u2']));
    });

    test('por la arroba, sale UNA y va la primera', () {
      expect(buscaUsuariosConArroba('marta.ruiz', gente).first.uid, 'u1');
      expect(buscaUsuariosConArroba('marta.lopez', gente).first.uid, 'u2');
    });

    test('con la @ delante, igual', () {
      expect(buscaUsuariosConArroba('@marta.lopez', gente).first.uid, 'u2');
      expect(buscaUsuariosConArroba('@claudia.demo', gente).first.uid, 'u3');
    });
  });

  group('la clave de confusión perdona la errata al mencionar', () {
    test('claud1a.dem0 con unos y ceros encuentra a claudia.demo', () {
      expect(buscaUsuariosConArroba('claud1a.dem0', gente).first.uid, 'u3');
      expect(buscaUsuariosConArroba('@claud1a.dem0', gente).first.uid, 'u3');
    });

    test('y las otras formas de escribir lo mismo', () {
      for (final q in ['claudiademo', 'claudia_demo', 'CLAUDIA.DEMO', 'c1audia.dem0']) {
        expect(buscaUsuariosConArroba(q, gente).first.uid, 'u3', reason: q);
      }
    });
  });

  group('lo que no cambia', () {
    test('quien no tiene arroba se sigue encontrando por su nombre', () {
      expect(buscaUsuariosConArroba('nuria', gente).first.uid, 'u4');
    });

    test('sin consulta, salen todos', () {
      expect(buscaUsuariosConArroba('', gente).length, gente.length);
    });

    test('una arroba que no tiene nadie no inventa a nadie', () {
      // Ni devuelve al primero por parecido remoto: si no casa, no casa.
      final r = buscaUsuariosConArroba('zzz.qqq.nadie', gente);
      expect(r.where((u) => u.uid == 'u1' || u.uid == 'u3'), isEmpty);
    });
  });
}
