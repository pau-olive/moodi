<p align="center"><img src="docs/cover.png" alt="moodi" width="100%"></p>

# moodi

App social para compartir tu mood con la gente que tienes cerca (50 y 500 m): eliges cómo estás, ves quién está igual a tu alrededor y le mandas tu mood para empezar a hablar. Publicada en App Store y Google Play.

![Licencia MIT](https://img.shields.io/badge/licencia-MIT-blue)
![Flutter](https://img.shields.io/badge/Flutter-3.38-02569B)
![Firebase](https://img.shields.io/badge/Firebase-emulador-FFCA28)
![Tests](https://img.shields.io/badge/tests-202%20en%20verde-brightgreen)
![Estado](https://img.shields.io/badge/estado-en%20producci%C3%B3n-brightgreen)

## Qué hace

- **Moods por cercanía**: eliges un mood del catálogo (o creas uno propio con emoji 3D) y ves quién hay a menos de 500 m, en lista o en un mapa de calles. La posición de los demás se redondea a una celda y nunca se pinta fuera del círculo, así que nadie revela dónde está exactamente.
- **Contacto por consentimiento**: no se escribe a cualquiera; se manda el mood y la conversación se abre cuando la otra persona lo acepta. Hay perfiles privados, chats solo para seguidores, bloqueos y denuncias.
- **Historias y chat**: fotos que duran 24 h con música CC0, pegatinas y filtros de realidad aumentada (ML Kit en el móvil), destacadas por carpetas, chat con notas de voz, fotos de ver una vez y grupos con administradores.
- **Dos mundos estancos por edad**: menores (14-17) y adultos nunca se ven ni se contactan; el servidor sella la edad en el token y las reglas de Firestore fallan cerrado si falta. Los menores no ven ni se ponen moods de fiesta o alcohol.
- **Moderación y arrobas**: listas de moderación en cliente y servidor, y un identificador `@` único resistente a suplantaciones (`@pau0live` choca con `@pauolive`).
- **Cinco idiomas** (es, ca, en, fr, it) con ARB y gen-l10n, modo oscuro y resumen mensual.

## Capturas

Capturas reales de la versión web contra el emulador de Firebase, con la gente de demostración que siembra `firebase/demo.sh` (nombres y avatares inventados).

| Inicio | Cerca: lista | Cerca: mapa |
|---|---|---|
| ![Inicio](docs/screenshots/01-home.png) | ![Cerca](docs/screenshots/02-cerca-lista.png) | ![Mapa](docs/screenshots/03-cerca-mapa.png) |

| Ficha de otra persona | Mi perfil | Elegir mood |
|---|---|---|
| ![Ficha](docs/screenshots/04-ficha.png) | ![Perfil](docs/screenshots/05-mi-perfil.png) | ![Moods](docs/screenshots/06-elegir-mood.png) |

## Arquitectura

```mermaid
flowchart LR
    subgraph APP["App Flutter (Android, iOS y web)"]
        UI["screens/ + widgets/"] --> ST["state.dart (Riverpod)"]
        ST --> REPO["data/repo.dart, grupos_repo, fotos"]
    end
    REPO -->|"SDK"| AUTH["Firebase Auth"]
    REPO -->|"SDK + reglas"| FS[("Cloud Firestore")]
    REPO -->|"callables"| FN["Cloud Functions (Node 22)"]
    REPO -->|"API REST"| STG["Storage (fotos, historias)"]
    FS -->|"disparadores"| FN
    FN --> FS
```

- **`app/`**: la app Flutter. `lib/core` reúne el diseño (tokens, tema, paleta), la lógica pura que se prueba sin Firebase (radio, arrobas, moderación, menores) y el acceso a backend; `lib/screens` tiene unas 40 pantallas; `lib/l10n` las traducciones.
- **`firebase/functions/`**: unas 150 funciones (callables y disparadores): cercanía y radar lejano, aceptación de moods, chats y grupos, contadores, moderación, mundos por edad, caducidad de historias y moods, borrado de cuenta.
- **`firebase/firestore.rules`** y **`storage.rules`**: unas 1.900 líneas de reglas; son la frontera real de seguridad (quién ve a quién, campos inmutables, mundos).
- **`firebase/*.js`**: siembra de la demo. Todos los documentos tienen id fijo con prefijo `demo_` y se escriben con `merge`, así que se puede relanzar sin duplicar a nadie.
- **`app/lib/core/entorno.dart`**: un único interruptor decide si la compilación va contra el emulador (`demo-moodi`, por defecto) o contra un proyecto real (por `--dart-define`).

## Tecnologías

- Flutter 3.38 / Dart 3.10, Riverpod
- Firebase: Auth, Cloud Firestore, Cloud Functions (Node 22), Storage, Emulator Suite
- flutter_map con teselas de OpenStreetMap/CARTO (sin clave de API)
- google_mlkit_face_detection (filtros AR), camera, audioplayers, record
- flutter_blue_plus y flutter_ble_peripheral (detección por Bluetooth)
- Python + Playwright para generar recursos (pegatinas, emojis 3D, música CC0)

## Puesta en marcha

Requisitos: Flutter 3.38 (canal stable), Node.js 22 o superior, Java 21 (para los emuladores de Firebase) y Chrome. Opcional: ImageMagick 7 (`magick`) para que la siembra dibuje avatares e historias; sin él usa `--sin-fotos`.

```bash
git clone https://github.com/pau-olive/moodi.git
cd moodi

# 1. Emuladores de Firebase (terminal 1). No hace falta cuenta de Google.
cd firebase
npm install              # instala firebase-tools y las dependencias de functions/
npm run emuladores       # Auth :9099, Firestore :8181, Functions :5001, Storage :9199, UI :4000

# 2. Datos de ejemplo (terminal 2)
cd firebase
npm run demo             # 36 personas, moods, historias, seguimientos y la cuenta demo
# npm run demo:sin-fotos # si no tienes ImageMagick

# 3. La app (terminal 3)
cd app
flutter pub get
flutter test             # 202 tests
flutter run -d chrome --web-port 8080
```

Abre `http://localhost:8080/?entra=demo` para entrar directamente con la cuenta de demostración (`demo@moodi.test` / `demo-moodi-123`), o regístrate con un correo cualquiera: el emulador de Auth no manda correos. Concede la ubicación al navegador para ver la gente cercana; la siembra la coloca en Barcelona y la app recoloca la demo alrededor de quien entra.

Para una compilación estática:

```bash
cd app
flutter build web --release --pwa-strategy=none
python3 -m http.server 8080 --directory build/web
```

Si `npm install` no instala `firebase-tools`, comprueba que no tienes `NODE_ENV=production` en el entorno (se saltaría las dependencias de desarrollo).

### Contra un proyecto de Firebase real

No hay ningún `google-services.json` ni `GoogleService-Info.plist` en el repositorio. La configuración entra al compilar:

```bash
flutter build web --release --pwa-strategy=none \
  --dart-define=MOODI_PROJECT_ID=tu-proyecto \
  --dart-define=MOODI_API_KEY=... \
  --dart-define=MOODI_APP_ID=... \
  --dart-define=MOODI_SENDER_ID=... \
  --dart-define=MOODI_AUTH_DOMAIN=tu-proyecto.firebaseapp.com \
  --dart-define=MOODI_STORAGE_BUCKET=tu-proyecto.appspot.com
```

Para Android/iOS firmados hace falta además `app/android/key.properties` con tu keystore y tu perfil de Apple (ambos fuera del repositorio).

## Uso

1. **Inicio**: tu mood activo, búsqueda de personas, historias y la rejilla de moods de la zona.
2. **Cerca**: lista o mapa con quién está a menos de 500 m; el filtro permite ver solo un mood. Desde cada fila se manda tu mood o un corazón.
3. **Ficha**: mood, descripción, destacadas y fotos de hoy de cada persona, con seguir, mandar mood y denunciar o bloquear.
4. **Cámara**: foto o vídeo con filtros, pegatinas, texto y música, publicada como historia de 24 h.
5. **Chat**: conversaciones aceptadas, solicitudes pendientes y grupos.
6. **Emulator UI** (`http://127.0.0.1:4000`): para ver o tocar los datos en crudo mientras usas la app.

## Estructura del repositorio

```
app/
  lib/core/          diseño, lógica pura (radio, arrobas, menores, moderación), backend
  lib/data/          repositorios de Firestore, fotos (REST de Storage), grupos
  lib/screens/       pantallas (home, cerca, chat, perfil, cámara, editor de historia...)
  lib/l10n/          ARB y localizaciones generadas (es, ca, en, fr, it)
  test/              202 tests unitarios y de widgets
  assets/            fuentes OFL, música CC0, pegatinas, emojis 3D y piezas de filtros
  vendor/            firebase_auth_web y flutter_map parcheados (licencia BSD-3 propia)
  android/ ios/ web/ proyectos de plataforma (sin claves ni ficheros de Firebase)
firebase/
  functions/         Cloud Functions (index, grupos, mundos, moderación, arrobas...)
  firestore.rules    reglas de seguridad
  demo.sh, seed*.js  siembra idempotente de la demo
tools/               generadores de recursos (pegatinas, emojis 3D, filtros, música, icono)
docs/                capturas y notas técnicas (moderación, pegatinas, idiomas)
```

## Decisiones técnicas

- **Las reglas son la seguridad, no la app.** Cualquier cosa que se pueda leer con el SDK se puede leer saltándose la interfaz, así que quién ve a quién (radio, perfiles privados, bloqueos, mundos por edad) se decide en `firestore.rules` y en funciones con el SDK de administración. Lo que las reglas no pueden calcular (por ejemplo, comparar contra un dato traído con `get()` en un `list`) se sella en las reclamaciones del token.
- **Fallar cerrado con los menores.** Una cuenta sin mundo conocido no ve a nadie ni nadie la ve. Es más incómodo que "sin dato, sin filtro", pero es la única opción defendible en una app de geolocalización abierta desde los 14 años.
- **Privacidad de la posición por diseño.** La posición de los demás se lleva al centro de su celda y luego se recorta al círculo, y hay tests que lo comprueban con cientos de puntos aleatorios: ni el redondeo saca a nadie fuera del radio ni se puede triangular a alguien más fino que su celda.
- **Un solo interruptor de entorno.** `Entorno.emulador` depende de que el id del proyecto empiece por `demo-` (la misma convención de Firebase). El parche de `vendor/firebase_auth_web` corta además cualquier llamada a Auth de producción mientras se está en demo, así que una compilación de prueba no puede tocar datos reales aunque alguien se equivoque.
- **Mapa sin claves.** Se descartó Google Maps para no depender de facturación: `flutter_map` con teselas de OpenStreetMap/CARTO funciona igual en web y en Android, con la atribución pintada en el mapa.

## Estado y siguientes pasos

En producción en App Store y Google Play. En producción, Auth y Firestore son de Firebase y las funciones y el almacenamiento de fotos corren en un servidor propio que expone la misma API (no incluido en este repositorio; aquí todo funciona con el Emulator Suite).

- No se incluyen: la landing y los textos legales, el panel de administración, el servidor de producción ni los scripts de despliegue y QA.
- Recuperar contraseña y verificar el correo usan un endpoint de ese servidor propio, así que en local no envían nada.
- La detección por Bluetooth y los filtros con ML Kit solo funcionan en Android/iOS; en web caen a la ubicación y a filtros de imagen.
- Las funciones programadas (caducidad periódica, recuentos) necesitan el emulador de Pub/Sub, que no está en la configuración por defecto; hay equivalentes HTTP (`caducarHistoriasAhora`, `caducarFotosUnaVezAhora`) para lanzarlas a mano.
- Pendiente: tests de integración automáticos contra el emulador en CI.

## Licencia

MIT, ver [LICENSE](LICENSE). Los paquetes de `app/vendor/` conservan su licencia BSD-3-Clause original; fuentes (OFL), música (CC0), emojis 3D y pegatinas tienen su procedencia y licencia en el README de cada carpeta de `app/assets/`.

## Autor

Pau Olivé - https://pau-olive.github.io - https://github.com/pau-olive
