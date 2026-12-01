import 'dart:async';
import 'dart:math' as math;
// `Path` con nombre y apellido: latlong2 trae otro `Path` (una ruta de
// coordenadas) y sin el prefijo gana el suyo y el pico no compila.
import 'dart:ui' as ui show Path;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../data/fotos.dart';
// Se REUTILIZA, no se copia: quién tiene historia viva y cómo se abre el visor
// en cola ya están resueltos en Cerca y en la Home de historias. Aquí sólo se
// llaman. (`core/widgets.dart` ya tira de `screens/` por lo mismo.)
import '../screens/crear_mood.dart' show ChipMoodPropio;
import '../screens/home_historias.dart' show historiasCercaProvider, historiasVistasProvider;
// `AccionesPersona` es literalmente la columna de botones de la fila de Cerca
// (mensaje y corazón, con sus estados): el dueño la pidió también en el mapa y
// se IMPORTA, no se vuelve a dibujar. Dos copias de esos botones acabarían
// diciendo cosas distintas de la misma persona, que es exactamente lo que ya
// pasó con el aro de historia (ver `_PinPersona.conHistoria`).
import '../screens/nearby.dart' show abrirHistoriasDe, AccionesPersona;
// El sistema de emojis (la bola compuesta y el catálogo 3D) es de otro sitio:
// aquí se IMPORTA y se llama, nunca se copia ni se reimplementa. Es lo que
// hace que el mood de alguien se vea en el mapa igual que en Home y en Cerca.
import 'emoji_builder.dart' show EmojiMoodOTexto;
import 'mood_propio.dart' show coloresDeMoodPropio;
import 'globo.dart';
import 'i18n.dart';
import 'lejos.dart';
import 'busqueda.dart' show sinTildes;
import 'mood.dart';
import 'models.dart';
import 'tokens.dart';
import 'widgets.dart';

/// El pico que pega un popover a su marcador ([_PicoPopover]). Pequeño a
/// propósito: es un ancla, no un bocadillo de cómic.
const double _kPicoAncho = 14;
const double _kPicoAlto = 7;

/// Aire que se le deja a un popover contra el borde del mapa al deslizarlo
/// para que no se recorte ([_desplazaLateral]).
const double _kMargenBorde = 8;

/// Cuánto de lado queda el pico cuando el cartel se ha corrido [dx] px: si el
/// cartel se va a la derecha, el pin le queda más a la izquierda, y al revés.
/// Se topa en los cantos para que el pico no se salga del cartel.
double _alineaPico(double dx, double ancho) =>
    (-dx / ((ancho - _kPicoAncho) / 2)).clamp(-1.0, 1.0).toDouble();

/// Cuánto se tumba la cámara, en radianes. **0 deja el mapa plano** y apaga
/// todo lo del escorzo, incluida su corrección en los marcadores.
///
/// **Está a 0 a propósito, y no es que se haya olvidado encenderlo.** Llegó a
/// estar a 0,75 rad (unos 43°) y se probó en pantalla contra la versión plana:
/// el escorzo salía caro y se veía poco.
///
///  - Para tapar el trapecio hay que agrandar el mapa entero [_escorzo] veces,
///    así que **todo se rasteriza a la mitad de resolución y se estira**: las
///    fotos de los avatares, los iconos de los moods y los números de los
///    grupos salían borrosos y con los cantos dentados.
///  - Todo lo que se mide en píxeles fijos (bordes, rellenos, cuerpos de letra
///    con `clamp` por abajo) **se ve al doble**. La chapita del número de los
///    grupos acababa ocupando media chapa y mordiendo el disco: era el defecto
///    más gordo de la captura que motivó «el mapa se ve como el culo».
///  - Cuesta además un nivel de zoom de arranque, una corrección de giro en
///    cada marcador y una división en [_metrosPorPixel] que ya rompió la
///    agrupación una vez.
///
/// A cambio, sobre teselas planas de OSM, lo que se ganaba era un sesgo suave
/// que a zoom de barrio casi no se leía. Plano se ve **nítido y limpio**, que
/// es lo que se pedía. El código del escorzo se queda entero: subir esto a
/// 0,75 lo vuelve a encender sin tocar nada más.
const _inclinacion = 0.0;

/// Fuerza de la perspectiva (la entrada (3,2) de la matriz). Es lo que hace
/// que lo de arriba se vea más pequeño; sin esto, tumbar la cámara sólo
/// aplasta el mapa, que es lo que hace un escalado y no engaña a nadie.
///
/// No se puede subir a capricho: cuanto más vale, más se estrecha el borde de
/// arriba y más hay que agrandar ([_escorzo]) para que no asome el fondo. La
/// cuenta que los ata es `escorzo ≥ 1 / (cos θ − perspectiva · media_altura ·
/// sen θ)`; con 0,0007 y 43° sale 1,74 para una tarjeta de 660 px de alto y
/// 1,93 para una de 900, así que 2,0 cubre cualquier móvil con margen.
const _perspectiva = 0.0007;

/// Al tumbar el mapa, el rectángulo se convierte en un trapecio: se estrecha
/// arriba y se queda corto de alto, y por las esquinas asomaría el fondo. Se
/// agranda para que el trapecio tape de sobra el recorte; lo que sobra por
/// abajo lo corta el `ClipRRect`. A 43° hace falta el doble, y por eso
/// [_MapaMoodisState._zoomInicial] baja un nivel: agrandar es acercar, y sin
/// compensarlo el mapa arrancaría enseñando la mitad de barrio que antes.
/// Con el mapa plano vale 1: no hay trapecio que tapar.
const _escorzo = _inclinacion == 0 ? 1.0 : 2.0;

/// **El lado de tu marcador**, en píxeles. Es fijo y no encoge con el zoom: tu
/// posición no es un marcador más, es el ancla del mapa, y a zoom de comarca
/// tiene que seguir encontrándose de un vistazo.
///
/// Sube de 22 a 34 desde que ahí dentro va **tu cara** y no un punto liso (ver
/// [_MapaMoodisState._marcadorTu]). 22 px era de sobra para un disco de color,
/// pero una foto de 22 px no es una foto de nadie: 34 es exactamente lo que
/// mide un vecino a zoom de barrio ([_MapaMoodisState._tamAvatar]), que es lo
/// que pedía el encargo —salir igual que los demás—. Lo que sigue sin ser
/// igual es que el tuyo **no encoge**: de z13 hacia fuera los demás bajan a
/// 22 y tú te quedas en 34, y eso solo ya te encuentra en la comarca.
///
/// Vive aquí arriba y no dentro de [_MapaMoodisState._marcadorTu] porque lo
/// necesitan **dos** sitios: el que lo pinta y el que impide que un montón se
/// le siente encima (ver [_MapaMoodisState._reservaCentroPx]). Estaba escrito
/// a mano en el marcador, y una de las dos cuentas se habría quedado atrás.
/// Por eso agrandarlo es cambiar este número y nada más: la casilla que se te
/// reserva crece con él sola.
const double _ladoTu = 34.0;

/// Lo ancho que puede llegar a ser un montón, en anchos de marcador (ver
/// [_MapaMoodisState._juntar]). Es el freno de la cadena: sin él, fundir de
/// dos en dos acaba juntando a todo el mundo en un pegote gigante que no
/// dice dónde está nadie. Deja que un grupo se coma un poco más de lo que
/// ocupa su chapa, y ni un metro más.
const _anchoMonton = 1.35;

/// Cuánto **sobresale** un marcador de su propio lado, contando la chapita del
/// número que le cuelga de la esquina. Es lo que se le suma al umbral de
/// [_MapaMoodisState._juntar]: dos marcadores separados exactamente un lado no
/// se tapan el disco, pero **sí se pisan los números**, y en la captura del
/// dueño se veía un «22» encima de otro «22» con un «12» pegado. Si dos
/// insignias se tapan, es que esos dos grupos tenían que haber sido uno.
const _vueloChapa = 0.3;

/// ═══════════════════════════════════════════════════════════════════════════
/// LAS TRES PROPUESTAS DE ASPECTO
/// ═══════════════════════════════════════════════════════════════════════════
///
/// «El mapa se ve muy feo» se ha oído cuatro veces, y las tres primeras se
/// contestaron adivinando. Esto no adivina: son **tres direcciones distintas y
/// terminadas**, con capturas al mismo encuadre, para que el dueño señale una.
///
/// Lo que se cambia en las tres es lo mismo que se veía mal en la captura de
/// partida: **las teselas**. El estilo estándar de OpenStreetMap es un mapa de
/// carreteras y excursionismo —manchas verdes, autovías rojas, escudos de
/// carretera (BV-1414, BP-1503), triángulos de cima, cotas— y en él la gente,
/// que es lo único que importa aquí, no es lo que más se ve ni de lejos.
/// Encima, el rosa de la marca es el mismo rosa que OSM usa para las autovías.
///
///  - **[EstiloMapa.papel]** — *claro y callado*. Teselas Positron de CARTO:
///    gris papel, calles finas, sin comercios, etiquetas discretas. Nada
///    compite con las caras. Es el mapa que usan las apps de reparto y de
///    transporte, y por algo. Lleva un punto de relieve, lo justo para que la
///    ciudad no sea un plano plano.
///  - **[EstiloMapa.nieve]** — *blanco del todo*. Las mismas teselas Positron
///    pero con un **velo blanco** encima y sin relieve: las calles quedan
///    insinuadas, las etiquetas casi susurradas, y **lo único con color en
///    toda la pantalla es la gente**. Es la versión más limpia de las tres, y
///    la que más se parece a lo que se pidió («que esté en blanco»).
///  - **[EstiloMapa.gota]** — *cálido y clásico*. Teselas Voyager de CARTO
///    (crema, con carácter, pero sin el ruido de OSM) y los marcadores
///    **cambian de forma**: dejan de ser discos flotando y pasan a ser gotas
///    clavadas en el suelo, como las chinchetas de toda la vida.
///  - **[EstiloMapa.malva]** — *el papel de la app*. Positron **sin rótulos**
///    bajo un velo lila —el mismo `gray50`/`lilacSoft` con el que está pintada
///    la app entera— y los **rótulos devueltos por encima del velo**. Es la
///    respuesta al encargo de que «el mapa parezca de moodi y no de otro»: el
///    papel deja de ser el blanco de nadie y pasa a ser el violeta pálido de
///    moodi, y como los nombres de calle se pintan DESPUÉS del velo, se puede
///    apretar el velo mucho más que en [EstiloMapa.nieve] sin perder ni una
///    letra. Sin capa de relieve.
///  - **[EstiloMapa.lino]** — *crema con carácter*. Lo mismo pero sobre Voyager
///    sin rótulos y con velo crema: parques y agua se siguen adivinando en
///    color —Voyager dibuja más que Positron— pero apagados a papel de lino.
///    Es la más cálida de las claras y la que menos «pantalla» parece. Sin
///    capa de relieve.
///  - **[EstiloMapa.propio]** — *el mapa es NUESTRO*. No es un estilo encima
///    de las teselas de otro: son teselas **dibujadas por nosotros** a partir
///    de los datos en crudo de OpenStreetMap y servidas por el mismo servidor
///    que sirve la app (`tools/mapa-propio/`, y `docs/mapa-propio.md` para el
///    cómo y los números). No hay proveedor, no hay clave, no hay cupo y —lo
///    que de verdad importa— no hay el problema de licencia que tienen las
///    seis anteriores: **ninguna capa gratuita de teselas en imagen permite
///    uso comercial**, y ésta sí, porque los datos son ODbL y el dibujo es de
///    moodi. Estéticamente busca el aire que pidió el dueño: casi nada de
///    texto —sólo nombres de barrio y de pueblo, ni una calle rotulada—, seis
///    colores planos sacados de `tokens.dart`, formas simplificadas a
///    propósito y ni una sombra. El papel es el lila de la app, igual que en
///    [EstiloMapa.malva], pero aquí el color está DENTRO de la tesela y no en
///    un velo por encima, así que las calles salen blancas de verdad en vez de
///    lavadas.
///  - **[EstiloMapa.noche]** — *oscuro, con los moods encendidos*. Teselas Dark
///    Matter de CARTO. Se queda porque está terminada y puede valer para un
///    modo oscuro, pero **ya no es la de por defecto**: el mapa se veía negro
///    y el encargo del dueño fue exactamente ése, que se viera en blanco.
///
/// Lo que **no** cambia en ninguna, porque ya está bien: el mood se ve en cada
/// marcador (bola 3D o emoji del catálogo), la agrupación por solape con su
/// número, las bolitas apagadas y anónimas de la gente de lejos, la pestañita
/// al tocar a alguien con sus botones Historia y Perfil, el relieve del
/// terreno, y que todo encoja con el zoom.
///
/// **La atribución va con el estilo** ([_Paleta.atribucion]) y no es opcional:
/// las tres capas de CARTO piden citar a CARTO *además* de a OpenStreetMap, y
/// la capa de relieve sigue siendo de Esri donde se use.
///
/// **La treta de los rótulos, que es lo que hace nuevas a las dos últimas.**
/// CARTO sirve cada estilo partido en dos capas: el dibujo sin nombres
/// (`*_nolabels`) y sólo los nombres (`*_only_labels`). Poniendo el velo EN
/// MEDIO se rompe el compromiso que ataba a [EstiloMapa.nieve]: allí, subir el
/// velo para blanquear el papel apagaba también los nombres de calle, así que
/// el velo se quedó en 0,28 y el papel a medias. Con el velo en medio, el
/// papel se puede teñir cuanto haga falta y los rótulos salen enteros encima.
/// Es una URL más y ni un céntimo más: mismas teselas, mismo proveedor, misma
/// atribución (ver [_Paleta.rotulos]).
enum EstiloMapa { papel, nieve, lino, malva, propio, gota, noche, calle, atlas,
  satelite, gris, topo, relieve, humano,
  ign, mtn, francia, ciclo, sotorotulos, grisnoche,
  icgc, icgcsimple, icgcfoto, icgcfotogris, icgchibrida, oscurolimpio }

/// **La propuesta que se ve.** Cambiar esta línea —y sólo esta— cambia el mapa
/// entero: teselas, marcadores, tarjetas, botones y atribución. Es lo que hay
/// que tocar cuando el dueño elija.
///
/// **Puesta en [EstiloMapa.propio] el 21-ago-2026 al final del dia**, despues
/// de un rato en [EstiloMapa.malva]. El dueno lo dijo asi: «mejor el mapa en el
/// que estabas».
///
/// Es el mismo encargo de siempre —que el mapa **parezca de moodi y no de
/// otro**— llevado hasta el final. Malva lo contestaba con un velo lila por
/// encima de un mapa de CARTO; el propio lo contesta **desde dentro**: el papel
/// no es un tinte sobre el dibujo de otro, es el color con el que se dibuja la
/// tesela (`tools/mapa-propio/render.py`), y no hay una sola calle ni un solo
/// rotulo que no hayamos decidido nosotros. El hueco sin tesela es exactamente
/// el mismo color que la tesela, asi que la carga no se ve.
///
/// Y de paso deja de depender de la tolerancia de CARTO, que esta escrita unos
/// parrafos mas abajo en [_Paleta.atribucion] y no es un detalle: su
/// `LICENSE.md` dice que el servicio de teselas no es para uso publico
/// gratuito. Hoy sirve; el dia que dejen de servir, con el mapa propio por
/// defecto no se cae nada.
///
/// **LO QUE ESTO CUESTA, y hay que tenerlo presente:** el mapa propio **solo
/// cubre Barcelona y su area** (z11-z17, ver `docs/mapa-propio.md`). Fuera de
/// ahi no hay tesela y sale **papel liso** del color de la app —con la gente y
/// el halo encima, que se pintan igual—, no un hueco roto ni un error. Mientras
/// moodi sea de Barcelona eso es correcto; **el dia que se abra la segunda
/// ciudad hay que montar la generacion a demanda ANTES, no despues**, para que
/// el coste escale con donde hay gente y no con el territorio. Cataluna entera
/// cabria justo; Espana no cabe.
///
/// Las de CARTO siguen enteras a un `?mapa=malva` / `?mapa=nieve` /
/// `?mapa=lino` / `?mapa=papel` / `?mapa=gota` / `?mapa=noche` de distancia
/// —ninguna se ha tocado— y cambiar de idea es cambiar **esta linea y solo
/// esta**:
///
///  - [EstiloMapa.malva] es la que estaba: el papel lila de la app conseguido
///    con un velo al 50 % sobre Positron sin rotulos, y los rotulos devueltos
///    por encima. Sigue siendo la mejor de las de CARTO.
///  - [EstiloMapa.nieve] es el blanco de nadie: correcto, pero es el mismo mapa
///    gris de cualquier app de reparto.
///  - [EstiloMapa.lino] es la mas bonita suelta, pero es crema-sepia: pega con
///    un mapa de viajes, no con moodi.
///
/// La comparativa de las tres al mismo encuadre sigue en
/// `docs/qa-capturas/mapa-paletas/COMPARATIVA.png`.
/// **25-ago-2026: se deja de dibujar el mapa en casa.** Pau, despues de un dia
/// entero de rectangulos de papel: *«usa un mapa de calles de verdad, servido por otro»*.
///
/// La referencia era MapLibre GL sobre OpenFreeMap Liberty — vectorial y sin
/// clave—, como en otro proyecto web. Copiarlo tal cual no se puede: aquello es React y esto es Flutter, y
/// el equivalente seria cambiar `flutter_map` por `maplibre_gl`, o sea rehacer
/// este fichero entero. Lo que si se puede es lo que de verdad se pedia: dejar
/// de generar el mapa y usar uno de calles de verdad, servido por otro.
///
/// [EstiloMapa.gota] es Voyager de CARTO, sobre datos de OpenStreetMap: los
/// mismos datos de calles, sin clave ni registro, con CORS y citando las
/// fuentes en la esquina. Se va con el, de un plumazo, todo lo que ha dado
/// guerra hoy: el generador, el dibujante a demanda, los huecos que se
/// cacheaban, los niveles mudos y la cobertura por bbox.
///
/// Las teselas propias NO se borran y el codigo sigue entero: `?mapa=propio`
/// vuelve a ellas sin recompilar.
/// Voyager a secas ([EstiloMapa.gota]) traia el mapa de calles de cualquier
/// app: correcto y ajeno. El dueno lo corto en cuanto lo vio — *«los colores
/// del mapa ponle los de antes»*.
///
/// [EstiloMapa.lino] es el MISMO mapa y el mismo servidor, con el papel de
/// moodi puesto encima: se pide el dibujo sin nombres, se le echa un velo crema
/// al 50 % —del lado del `amberSoft` de la marca— y los nombres vuelven por
/// encima del velo en su propia capa. Sale el hueso calido del mapa de casa sin
/// volver a dibujarlo nosotros.
/// **26-ago-2026: [EstiloMapa.humano], que es el propio sin ser nuestro.**
///
/// El dueno queria el aire del mapa propio pero servido por otro. Se probo
/// [EstiloMapa.lino] y lo corto en cuanto lo vio: *«este no es verde, es
/// beige»*. Tenia razon, y se puede medir.
///
/// Sobre la MISMA tesela (z13, 4143/3057):
///
/// | | cuanto verde | como de verde se ve (saturacion) |
/// |---|---|---|
/// | **propio** | 56,3 % | **0,158** |
/// | humano | 46,9 % | 0,182 |
/// | calle | 51,3 % | 0,243 |
/// | gota / lino | 46,3 % | **0,093** |
///
/// Ahi esta la trampa: `lino` y `gota` tienen CASI TANTO verde como el propio,
/// asi que por cantidad parecian el candidato. Lo que les pasa es que el velo
/// crema se lo lava — la mitad de saturacion—, y un verde a 0,09 no se lee como
/// verde, se lee como beige. Contar pixeles verdes no bastaba; habia que mirar
/// cuanto se VEN.
///
/// `humano` es el estilo Humanitario de OSM: los mismos datos que
/// [EstiloMapa.calle] pero dibujados mas limpios, con el verde apagado de los
/// montes y la ciudad en crema. `calle` tambien es verde, pero al doble de
/// saturacion y con todo el ruido que el dueno ya corto: *«demasiada
/// informacion suelta»*.
///
/// **Y lo importante sigue siendo lo mismo: no lo dibujamos nosotros.** Esa era
/// la queja de fondo — *«el manual es terrible, es el que mas falla»*—. El
/// propio se queda entero a un `?mapa=propio` de distancia.
///
/// **No cambiar esta linea sin que lo pida el dueno.**
const EstiloMapa kEstiloMapa = EstiloMapa.humano;

/// El estilo que manda de verdad: [kEstiloMapa], salvo que la dirección traiga
/// `?mapa=papel`, `?mapa=nieve`, `?mapa=lino`, `?mapa=malva`, `?mapa=propio`,
/// `?mapa=gota` o `?mapa=noche`.
///
/// Esa puerta existe **sólo para poder sacar las capturas de las tres con un
/// único build** (`qa/mapa-propuestas.mjs`). Si el parámetro no viene, o viene
/// con algo que no es un estilo, manda la constante: nadie llega aquí por
/// accidente. Fuera de la web, `Uri.base` no trae query y también manda ella.
final EstiloMapa _estilo = EstiloMapa.values.firstWhere(
  (e) => e.name == Uri.base.queryParameters['mapa'],
  orElse: () => kEstiloMapa,
);

/// La raíz de los servicios de mapas de Esri, que sirven varios de los
/// estilos. Está aparte porque la dirección es larga y se repite: escrita a
/// mano en cada sitio, el día que cambie se queda alguna sin cambiar.
const _esri = 'https://server.arcgisonline.com/ArcGIS/rest/services';

/// Las dos del **Instituto Geográfico Nacional**. Van aparte porque son
/// peticiones WMTS con media docena de parámetros y escritas dentro del
/// `switch` no hay quien las lea. Son públicas y sin clave; la condición es
/// citarlas, y se citan (ver [_Paleta.atribucion]).
/// La base de los cuatro del **ICGC**. Se le pega el nombre de la capa y el
/// formato. `MON3857NW` es su conjunto de matrices; el nivel de zoom NO hace
/// falta rellenarlo a dos cifras (se probó: `5` y `05` dan lo mismo).
const _icgc = 'https://geoserveis.icgc.cat/servei/catalunya/mapa-base/wmts'
    '?service=WMTS&request=GetTile&version=1.0.0&style=default'
    '&tilematrixset=MON3857NW&TileMatrix={z}&TileCol={x}&TileRow={y}&layer=';

const _ign = 'https://www.ign.es/wmts/ign-base?layer=IGNBaseTodo&style=default'
    '&tilematrixset=GoogleMapsCompatible&Service=WMTS&Request=GetTile'
    '&Version=1.0.0&Format=image/png&TileMatrix={z}&TileCol={x}&TileRow={y}';
const _mtn = 'https://www.ign.es/wmts/mapa-raster?layer=MTN&style=default'
    '&tilematrixset=GoogleMapsCompatible&Service=WMTS&Request=GetTile'
    '&Version=1.0.0&Format=image/jpeg&TileMatrix={z}&TileCol={x}&TileRow={y}';

/// **La dirección de las teselas propias de [EstiloMapa.propio]**, servidas
/// por el MISMO sitio que sirve la app.
///
/// No lleva `{s}`: los subdominios existen para repartir peticiones entre
/// hosts de un CDN, y aquí no hay CDN — hay el servidor que ya está sirviendo
/// `main.dart.js`, en la misma conexión ya abierta, y cada tesela pesa la
/// décima parte de una de CARTO.
///
/// Y es RELATIVA al origen desde el que se abre la app, no una URL escrita a
/// mano, porque moodi se abre por dos nombres distintos
/// (el dominio de pruebas y `app.bemoodi.com`, ver
/// `core/backend.dart`) y las teselas cuelgan de los dos. Poner uno fijo
/// rompería el otro: por mixed content si el esquema no coincide, o por CORS.
/// Fuera de la web `Uri.base` es un `file://` y `origin` revienta, así que ahí
/// se cae al nombre de siempre.
final String _teselasPropias = () {
  final b = Uri.base;
  final web = b.scheme == 'http' || b.scheme == 'https';
  final raiz = web ? b.origin : 'https://app.bemoodi.com';
  return '$raiz/teselas/{z}/{x}/{y}.png?v=$kTeselasVersion';
}();

/// **La cosecha de teselas.** Se sube al AÑADIR o CAMBIAR teselas.
///
/// Las teselas se cachean un ano —son inmutables, y por eso el mapa vuela la
/// segunda vez—, pero **los 404 tambien se cachearon** hasta que se arreglo la
/// cabecera. Quien mirase un sitio sin cobertura antes de ese arreglo se quedo
/// con un «aqui no hay nada» guardado en el navegador durante un ano, y el
/// dia que se generan esas teselas NO las ve aparecer: sigue viendo bandas de
/// papel donde sus vecinas tienen calles.
///
/// Cambiar este numero cambia la direccion de TODAS las teselas, asi que el
/// navegador las pide de cero y el veneno caduca en el acto. Es una linea, no
/// hay que pedirle a nadie que vacie la cache, y las que ya tenia buenas se
/// vuelven a bajar una sola vez.
///
///   2 · 24-ago-2026 · Cataluna z11-z15 y el mundo z0-z10
///   3 · 24-ago-2026 · la TIERRA del mundo lejano deja de ser papel
///   4 · 24-ago-2026 · repintado entero: paleta de mapa de calles
///   5 · 25-ago-2026 · el HUECO se cacheaba un ano. La tesela transparente se
///       servia con `no-store` y `end_headers` le anadia encima
///       `max-age=31536000, immutable` — las dos cabeceras a la vez—, asi que
///       quien pasara por una zona mientras el dibujante a demanda iba lento se
///       quedaba el agujero guardado y no volvia a pedir la tesela NUNCA,
///       aunque estuviera dibujada un segundo despues. Es el rectangulo de
///       papel que solo veia el dueno: no salia ni en el servidor ni en un
///       navegador recien abierto porque el veneno estaba en SU cache. El
///       arreglo va en `panel/serve.py`; esta linea es lo que cura a los que ya
///       lo tienen dentro.
///   6 · 25-ago-2026 · z8-z10 dejan de salir MUDAS. Los niveles lejanos se
///       dibujaban del pkl del mundo (`mundo2.py`, Natural Earth), que trae
///       `via: []` y `sitio: []`: cero carreteras y cero nombres hasta z11, y
///       al cruzarlo aparecia todo de golpe — la transicion que el dueno vio
///       «rara». Ahora z8-z10 se dibujan sobre Cataluna y z18-z19 tienen
///       rotulos. Sube la cosecha porque las mudas ya estaban guardadas como
///       `immutable` en los navegadores que hubieran pasado por ahi.
///   7 · 25-ago-2026 · el RECTANGULO DE PAPEL DEL BORDE. El dibujante elegia
///       la fuente que TOCARA la tesela y luego pintaba la metatesela entera
///       de 8x8 con ella: lo que caia fuera del recuadro de esa fuente salia
///       del color del papel. 37.488 teselas mal dibujadas, en franjas rectas
///       de una metatesela de ancho pegadas a los bordes de `cataluna.pkl` y
///       de `capas.pkl`. Se borraron para que se rehagan, pero **se llaman
///       igual** y se sirven `immutable`: sin subir la cosecha, quien ya las
///       tuviera seguiria viendo el agujero un ano. Es literalmente lo que
///       dijo el dueno: *«a los nombres no se cambia»*.
const kTeselasVersion = 7;

/// Consulta de prueba para el buscador de personas, por la misma puerta que
/// [_estilo]: `?buscar=Saray`.
///
/// Existe porque el **campo** del buscador vive en `screens/nearby.dart`, que
/// es de otro agente: hasta que se enganche allí, ésta es la única forma de
/// enseñar en una captura qué hace el mapa cuando se busca a alguien. En
/// cuanto la pantalla pase un [MapaMoodis.filtro] de verdad, **manda ese** y
/// esto no se mira (ver `_MapaMoodisState._consulta`).
final String _buscarQA = Uri.base.queryParameters['buscar'] ?? '';

/// **El globo, APAGADO** (25-ago-2026). `?globo=1` para volver a verlo.
///
/// Se montó por encargo —*«al mundo me refiero a la esfera y todo»*— y el dueño
/// lo cortó al usarlo: *«una vez en modo bolita no deja ampliar y se ve gris;
/// mejor que se vea el mapa sin gris»*. Las dos quejas eran ciertas y las dos
/// salen de lo mismo: **el globo no es una vista del mapa, es una vista que
/// TAPA el mapa**.
///
///  · **No dejaba ampliar** porque el botón de + sube el zoom un cuarto cada
///    vez. Estando en 0, salir del planeta costaba doce toques, y a ojo eso no
///    es «cuesta doce toques», es «el botón no hace nada».
///  · **Se veía gris** porque alrededor de la bola no hay mapa: hay el papel de
///    la app. En una pantalla llena de mapa, media pantalla de papel se lee
///    como que algo no ha cargado — y la app llevaba una semana enseñando
///    justamente eso cuando fallaba.
///
/// Lo que queda en su sitio: alejar del todo enseña el **mundo plano**, que es
/// mapa de verdad de lado a lado y no tiene ninguno de los dos problemas.
///
/// Se volvió a encender con esas dos cosas resueltas (el + salta fuera de una
/// vez, y alrededor de la bola hay noche y no papel), y **el dueño lo cortó
/// otra vez el 25-ago**: *«quita el modo esfera»*. Van tres, y las tres por lo
/// mismo de fondo: el globo es bonito y **no es el mapa**. Quien está mirando
/// dónde hay gente a 500 m no necesita un planeta; alejar del todo tiene que
/// enseñar mapa, y el mundo plano de z2 llena la pantalla de lado a lado.
///
/// El código y los 22 KB de tierra se quedan, y se siguen comprobando solos
/// (`test/globo_test.dart`, seis giros). No es código muerto: es una vista
/// apagada, a un `?globo=1` de distancia. Lo que NO se puede es dejarla puesta
/// por defecto una cuarta vez sin que él la pida.
final bool _globoEncendido = Uri.base.queryParameters['globo'] == '1';

/// Todo lo que cambia de una propuesta a otra, en un solo sitio. Se consulta
/// siempre por [_estilo], nunca por `kEstiloMapa`: así la puerta de la query
/// vale para el mapa entero y no sólo para las teselas.
extension _Paleta on EstiloMapa {
  /// Las teselas del mapa de calles. Las tres son de CARTO sobre datos de
  /// OpenStreetMap: gratuitas, con CORS abierto y sin clave de API, que es la
  /// razón por la que en su día se eligió OSM y no Google.
  String get teselas => switch (this) {
        EstiloMapa.papel => 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png',
        // La misma capa que papel: lo que la vuelve blanca es el velo
        // ([_Paleta.velo]), no otras teselas. Así las dos claras se comparan
        // de verdad —mismo dibujo, distinta cantidad de tinta— y no hay que
        // pedirle a nadie una capa nueva.
        EstiloMapa.nieve => 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png',
        // Las dos nuevas piden el dibujo SIN rótulos: los nombres vuelven en
        // su propia capa por encima del velo ([_Paleta.rotulos]).
        EstiloMapa.malva => 'https://{s}.basemaps.cartocdn.com/light_nolabels/{z}/{x}/{y}.png',
        EstiloMapa.lino =>
          'https://{s}.basemaps.cartocdn.com/rastertiles/voyager_nolabels/{z}/{x}/{y}.png',
        // La única que no le pide nada a nadie: la dibujamos nosotros.
        EstiloMapa.propio => _teselasPropias,
        EstiloMapa.gota => 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
        EstiloMapa.noche => 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
        // ── LOS DOS NORMALES (25-ago-2026) ─────────────────────────────────
        //
        // El dueno, despues de ver Voyager: *«funciona bien pero es horrible,
        // ponle colores normales de mapa normal»*. Todo lo de arriba es la
        // misma familia -CARTO, con o sin velo-, y toda esa familia tiene el
        // suelo calido. Estos dos NO son de CARTO y no llevan velo ninguno:
        // son el mapa tal y como lo dibuja su servidor.
        //
        // `calle` es el OpenStreetMap de toda la vida, el que sale al entrar en
        // openstreetmap.org: bosques verdes, agua azul, carreteras de colores.
        // Sin `{s}`: los subdominios de OSM estan desaconsejados desde que
        // sirven por HTTP/2, donde repartir entre hosts ya no gana nada.
        EstiloMapa.calle => 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        // `atlas` es el callejero de Esri: suelo gris muy claro, parques
        // verdes, agua azul. Es el que mas se parece a Google Maps de los que
        // no piden clave. Ojo al orden: su direccion va {z}/{y}/{x}, al reves.
        EstiloMapa.atlas =>
          'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
        // ── LOS CINCO DE LA SEGUNDA TANDA (26-ago-2026) ────────────────────
        //
        // El dueño, tras ver los nueve primeros: *«¿no tienes ninguno más?»*.
        // Todos éstos están probados uno a uno contra su servidor: contestan
        // 200, mandan `Access-Control-Allow-Origin: *` y **no piden clave ni
        // registro**, que es la condición de siempre.
        //
        // `satelite` es foto de verdad. No es un estilo del mapa: es otra cosa,
        // y en un mapa de gente puede leerse mucho mejor que cualquier dibujo.
        EstiloMapa.satelite =>
          '$_esri/World_Imagery/MapServer/tile/{z}/{y}/{x}',
        // `gris` es lo contrario de todo lo demás: el mapa más callado que hay.
        // Suelo gris clarísimo y nada más; los nombres van en su propia capa
        // ([_Paleta.rotulos]). Va aquí por lo que dijo el dueño del OSM de toda
        // la vida: *«demasiada información suelta»*.
        EstiloMapa.gris =>
          '$_esri/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}',
        // `topo` es el topográfico de Esri: relieve sombreado, verde y curvas.
        EstiloMapa.topo =>
          '$_esri/World_Topo_Map/MapServer/tile/{z}/{y}/{x}',
        // `relieve` es OpenTopoMap: el de montaña, con curvas de nivel y
        // caminos. Es el más cargado de todos; está por si le gusta el aire de
        // mapa de excursión.
        EstiloMapa.relieve => 'https://tile.opentopomap.org/{z}/{x}/{y}.png',
        // `humano` es el estilo Humanitario de OSM: los mismos datos que
        // `calle` pero dibujados más limpios y más cálidos, con menos ruido.
        EstiloMapa.humano => 'https://tile-a.openstreetmap.fr/hot/{z}/{x}/{y}.png',
        // ── LA TERCERA TANDA (26-ago-2026) ─────────────────────────────────
        //
        // El dueño, después de ver los catorce: *«¿no hay ninguno más?»*. Sí.
        // Se probaron dieciocho candidatos y sobrevivieron éstos seis; los
        // demás se cayeron por motivos que conviene no volver a descubrir:
        // NatGeo y World_Terrain de Esri contestan «Map data not yet available»
        // a este zoom, World_Shaded_Relief es SÓLO el sombreado (no hay mapa
        // debajo), DeLorme da 404, ÖPNV no manda CORS y Wikimedia contesta 403
        // («restricted to Wikimedia projects»).
        //
        // `ign` es el mapa BASE OFICIAL de España, del Instituto Geográfico
        // Nacional. Sin clave, con CORS y de una administración pública: es el
        // más sólido de todos en cuanto a quién hay al otro lado.
        EstiloMapa.ign => _ign,
        // `mtn` es el Mapa Topográfico Nacional escaneado, el de toda la vida:
        // manchas rosas de casco urbano y curvas de nivel. Es una imagen de un
        // mapa de papel, así que a zoom de calle se ve lo que se ve.
        EstiloMapa.mtn => _mtn,
        // `francia` es el estilo francés de OSM: los mismos datos que
        // [EstiloMapa.calle] dibujados más suaves y con más verde.
        EstiloMapa.francia => 'https://a.tile.openstreetmap.fr/osmfr/{z}/{x}/{y}.png',
        // `ciclo` es CyclOSM: bosque, y las rutas ciclistas en azul por encima.
        EstiloMapa.ciclo =>
          'https://a.tile-cyclosm.openstreetmap.fr/cyclosm/{z}/{x}/{y}.png',
        // `sotorotulos` es Voyager con los nombres DEBAJO del dibujo: sale más
        // limpio que [EstiloMapa.gota] sin perder los nombres.
        EstiloMapa.sotorotulos =>
          'https://{s}.basemaps.cartocdn.com/rastertiles/voyager_labels_under/{z}/{x}/{y}.png',
        // `grisnoche` es el lienzo oscuro de Esri: una nocturna más callada que
        // [EstiloMapa.noche], sin los colores de CARTO.
        EstiloMapa.grisnoche =>
          '$_esri/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
        // ── LOS DE CASA: EL ICGC (26-ago-2026) ─────────────────────────────
        //
        // El Institut Cartogràfic i Geològic de Catalunya. Sin clave, con CORS
        // y de una administración pública, igual que el IGN — pero con el
        // detalle de aquí, que es donde vive moodi.
        //
        // **Su límite, y hay que tenerlo delante:** sólo cubren CATALUÑA. Fuera
        // no hay tesela y se ve el papel. Mientras moodi sea de Barcelona da
        // igual; el día que se abra otra ciudad, estos cuatro dejan de valer
        // como mapa único. Es exactamente la misma atadura que tenía
        // [EstiloMapa.propio], sólo que aquí no la dibujamos nosotros.
        //
        // Y ojo con la dirección: es WMTS con parámetros, el conjunto de
        // matrices se llama `MON3857NW` y el formato tiene que ser **png**
        // (con `image/jpeg` contestan 400, también en las ortofotos).
        // `topografic` y `topografic-gris` salen en las capacidades pero
        // contestan 400 con cualquier formato: no están, no insistir.
        EstiloMapa.icgc => '${_icgc}estandard&format=image/png',
        EstiloMapa.icgcsimple => '${_icgc}simplificat&format=image/png',
        // La ortofoto oficial: foto aérea de Cataluña, con más detalle aquí que
        // la del mundo de [EstiloMapa.satelite].
        EstiloMapa.icgcfoto => '${_icgc}orto&format=image/png',
        EstiloMapa.icgcfotogris => '${_icgc}orto-gris&format=image/png',
        // **La híbrida**: la foto con las calles y los nombres encima, que es lo
        // que todo el mundo tiene en la cabeza cuando dice «el satélite».
        EstiloMapa.icgchibrida => '${_icgc}orto-hibrida&format=image/png',
        // Una nocturna sin los colores de CARTO: sólo el dibujo, en negro.
        EstiloMapa.oscurolimpio =>
          'https://{s}.basemaps.cartocdn.com/dark_nolabels/{z}/{x}/{y}.png',
      };

  /// **Sólo los nombres**, para pintarlos POR ENCIMA del velo, o `null` si esta
  /// paleta no separa rótulos y dibujo.
  ///
  /// Es el truco entero de [EstiloMapa.malva] y [EstiloMapa.lino], y sale
  /// gratis: CARTO publica cada estilo también partido (`*_nolabels` y
  /// `*_only_labels`), mismo servidor, misma licencia, misma atribución. Sin
  /// esto, el velo y los rótulos pelean —el velo que blanquea el papel apaga
  /// también las calles— y ése era el techo de [EstiloMapa.nieve]: se quedó en
  /// un velo del 28 % porque al 45 % ya no se leía «Carrer de Sant Antoni».
  ///
  /// El orden en [_MapaMoodisState._lienzo] es lo único que importa: dibujo →
  /// relieve → velo → **rótulos** → halo → gente. Los rótulos van por debajo
  /// de las personas a propósito: un nombre de calle nunca puede tapar una
  /// cara.
  String? get rotulos => switch (this) {
        EstiloMapa.malva => 'https://{s}.basemaps.cartocdn.com/light_only_labels/{z}/{x}/{y}.png',
        EstiloMapa.lino =>
          'https://{s}.basemaps.cartocdn.com/rastertiles/voyager_only_labels/{z}/{x}/{y}.png',
        // El gris de Esri viene SIN nombres a propósito (es un lienzo). Sin
        // esta capa el mapa no dice dónde está nada.
        EstiloMapa.gris =>
          '$_esri/Canvas/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
        _ => null,
      };

  /// **El color del hueco.** Lo que se ve mientras la tesela viaja, y en el
  /// primer fotograma antes de que llegue ninguna.
  ///
  /// El valor de fábrica de [flutter_map] es un gris `0xFFE0E0E0`, y era
  /// **medio motivo del parpadeo de la primera carga**: el mapa entraba en
  /// gris cemento y se aclaraba de golpe cuando llegaban las teselas. Puesto
  /// del color del papel de cada propuesta, la carga deja de ser un cambio de
  /// escena y pasa a ser un dibujo que aparece sobre su propio fondo.
  Color get fondoHueco => switch (this) {
        EstiloMapa.papel => const Color(0xFFF6F4F2),
        EstiloMapa.nieve => const Color(0xFFFBFAF9),
        // El papel de la app, literalmente: `T.gray50` es el fondo de casi
        // todas las pantallas de moodi.
        EstiloMapa.malva => const Color(0xFFF7F5FC),
        EstiloMapa.lino => const Color(0xFFFBF5EC),
        // Aquí el color del hueco no es una aproximación: es EXACTAMENTE el
        // papel con el que se dibujan las teselas propias (`render.py`, PAPEL).
        // Por eso el generador ni siquiera escribe las teselas que salen lisas
        // —media montaña y medio mar de fondo— : el hueco las dibuja igual de
        // bien y son megabytes y peticiones que no existen.
        EstiloMapa.propio => const Color(0xFFF6F2EA),
        EstiloMapa.gota => const Color(0xFFF7F3EC),
        EstiloMapa.noche => const Color(0xFF14121A),
        // El papel de OSM y el gris claro de Esri, sacados de sus propias
        // teselas: mientras la tesela viaja se ve su mismo fondo.
        EstiloMapa.calle => const Color(0xFFF2EFE9),
        EstiloMapa.atlas => const Color(0xFFF2F2F2),
        // El satélite entra en negro: sobre foto, un hueco claro es un fogonazo.
        EstiloMapa.satelite => const Color(0xFF0E1116),
        EstiloMapa.gris => const Color(0xFFF3F3F3),
        EstiloMapa.topo => const Color(0xFFF0EDE5),
        EstiloMapa.relieve => const Color(0xFFF7F5EF),
        EstiloMapa.humano => const Color(0xFFF5F3EE),
        EstiloMapa.ign => const Color(0xFFF2F1EC),
        EstiloMapa.mtn => const Color(0xFFF4F1E8),
        EstiloMapa.francia => const Color(0xFFF3F1E9),
        EstiloMapa.ciclo => const Color(0xFFF1F0E8),
        EstiloMapa.sotorotulos => const Color(0xFFFAF7F0),
        EstiloMapa.grisnoche => const Color(0xFF23262B),
        EstiloMapa.icgc => const Color(0xFFF3F2EE),
        EstiloMapa.icgcsimple => const Color(0xFFF5F4F0),
        // Sobre foto, el hueco va oscuro: uno claro sería un fogonazo.
        EstiloMapa.icgcfoto || EstiloMapa.icgcfotogris ||
        EstiloMapa.icgchibrida => const Color(0xFF12151A),
        EstiloMapa.oscurolimpio => const Color(0xFF14121A),
      };

  /// **El velo.** Una lámina de color plano por encima de las teselas y por
  /// debajo de la gente, o `null` para no pintar nada.
  ///
  /// Existe por [EstiloMapa.nieve]: bajarle la tinta a Positron sin cambiar de
  /// proveedor. Un blanco al 40 % deja las calles como una insinuación y las
  /// etiquetas legibles pero calladas, que es justo lo que se pedía cuando se
  /// dijo que las calles no compitieran con las caras.
  ///
  /// Va **dentro** del mapa, entre la capa de teselas y las de marcadores: por
  /// encima lavaría las caras y los moods, que son lo único que no se puede
  /// tocar.
  Color? get velo => switch (this) {
        // Baja de 0,40 a 0,28. A 0,40 el velo se sumaba al halo rosa de los
        // 500 m y dentro del círculo —que es justo donde se mira— el mapa se
        // iba en rosa pálido: el dueño lo vio «lavadísimo». A 0,28 las calles
        // vuelven y el papel sigue siendo blanco.
        EstiloMapa.nieve => T.white.withValues(alpha: 0.28),
        // Las dos nuevas pueden apretar el velo el doble que nieve porque los
        // rótulos se pintan DESPUÉS ([_Paleta.rotulos]): lo que se apaga es el
        // dibujo, no los nombres. 0,50 es donde las calles se quedan en una
        // insinuación y el papel ya es del color de la paleta y no del de
        // CARTO.
        //
        // El lila no es un lila cualquiera: está entre `T.gray50` (el fondo de
        // la app) y `T.lilacSoft`, así que el mapa se lee como una pantalla
        // más de moodi y no como un mapa incrustado.
        EstiloMapa.malva => const Color(0xFFEFE9FB).withValues(alpha: 0.50),
        // Crema, del lado del `amberSoft` de la marca. Sobre Voyager, que
        // dibuja parques y agua con más color que Positron, el velo cálido los
        // deja adivinarse en vez de borrarlos.
        EstiloMapa.lino => const Color(0xFFFDF3E4).withValues(alpha: 0.50),
        _ => null,
      };

  /// Cuatro subdominios y no tres como OSM: CARTO sirve a/b/c/d. Reparten las
  /// peticiones para que el navegador no deje media pantalla en gris esperando
  /// turno (el límite de conexiones en paralelo es **por host**).
  ///
  /// [EstiloMapa.propio] no tiene: su URL no lleva `{s}` porque no hay un CDN
  /// al otro lado, y una lista sobrante haría que `flutter_map` intentara
  /// sustituir un hueco que no existe.
  ///
  /// [EstiloMapa.calle] y [EstiloMapa.atlas] tampoco: sus direcciones no
  /// llevan `{s}` (ver [teselas]).
  static const _sinSubdominios = {
    EstiloMapa.propio, EstiloMapa.calle, EstiloMapa.atlas,
    EstiloMapa.satelite, EstiloMapa.gris, EstiloMapa.topo,
    EstiloMapa.relieve, EstiloMapa.humano,
    EstiloMapa.ign, EstiloMapa.mtn, EstiloMapa.grisnoche,
    // `francia` y `ciclo` sí tienen a/b/c pero su dirección los lleva escritos
    // a mano (`a.tile...`), así que aquí van como si no.
    EstiloMapa.francia, EstiloMapa.ciclo,
    EstiloMapa.icgc, EstiloMapa.icgcsimple, EstiloMapa.icgcfoto,
    EstiloMapa.icgcfotogris, EstiloMapa.icgchibrida,
  };
  List<String> get subdominios =>
      _sinSubdominios.contains(this) ? const [] : const ['a', 'b', 'c', 'd'];

  /// Hasta qué zoom hay tesela de verdad. CARTO llega a 20; por encima se
  /// estira la última, y el tope de la app es 18 de todas formas.
  ///
  /// Las propias llegan a **17** y no a 20, y es una decisión de disco, no de
  /// pereza: cada nivel más cuadruplica el número de teselas, así que z18 solo
  /// costaría cuatro veces todo lo demás junto. A cambio, del 17 al 18 —que es
  /// el tope de la app— se estira la última, y en un mapa de colores planos y
  /// sin rótulos de calle eso casi no se ve (un mapa lleno de texto sí se
  /// notaría: el texto estirado canta). Los números están en
  /// `docs/mapa-propio.md`.
  /// Hasta que zoom hay teselas DE VERDAD. Por encima, el mapa estira la
  /// ultima, que se ve borrosa.
  ///
  /// El propio estaba en 17 y el mapa llegaba a 18, asi que el ultimo nivel era
  /// siempre un estiron: el dueno lo vio como «no se amplia bien», y midiendo
  /// el detalle a lo largo de un zoom se ve caer del 14 % al 5,6 % y quedarse
  /// plano ahi. Comparado con un mapa VECTORIAL -teselas, nitidas
  /// a cualquier escala- la diferencia canta.
  ///
  /// Sube a 19 porque desde que las teselas se dibujan a demanda ya no hay que
  /// generarlas por adelantado: si alguien llega a z19, se le dibuja z19. Antes
  /// esto habria sido multiplicar por dieciseis el mapa entero para los pocos
  /// que se acercan tanto.
  ///
  /// [EstiloMapa.calle] y [EstiloMapa.atlas] llegan a 19: pedirles un 20 es un
  /// 404 seguro, y una tesela que falla ahora se reintenta cuatro veces antes
  /// de rendirse (PARCHE DE MOODI en `vendor/flutter_map`), o sea cuatro
  /// peticiones inutiles por tesela. Mejor decirle al mapa la verdad y que
  /// estire la ultima.
  int get maxNativoTeselas => switch (this) {
        EstiloMapa.propio => 19,
        EstiloMapa.calle || EstiloMapa.atlas => 19,
        // El satélite es el único que llega de verdad más arriba.
        EstiloMapa.satelite => 19,
        EstiloMapa.gris || EstiloMapa.topo => 16,
        EstiloMapa.relieve => 17,
        EstiloMapa.humano => 19,
        EstiloMapa.ign => 19,
        // El MTN es una imagen escaneada: por encima de 17 no hay más dibujo,
        // sólo grano.
        EstiloMapa.mtn => 17,
        EstiloMapa.francia || EstiloMapa.ciclo => 19,
        EstiloMapa.grisnoche => 16,
        EstiloMapa.icgc || EstiloMapa.icgcsimple => 19,
        EstiloMapa.icgcfoto || EstiloMapa.icgcfotogris ||
        EstiloMapa.icgchibrida => 19,
        _ => 20,
      };

  /// **Obligatoria y visible.** Los datos son de OpenStreetMap (ODbL), las
  /// teselas vectoriales de las que salen estas imágenes son de OpenMapTiles y
  /// el estilo es de CARTO. Donde hay capa de relieve se cita también a Esri;
  /// donde no la hay, se le quita su parte.
  ///
  /// **Faltaba OpenMapTiles**, y no es cortesía: el `LICENSE.md` del repo de
  /// estilos de CARTO pide literalmente los tres créditos —«CARTO ·
  /// OpenMapTiles · OpenStreetMap contributors»— y aquí se ponían dos.
  /// Comprobado en la fuente el 21-ago-2026.
  ///
  /// **Y un aviso que no es de código.** Ese mismo `LICENSE.md` dice que el
  /// servicio de teselas de CARTO «is restricted to CARTO enterprise customers
  /// and Non-Profit GRANTS only and is not available for free public use», y
  /// sus docs describen una marca de agua «API key required» para quien pida
  /// sin clave. Hoy (21-ago-2026) el CDN sirve sin clave y sin marca de agua,
  /// así que esto funciona; pero es tolerancia, no derecho, y el día que la
  /// activen el mapa se llena de marcas de agua sin avisar. Queda escrito aquí
  /// porque quien cambie estas URLs es quien tiene que saberlo. Las salidas
  /// reales, si llega el caso: pagar (Stadia con lista de dominios, o MapTiler)
  /// o pasarse a teselas vectoriales de OpenFreeMap —que sí permite uso
  /// comercial gratis, pero no sirve imágenes—.
  ///
  /// La tabla entera de proveedores, con lo que costaría cada mudanza, está en
  /// `docs/mapa-teselas.md`. Aquí queda el resumen porque es donde lo va a leer
  /// quien toque estas URLs; allí, porque es donde se mira el día que se decida
  /// lanzar.
  ///
  /// **[EstiloMapa.propio] cita a uno solo, y sigue siendo obligatorio.** No
  /// hay CARTO porque no hay estilo de CARTO, y no hay OpenMapTiles porque no
  /// se pasa por sus teselas vectoriales: se lee el `.osm.pbf` en crudo. Queda
  /// OpenStreetMap, que es de donde salen los datos, y su licencia (ODbL)
  /// **exige** el crédito visible pase lo que pase — es justo la condición a
  /// cambio de la cual se puede usar comercialmente y sin pagar. Quitarlo no
  /// es ahorrarse una línea, es dejar de tener derecho a usar el mapa.
  String get atribucion => switch (this) {
        EstiloMapa.propio => '© OpenStreetMap contributors',
        // No son de CARTO, asi que citarles a ellos seria mentir y ademas
        // dejaria sin credito a quien de verdad sirve el dibujo.
        EstiloMapa.calle => '© OpenStreetMap contributors',
        EstiloMapa.atlas => 'Esri · © OpenStreetMap contributors',
        EstiloMapa.satelite => 'Esri · Maxar · Earthstar Geographics',
        EstiloMapa.gris => 'Esri · © OpenStreetMap contributors',
        EstiloMapa.topo => 'Esri · © OpenStreetMap contributors',
        EstiloMapa.relieve =>
          '© OpenStreetMap · SRTM · © OpenTopoMap (CC-BY-SA)',
        EstiloMapa.humano => '© OpenStreetMap · Teselas: HOT',
        // Las dos del IGN son de una administración pública y su condición de
        // uso es citarla. No es opcional.
        EstiloMapa.ign || EstiloMapa.mtn => 'Instituto Geográfico Nacional (IGN)',
        EstiloMapa.francia => '© OpenStreetMap · Teselas: OSM France',
        EstiloMapa.ciclo => '© OpenStreetMap · Teselas: CyclOSM',
        EstiloMapa.sotorotulos => '© OpenStreetMap · © OpenMapTiles · © CARTO',
        EstiloMapa.grisnoche => 'Esri · © OpenStreetMap contributors',
        // Los cuatro del ICGC son de una administración pública y su licencia
        // (CC BY 4.0) exige citarla. No es opcional.
        EstiloMapa.icgc || EstiloMapa.icgcsimple || EstiloMapa.icgcfoto ||
        EstiloMapa.icgcfotogris || EstiloMapa.icgchibrida =>
          'Institut Cartogràfic i Geològic de Catalunya (CC BY 4.0)',
        EstiloMapa.oscurolimpio => '© OpenStreetMap · © OpenMapTiles · © CARTO',
        _ => relieve == 0
            ? '© OpenStreetMap · © OpenMapTiles · © CARTO'
            : '© OpenStreetMap · © OpenMapTiles · © CARTO · Relieve: Esri',
      };

  /// Opacidad de la capa de sombreado del terreno (Esri World Hillshade), o 0
  /// para no pedirla siquiera.
  ///
  /// En [EstiloMapa.noche] va a 0 **a propósito**: el hillshade es una imagen
  /// en grises claros, así que sobre un mapa negro no hunde los valles, los
  /// **aclara** — el relieve saldría al revés y de paso deslavaría el negro que
  /// es toda la gracia del estilo. En los dos claros sí hace lo suyo, y en
  /// Positron se nota más que sobre OSM porque debajo ya no hay manchas verdes
  /// con las que pelearse.
  double get relieve => switch (this) {
        // Positron es tan pálido que el hillshade se nota mucho más que sobre
        // OSM: a 0,20 ya no era relieve, era un velo gris verdoso encima del
        // papel. A 0,14 seguía tiñendo — en la captura del 20-ago el mapa
        // «claro» salía gris verdoso, no blanco, y el encargo fue justo ése.
        // A 0,09 se adivinan las laderas de Collserola y el papel se queda
        // blanco, que es lo que manda.
        EstiloMapa.papel => 0.09,
        // Nieve no lleva relieve: sería contradecir el velo. Sin capa de Esri,
        // además, son 30-40 peticiones menos por pantalla.
        EstiloMapa.nieve => 0.0,
        // Ninguna de las dos nuevas pide relieve: el carácter se lo da el
        // velo, y el hillshade de Esri es gris — sobre un papel teñido
        // ensuciaría el tinte, que es justo lo único que las hace suyas. De
        // paso, son 30-40 peticiones menos por pantalla y una fuente menos que
        // citar.
        EstiloMapa.malva => 0.0,
        EstiloMapa.lino => 0.0,
        // Las propias tampoco: el estilo entero se apoya en que no hay ni una
        // sombra en todo el mapa, que es media razón de que parezca de una app
        // y no de un atlas.
        EstiloMapa.propio => 0.0,
        EstiloMapa.gota => 0.24,
        EstiloMapa.noche => 0.0,
        // Ninguno de los dos normales lo lleva: ya traen su propio sombreado
        // en el dibujo, y el gris de Esri encima los ensuciaria.
        EstiloMapa.calle => 0.0,
        EstiloMapa.atlas => 0.0,
        // Ninguno de los cinco nuevos: o traen su propio relieve (topo,
        // relieve), o el gris de Esri encima los ensuciaría (gris, humano), o
        // no tiene ningún sentido (satelite).
        EstiloMapa.satelite => 0.0,
        EstiloMapa.gris => 0.0,
        EstiloMapa.topo => 0.0,
        EstiloMapa.relieve => 0.0,
        EstiloMapa.humano => 0.0,
        EstiloMapa.ign => 0.0,
        EstiloMapa.mtn => 0.0,
        EstiloMapa.francia => 0.0,
        EstiloMapa.ciclo => 0.0,
        EstiloMapa.sotorotulos => 0.0,
        EstiloMapa.grisnoche => 0.0,
        EstiloMapa.icgc => 0.0,
        EstiloMapa.icgcsimple => 0.0,
        EstiloMapa.icgcfoto => 0.0,
        EstiloMapa.icgcfotogris => 0.0,
        EstiloMapa.icgchibrida => 0.0,
        EstiloMapa.oscurolimpio => 0.0,
      };

  /// El mapa es oscuro: las tarjetas, los botones y la atribución se van con
  /// él. Una tarjeta blanca sobre un mapa negro se lee, pero deslumbra y
  /// rompe el estilo en cuanto se toca a alguien.
  /// El satélite entra aquí: sobre foto aérea, las tarjetas y los textos
  /// necesitan el mismo trato que sobre el mapa negro o no se leen.
  static const _oscuros = {
    EstiloMapa.noche, EstiloMapa.satelite, EstiloMapa.grisnoche,
    EstiloMapa.icgcfoto, EstiloMapa.icgcfotogris, EstiloMapa.icgchibrida,
    EstiloMapa.oscurolimpio,
  };
  bool get oscuro => _oscuros.contains(this);

  /// Los marcadores de personas y de grupos son gotas clavadas en el suelo en
  /// vez de discos centrados en su punto (ver [_PintaGota]).
  bool get gota => this == EstiloMapa.gota;

  /// Cada persona lleva un halo difuminado del color de su mood. Sólo en
  /// oscuro: sobre un mapa claro un aura de color no brilla, ensucia.
  bool get aura => this == EstiloMapa.noche;

  /// Fondo de tarjetas, botones y pastilla de atribución.
  Color get superficie => oscuro ? const Color(0xFF201B2C) : T.white;

  /// Texto sobre [superficie].
  ///
  /// Hubo aquí un `tintaSuave` para lo secundario. Se queda sin usuarios al
  /// darle contraste a la atribución —que era su único sitio— y se va: un tono
  /// que no pinta nada es una invitación a volver a usarlo donde no toca.
  Color get tinta => oscuro ? T.white : T.ink;

  /// Filete de los botones perfilados.
  Color get bordeSuave => oscuro ? const Color(0xFF3B3450) : T.gray200;

  /// La bolita anónima de la gente de fuera del radio: relleno y filete.
  ///
  /// Se mantiene **apagada** en las cuatro —es lo que dice «con esto no puedes
  /// hacer nada»—, pero el tono depende del papel:
  ///
  ///  - En **oscuro**, un disco casi negro sobre un mapa casi negro desaparece:
  ///    sube un punto y lleva un filete tenue para recortarse del fondo.
  ///  - En **claro** pasaba lo contrario y era el defecto más gordo del mapa
  ///    blanco: `gray700` sobre `ink` es prácticamente negro, y veinte de esos
  ///    sobre papel no eran ambiente, eran **manchas de tinta** — pesaban más
  ///    que las caras, que son lo único que importa. Ahora es una perla gris
  ///    media con **filete blanco**: se recorta igual de bien contra el papel y
  ///    contra una calle, se lee «lejos, sin identidad» de un vistazo, y deja
  ///    de robarle el primer plano a la gente de tu radio.
  ///
  /// Sigue sin color y sigue sin identidad, que es lo que tenía que decir.
  Color get ambienteAlto => oscuro ? const Color(0xFF554D66) : const Color(0xFF9C95AF);
  Color get ambienteBajo => oscuro ? const Color(0xFF2B2538) : const Color(0xFF5B5470);
  Color? get ambienteFilete =>
      oscuro ? T.white.withValues(alpha: 0.16) : T.white.withValues(alpha: 0.92);

  /// La atmósfera: una **viñeta** que hunde los cuatro cantos y deja el centro
  /// limpio.
  ///
  /// Sustituye al velo blanco que había arriba, que no contaba profundidad
  /// ninguna: sobre teselas planas leía como niebla de fallo de render, y
  /// encima deslavaba justo la franja donde se pinta la gente de más al norte.
  /// Una viñeta sí es un recurso de foto y de cartel, y no toca el centro.
  Gradient get vineta => switch (this) {
        // En claro la viñeta es un recurso muy fácil de pasarse: al 0,07 sobre
        // un mapa ya gris de por sí, los cantos se ensuciaban y el conjunto
        // leía «apagado» en vez de «con foco». Al 0,05 sigue empujando la
        // mirada al centro sin que se pueda decir de dónde sale la sombra.
        EstiloMapa.papel => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, T.ink.withValues(alpha: 0.05)],
            stops: const [0.62, 1],
          ),
        // Nieve la lleva casi al mínimo, y en violeta y no en tinta: sobre un
        // blanco tan alto, una sombra neutra se ve sucia y una fría se ve
        // como papel bueno.
        EstiloMapa.nieve => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, const Color(0xFF6B6580).withValues(alpha: 0.055)],
            stops: const [0.66, 1],
          ),
        // La viñeta se tiñe con la paleta, no con tinta neutra: sobre un papel
        // de color, una sombra gris se ve sucia y una del mismo tono se ve como
        // el borde de una hoja buena.
        EstiloMapa.malva => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, const Color(0xFF5B4A86).withValues(alpha: 0.075)],
            stops: const [0.62, 1],
          ),
        EstiloMapa.lino => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, const Color(0xFF7A5A32).withValues(alpha: 0.085)],
            stops: const [0.60, 1],
          ),
        // La misma sombra teñida que malva, y por lo mismo: sobre un papel
        // lila una sombra gris se ve sucia. Un punto más floja porque aquí el
        // papel es un pelín más oscuro de salida.
        EstiloMapa.propio => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, const Color(0xFF5B4A86).withValues(alpha: 0.065)],
            stops: const [0.64, 1],
          ),
        EstiloMapa.gota => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, const Color(0xFF3A2416).withValues(alpha: 0.13)],
            stops: const [0.58, 1],
          ),
        EstiloMapa.noche => RadialGradient(
            radius: 0.98,
            colors: [Colors.transparent, const Color(0xFF06030E).withValues(alpha: 0.55)],
            stops: const [0.38, 1],
          ),
        // La misma que gota: una sombra de tinta muy floja en los cantos.
        // Sobre foto, la viñeta puede apretar como en la nocturna: hunde los
        // cantos y saca a la gente del fondo.
        EstiloMapa.satelite => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, T.ink.withValues(alpha: 0.28)],
            stops: const [0.55, 1],
          ),
        // Las tres fotos del ICGC se tratan como el satélite: viñeta fuerte.
        EstiloMapa.icgcfoto ||
        EstiloMapa.icgcfotogris ||
        EstiloMapa.icgchibrida =>
          RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, T.ink.withValues(alpha: 0.28)],
            stops: const [0.55, 1],
          ),
        EstiloMapa.oscurolimpio => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, T.ink.withValues(alpha: 0.26)],
            stops: const [0.58, 1],
          ),
        EstiloMapa.grisnoche => RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, T.ink.withValues(alpha: 0.26)],
            stops: const [0.58, 1],
          ),
        EstiloMapa.calle ||
        EstiloMapa.atlas ||
        EstiloMapa.gris ||
        EstiloMapa.topo ||
        EstiloMapa.relieve ||
        EstiloMapa.humano ||
        EstiloMapa.ign ||
        EstiloMapa.mtn ||
        EstiloMapa.francia ||
        EstiloMapa.ciclo ||
        EstiloMapa.sotorotulos ||
        EstiloMapa.icgc ||
        EstiloMapa.icgcsimple =>
          RadialGradient(
            radius: 1.0,
            colors: [Colors.transparent, T.ink.withValues(alpha: 0.05)],
            stops: const [0.62, 1],
          ),
      };

  /// **Tus 500 m, tratados como algo bonito.** Antes era un borde rosa y se
  /// quitó por sucio; vuelve como un halo: tres discos concéntricos de rosa
  /// casi transparente que se van encendiendo hacia el centro (un degradado no
  /// se puede pedir en un círculo de mapa, tres alturas sí), y un filete
  /// finísimo en el de 500 m que es el que marca la frontera de verdad.
  ///
  /// Explica sin escribirlo la regla del mapa: dentro hay personas con foto y
  /// se pueden tocar; fuera hay ambiente y no.
  double get haloRelleno => switch (this) {
        // Sube de 0,040 a 0,055: quitado el velo del hillshade, el papel es más
        // blanco y el rosa de antes se quedaba en nada. Es el único elemento
        // que explica la regla de los 500 m, así que tiene que verse.
        EstiloMapa.papel => 0.055,
        // Sobre nieve iba a 0,065 para compensar un velo del 40 %. Con el velo
        // en 0,28 ya no hace falta tanto, y tres discos a 0,065 sumaban dentro
        // de los 250 m un rosa que se comía el mapa.
        EstiloMapa.nieve => 0.050,
        // Sobre un papel ya teñido, el rosa del halo tiene que subir un punto
        // o se confunde con el propio tinte del papel y deja de marcar nada.
        EstiloMapa.malva => 0.060,
        EstiloMapa.lino => 0.055,
        // Como malva: el papel ya está teñido, así que el rosa tiene que subir
        // o deja de marcar la frontera de los 500 m.
        EstiloMapa.propio => 0.060,
        EstiloMapa.gota => 0.045,
        EstiloMapa.noche => 0.075,
        EstiloMapa.calle => 0.050,
        EstiloMapa.atlas => 0.050,
        // Sobre foto el rosa tiene que subir o se pierde entre los colores.
        EstiloMapa.satelite => 0.080,
        EstiloMapa.gris => 0.055,
        EstiloMapa.topo => 0.050,
        EstiloMapa.relieve => 0.050,
        EstiloMapa.humano => 0.050,
        EstiloMapa.ign => 0.055,
        EstiloMapa.mtn => 0.060,
        EstiloMapa.francia => 0.050,
        EstiloMapa.ciclo => 0.055,
        EstiloMapa.sotorotulos => 0.050,
        EstiloMapa.grisnoche => 0.075,
        EstiloMapa.icgc => 0.055,
        EstiloMapa.icgcsimple => 0.055,
        EstiloMapa.icgcfoto || EstiloMapa.icgcfotogris ||
        EstiloMapa.icgchibrida => 0.080,
        EstiloMapa.oscurolimpio => 0.075,
      };
  double get haloFilete => switch (this) {
        EstiloMapa.papel => 0.20,
        EstiloMapa.nieve => 0.22,
        EstiloMapa.malva => 0.26,
        EstiloMapa.lino => 0.24,
        EstiloMapa.propio => 0.26,
        EstiloMapa.gota => 0.20,
        EstiloMapa.noche => 0.36,
        EstiloMapa.calle => 0.22,
        EstiloMapa.atlas => 0.22,
        EstiloMapa.satelite => 0.38,
        EstiloMapa.gris => 0.22,
        EstiloMapa.topo => 0.22,
        EstiloMapa.relieve => 0.22,
        EstiloMapa.humano => 0.22,
        EstiloMapa.ign => 0.24,
        EstiloMapa.mtn => 0.26,
        EstiloMapa.francia => 0.22,
        EstiloMapa.ciclo => 0.24,
        EstiloMapa.sotorotulos => 0.22,
        EstiloMapa.grisnoche => 0.36,
        EstiloMapa.icgc => 0.24,
        EstiloMapa.icgcsimple => 0.24,
        EstiloMapa.icgcfoto || EstiloMapa.icgcfotogris ||
        EstiloMapa.icgchibrida => 0.38,
        EstiloMapa.oscurolimpio => 0.36,
      };
}

/// S21 · **El mapa**: cartografía de verdad con la gente encima.
///
/// Antes esto era un plano inventado —una retícula girada, tres anillos y unas
/// cuñas— y el encargo fue cambiarlo por un mapa como el de Maps: calles con
/// nombre, arrastrar y hacer zoom por toda la ciudad, y ver también los moods
/// de los barrios donde no estás.
///
/// ## Qué mapa y por qué ése
///
/// [flutter_map] con teselas de **OpenStreetMap**, no Google Maps: no hace
/// falta clave de API ni cuenta de facturación, y el mismo código sirve en web
/// y en Android. A cambio hay dos obligaciones que **no son opcionales**:
///
///  - La **atribución** («© OpenStreetMap contributors») va visible sobre el
///    mapa, siempre. Es la condición de la licencia ODbL de los datos, no un
///    crédito de cortesía; sin ella no se pueden usar las teselas.
///  - La política de uso de las teselas: `User-Agent` propio (aquí, el
///    `userAgentPackageName` del [TileLayer]) y nada de descargas masivas. Por
///    eso el zoom tiene tope y el ambiente se pide con retardo, no en cada
///    píxel que se arrastra.
///
/// ## Las dos reglas conviven a la vista
///
/// Lo que cambia con la distancia no es la escala, es **qué se puede saber**, y
/// el círculo rosa de 500 m es lo que lo explica sin tener que leerlo:
///
///  - **Dentro** hay personas: foto, aro del color de su mood y toque que abre
///    la ficha. Su marcador se coloca redondeado a [kCeldaFinaM] metros (ver
///    `core/lejos.dart`): sobre un mapa real, el punto exacto de alguien es su
///    portal, y la lista nunca ha dicho más que "a menos de 50 m".
///  - **Fuera** no hay personas, hay celdas: un punto del color del mood que
///    manda y nada más — sin foto, sin nombre, sin edad. Tocarlo no abre nada;
///    no es que falte implementarlo, es que no debe existir. En su lugar,
///    saca un popover anclado a esa celda con el mood — icono y texto — que
///    se cierra tocando otra celda o el mapa vacío (ver `_lejosAbierto` en
///    `_MapaMoodisState`). Su posición la redondea el **servidor** a una
///    celda de [kCeldaGruesaM] metros y es lo único que baja al móvil.
///
/// ## El zoom manda en el tamaño y en la agrupación
///
/// Un marcador de tamaño fijo en píxeles miente al alejar: a zoom 11 la
/// pantalla cubre decenas de kilómetros y cuarenta caras de 40 px tapan la
/// ciudad entera. Aquí el zoom decide dos cosas a la vez (ver `_escala` y
/// `_juntar`):
///
///  - **Cuánto miden** los marcadores: encogen al alejar y crecen al acercar,
///    con tope por abajo (que sigan viéndose y tocándose) y por arriba.
///  - **Cuántos son**: la gente que caería encima de otra se junta en un solo
///    marcador de grupo con el mood que manda y el número. Al acercar, el
///    grupo se deshace solo, porque ya cabe cada uno en su sitio.
///
/// La agrupación no es un paquete de clustering ni una rejilla, es la
/// pregunta directa: **¿se taparían en pantalla?** (ver [_juntar]). Fue una
/// rejilla y se veía el fallo — dos personas a un píxel, pero a lados
/// distintos de una raya, salían pintadas la una encima de la otra.
///
/// ## Que no se vea plano
///
/// Con teselas de OpenStreetMap no hay 3D de verdad: son imágenes planas, no
/// geometría, así que no se pueden levantar edificios ni inclinar el terreno
/// como hacen Google o Mapbox con teselas vectoriales. Lo que sí se puede es
/// **contar** la profundidad, y aquí se cuenta de cuatro maneras:
///
///  - **La cámara va tumbada** ([_enEscorzo]): una matriz con perspectiva
///    sobre el mapa entero, teselas y marcadores a la vez, para que el suelo
///    se vea en fuga y lo de arriba quede al fondo. Lo caro de esto no es
///    inclinarlo, es que los marcadores no se tumben con él: cada uno se gira
///    al revés sobre sus pies, ver [_Volumen].
///  - **Los marcadores tienen volumen** ([_Volumen]): sombra proyectada en el
///    suelo —ésa sí se tumba, que está pintada en el terreno—, el pin flotando
///    un poco por encima de ella, y el tamaño corregido según la altura en
///    pantalla.
///  - **El terreno tiene relieve**: una segunda capa de teselas al 30 % con el
///    sombreado de Esri (World Hillshade) encima de las calles de OSM, así que
///    los montes dejan de ser una mancha verde plana. **Usarla cambia la
///    atribución**, y por eso la esquina dice ahora «© OpenStreetMap ·
///    Relieve: Esri»: son dos fuentes, se citan las dos.
///  - **El fondo tiene bruma**: un velo claro en la franja de arriba que se
///    desvanece hacia el centro, más una viñeta muy floja abajo. Es lo mismo
///    que hace la perspectiva aérea en un cuadro: lo lejano se lava.
///
/// Lo que **no** se hizo fue cambiar el mapa de calles entero por un estilo de
/// excursionismo. OpenTopoMap y parecidos traen relieve de serie, pero con
/// curvas de nivel, cotas y sendas encima: el relieve se ganaba a costa de que
/// no se leyeran las calles, que es lo que de verdad hay que leer aquí. Los
/// estilos con hillshade de Stadia o Mapbox piden clave y cuenta, que es justo
/// lo que se evitó al elegir OSM. La capa suelta de Esri da el relieve sin
/// tocar el mapa de debajo y sin clave, y sirve las teselas con CORS abierto.
///
/// Si el escorzo llegara a estorbar, [_inclinacion] a 0 lo deja plano y apaga
/// también su corrección en los marcadores; lo demás sigue funcionando.
class MapaMoodis extends StatefulWidget {
  const MapaMoodis({
    super.key,
    required this.centro,
    required this.people,
    required this.puntos,
    required this.conHistoria,
    required this.onPersona,
    required this.onVista,
    this.yo,
    this.filtro = '',
  });

  /// Tu posición real. Es el centro del círculo de 500 m y el sitio al que
  /// devuelve el botón de volver.
  final LatLng centro;

  /// **Tu propio perfil**, para pintarte a ti con tu foto y tu mood
  /// ([_MapaMoodisState._marcadorTu]).
  ///
  /// Viene de fuera y no de `meProvider`, aunque el dato salga de ahí: este
  /// mapa es un `StatefulWidget` de toda la vida, no un `ConsumerState`, y
  /// convertirlo entero a Riverpod para leer un nombre y una foto es mover
  /// mucho para ganar poco. Quien lo monta (`screens/nearby.dart`) ya está
  /// mirando `meProvider` en la misma línea en la que saca tus coordenadas,
  /// así que se lo pasa hecho.
  ///
  /// `null` mientras el perfil no ha llegado —o si no hubiera—: entonces tu
  /// marcador se cae al punto rosa de siempre, que es mejor que un hueco justo
  /// donde estás tú.
  final AppUser? yo;

  /// Gente de tu radio, con identidad. Se pueden tocar.
  final List<NearbyUser> people;

  /// Celdas anónimas de fuera del radio. NO se pueden abrir.
  final List<MoodPunto> puntos;

  /// Quién tiene historia viva ahora mismo. Es lo único que lleva anillo de
  /// color: el aro es "hay algo que mirar", igual que en la Home y en Cerca.
  /// Sin historia, la foto va limpia — un aro en todo el mundo no distingue
  /// nada y llenaba el mapa de rosquillas.
  ///
  /// El aro **ya no decide qué hace tocar**: tocar a alguien abre siempre su
  /// popover ([_PopoverPersona]) y es desde ahí desde donde se entra en la
  /// historia o en la ficha. El aro sigue siendo la promesa —"aquí hay algo
  /// que ver"— y el popover la cumple con un botón. Por eso el mapa se sigue
  /// bajando las historias enteras: con la lista de uids se puede pintar el
  /// aro, pero no abrir el visor.
  final Set<String> conHistoria;

  /// Abrir la ficha de alguien. Lo llama el botón «Perfil» del popover, ya no
  /// el toque directo sobre el marcador.
  final void Function(NearbyUser) onPersona;

  /// Se avisa con la ventana que se está mirando (centro y radio en metros)
  /// para que se pida el ambiente de ESA zona: el encargo era poder mirar
  /// otros barrios, no sólo el tuyo. Va con retardo y con umbral, ver
  /// [_programarVista].
  final void Function(LatLng centro, double radioMetros) onVista;

  /// **Lo que se ha escrito en el buscador de personas** de la cabecera de
  /// Cerca, o cadena vacía si no hay nada escrito.
  ///
  /// Va con valor por defecto **a propósito**: el buscador vive en
  /// `screens/nearby.dart`, que es de otro, y así el mapa acepta el filtro
  /// desde hoy sin que nadie tenga que tocar nada para que siga compilando.
  /// Mientras no se le pase, el mapa se comporta exactamente como antes.
  ///
  /// En la **lista**, buscar quita a quien no coincide. En el **mapa** no:
  /// quitar gente del mapa deja huecos que se leen como «ahí no hay nadie», que
  /// es mentira. Aquí buscar **resalta**, que es lo que hace un mapa:
  ///
  ///  - quien coincide se queda a plena luz, con un aro rosa alrededor, y
  ///    **se sale de la agrupación**: nunca se esconde dentro de un grupo, por
  ///    mucho que el zoom junte a sus vecinos. Si lo estás buscando, tiene que
  ///    verse;
  ///  - todo lo demás —personas, grupos y bolitas de ambiente— se atenúa, sin
  ///    desaparecer: se sigue viendo que el barrio tiene gente;
  ///  - si sólo coincide **una** persona, la cámara va a ella ([_irAlUnico]).
  ///    Con varias no: mover el mapa a una de ellas sería elegir por ti.
  ///
  /// La regla de coincidencia es [coincidePersona], y es **la misma** que debe
  /// usar la lista, o las dos vistas dirían cosas distintas de la misma
  /// búsqueda.
  final String filtro;

  @override
  State<MapaMoodis> createState() => _MapaMoodisState();
}

/// **La regla del buscador de personas**, en un solo sitio para que la lista y
/// el mapa filtren igual.
///
/// Coincide si el nombre **contiene** lo escrito, sin acentos y sin mayúsculas.
/// Contiene y no empieza-por: la gente se busca por el trozo que recuerda, y
/// medio nombre de pila es lo más habitual. Con la consulta vacía coincide
/// todo el mundo, que es lo que hace que no buscar no filtre nada.
///
/// La usa `screens/nearby.dart` para recortar la lista y este mapa para decidir
/// a quién resalta.
bool coincidePersona(String nombre, String consulta) {
  final q = sinTildes(consulta);
  return q.isEmpty || sinTildes(nombre).contains(q);
}

class _MapaMoodisState extends State<MapaMoodis> {
  final MapController _mapa = MapController();
  Timer? _retardo;

  // ── SE FUE EL REMEDIO DEL `reset` (25-ago-2026) ────────────────────────
  //
  // Aqui vivia un `StreamController` que disparaba [TileLayer.reset] 400 ms
  // despues de cada gesto que cambiara el zoom, para sacar a la capa del «ya
  // tengo lo que hace falta». Se publico como remedio del rectangulo de papel,
  // se midio, y **no curaba**. Ahora que se conoce la causa (ver la nota del
  // rectangulo, mas abajo) se sabe ademas que era ACTIVAMENTE malo:
  //
  // `reset` llama a `removeAll`, o sea que tira TODAS las teselas, tambien las
  // del nivel anterior. Y las del nivel anterior son justamente el respaldo que
  // tapa el hueco mientras las nuevas llegan. Con el reset puesto, cada cambio
  // de zoom dejaba la pantalla sin respaldo durante un instante, y cualquier
  // tesela que no volviera (una peticion abortada, un hueco del dibujante) se
  // quedaba de papel sin nada debajo.
  //
  // Lo que cura de verdad esta en `vendor/flutter_map/.../tile_image.dart`
  // (PARCHE DE MOODI): una tesela rota deja de taparle el sitio a su padre, y
  // se vuelve a pedir sola.

  /// Última ventana por la que ya se preguntó. Sirve para no repetir la
  /// pregunta mientras el dedo arrastra.
  LatLng? _pedidoCentro;
  double _pedidoRadio = 0;

  /// La celda de fuera que se acaba de tocar, si hay alguna: el popover con su
  /// mood se pinta anclado a ELLA y a nadie más — sólo una a la vez. Se cierra
  /// tocando otra vez la misma celda o tocando el mapa en cualquier otro sitio
  /// (`onTap` de `MapOptions`, más abajo). No hace falta limpiarla a mano
  /// cuando llega un ambiente nuevo: `_marcadorPopoverLejos` comprueba que la
  /// celda siga en `widget.puntos` antes de pintar nada.
  MoodPunto? _lejosAbierto;

  /// La persona cuyo marcador se acaba de tocar, si hay alguna. Mismo trato
  /// que [_lejosAbierto] —uno solo a la vez, se cierra tocando otra vez el
  /// mismo marcador o el mapa vacío— porque es el mismo gesto: el dueño pidió
  /// «cuando pulso un perfil en el mapa me ha de salir una pestañita de ahí»,
  /// y la pestañita que ya existía es la de las celdas de fuera.
  ///
  /// Se guarda el **uid** y no la persona: la lista de Cerca se refresca sola
  /// cada pocos segundos y llega con objetos nuevos, así que un `identical`
  /// contra el anterior cerraría el popover solo. Con el uid, el popover
  /// sobrevive al refresco y encima se pinta con los datos recién llegados.
  String? _personaAbierta;

  /// Cierra lo que hubiera abierto. Los dos popovers son excluyentes: dos
  /// carteles a la vez sobre el mapa no se sabe a cuál señalan.
  void _cerrarPopovers() {
    if (_lejosAbierto == null && _personaAbierta == null) return;
    setState(() {
      _lejosAbierto = null;
      _personaAbierta = null;
    });
  }

  /// Zoom de arranque: el que deja el círculo de 500 m casi tocando los bordes
  /// de la tarjeta. Más lejos, la gente de tu radio se amontona en un pegote en
  /// el centro y no se distingue a nadie; más cerca, el círculo no cabe y se
  /// pierde de vista el borde, que es lo que explica la regla.
  /// Arranca alejado a propósito: a 15 la pantalla cubría poco más de tus
  /// 500 m y el ambiente de fuera quedaba fuera de cuadro, así que parecía
  /// que no había nadie. A 14 entran los 2 km de la franja anónima.
  /// Baja de 14 a 13 al tumbar la cámara: el escorzo obliga a agrandar el mapa
  /// [_escorzo] veces para tapar el trapecio, y agrandar es acercar. Sin
  /// restar ese nivel, el mapa arrancaría enseñando la mitad de barrio.
  static const _zoomInicial = _inclinacion == 0 ? 14.0 : 13.0;

  /// Zoom con el que se están pintando AHORA los marcadores. No es el zoom
  /// exacto de la cámara: es el de la cámara **redondeado a [_pasoZoom]**, y
  /// ésa es toda la gracia (ver [_quizaRedibujar]).
  double _zoomVista = _zoomInicial;

  /// Si ahora mismo se está mirando el planeta. Ver [_zoomGlobo].
  bool _enGlobo = false;

  /// Cuánto tiene que moverse el zoom para que merezca la pena rehacer los
  /// marcadores. Un pellizco de dos dedos suelta un evento por fotograma; si
  /// cada uno hiciera `setState`, se recalcularían las rejillas de agrupación
  /// 60 veces por segundo para un cambio de tamaño que el ojo no ve. Con un
  /// cuarto de nivel hay como mucho cuatro redibujados por nivel de zoom —
  /// suficiente para que el encogido se vea continuo, y 28 estados posibles en
  /// todo el recorrido de [_minZoom] a [_maxZoom] en vez de infinitos.
  ///
  /// No sirve un `Timer` como el de [_programarVista]: aquello se puede
  /// permitir esperar a que la mano pare porque es una petición de red; los
  /// marcadores tienen que seguir al dedo mientras dura el gesto.
  static const _pasoZoom = 0.25;

  /// Lo que se está buscando: lo que manda la pantalla y, sólo si no manda
  /// nada, la consulta de prueba de la dirección ([_buscarQA]).
  String get _consulta => widget.filtro.isNotEmpty ? widget.filtro : _buscarQA;

  /// ¿Hay algo escrito en el buscador? Es lo que enciende el resaltado: sin
  /// consulta, ni se atenúa nada ni se resalta a nadie.
  bool get _buscando => _consulta.trim().isNotEmpty;

  /// ¿Coincide esta persona con lo que se ha escrito? Con el buscador vacío,
  /// `false` para todo el mundo: nadie está «resaltado» si no se busca nada.
  bool _coincide(NearbyUser p) => _buscando && coincidePersona(p.name, _consulta);

  @override
  void dispose() {
    _retardo?.cancel();
    _mapa.dispose();
    super.dispose();
  }

  /// Si la búsqueda deja **una sola** persona, se va a ella: buscar a alguien y
  /// que su marcador esté fuera de cuadro no sirve de nada. Con varias
  /// coincidencias no se mueve nada, porque ir a una de ellas sería elegir por
  /// quien busca; ahí basta con que sean las únicas encendidas.
  ///
  /// Sin cambiar el zoom: se respeta el encuadre que tuviera puesto. Y se
  /// dispara sólo cuando **cambia** la consulta, no en cada `build`, o el mapa
  /// se recolocaría solo mientras se arrastra.
  @override
  void didUpdateWidget(MapaMoodis oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filtro == widget.filtro) return;
    _cerrarPopovers();
    if (!_buscando) return;
    final hallados = [
      for (final p in widget.people)
        if (coincidePersona(p.name, _consulta) && p.lat != null && p.lng != null) p,
    ];
    if (hallados.length != 1) return;
    final p = hallados.single;
    final g = posAproximada(p.uid, p.lat!, p.lng!, kCeldaFinaM);
    _mapa.move(LatLng(g.lat, g.lng), _mapa.camera.zoom);
    _programarVista();
  }

  /// Pide el ambiente de la ventana actual, pero **con freno**: 500 ms después
  /// de que la mano pare, y sólo si de verdad se ha ido a otro sitio (más de
  /// un tercio del radio) o ha cambiado mucho el alcance. Sin esto, arrastrar
  /// el mapa dispararía una llamada por fotograma — y de paso una descarga de
  /// teselas que la política de uso de OSM no admite.
  void _programarVista() {
    _retardo?.cancel();
    _retardo = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final camara = _mapa.camera;
      final centro = camara.center;
      final radio = const Distance().as(LengthUnit.Meter, centro, camara.visibleBounds.northEast);
      final anterior = _pedidoCentro;
      if (anterior != null) {
        final movido = const Distance().as(LengthUnit.Meter, anterior, centro);
        final cambioRadio = (radio - _pedidoRadio).abs() / (_pedidoRadio == 0 ? 1 : _pedidoRadio);
        if (movido < _pedidoRadio / 3 && cambioRadio < 0.35) return;
      }
      _pedidoCentro = centro;
      _pedidoRadio = radio;
      widget.onVista(centro, radio);
    });
  }

  /// Redibuja los marcadores si el zoom ha cambiado lo bastante. Se llama en
  /// CADA evento del mapa (también en los de arrastre, que no tocan el zoom:
  /// entonces sale por el `if` sin hacer nada y no cuesta un `setState`).
  void _quizaRedibujar(MapEvent e) {
    final z = (e.camera.zoom / _pasoZoom).roundToDouble() * _pasoZoom;
    if (z == _zoomVista) return;
    setState(() {
      _zoomVista = z;
      if (z <= _zoomGlobo) {
        _enGlobo = true;
      } else if (z >= _zoomSalirGlobo) {
        _enGlobo = false;
      }
      // (Sólo se pinta si además está encendido: ver [_globoEncendido].)
      // Con otro zoom, esa celda (o esa persona) puede haberse fundido con las
      // vecinas en un solo marcador; el popover se quedaría señalando a un
      // sitio donde ya no hay nada suyo. Se cierra y se vuelve a tocar si
      // interesa.
      _lejosAbierto = null;
      _personaAbierta = null;
    });
  }

  /// **El rectangulo del color del papel: RESUELTO** (25-ago-2026).
  ///
  /// El dueno lo describia asi: *«sale justo cuando amplias un poco mas en un
  /// punto justo»*, *«no tiene generado todo si no me alejo»*. Solo le pasaba a
  /// el, con `devicePixelRatio` 1,7999999523162842 y un lienzo de 2880x1530
  /// -o sea el doble de teselas por pantalla que cualquier otro-, y nunca se
  /// reprodujo en el banco de pruebas.
  ///
  /// **La causa no estaba en las teselas ni en el redondeo: estaba en que una
  /// tesela ROTA se declaraba lista para pintar.** En `flutter_map` 8.3.1,
  /// `TileImage._display()` hacia `_readyToDisplay = true` tambien cuando la
  /// carga habia fallado. Eso encadena dos cosas:
  ///
  ///  1. `Tile` pinta un `RawImage(image: null)`, que no es nada: el papel.
  ///  2. `TileImageView.renderTiles` da esa casilla por cubierta y **deja de
  ///     retener al padre**. El nivel anterior, que estaba cargado y tapaba el
  ///     hueco, se deja de dibujar exactamente ahi.
  ///
  /// Y encima nadie la volvia a pedir: `EvictErrorTileStrategy.dispose` no
  /// tira la tesela rota «en el acto» como creiamos, sino «al podarla». Por eso
  /// el chivato de `?diag=1` decia **`teselas: ninguna`** con el rectangulo en
  /// pantalla: no faltaba nada por pedir, habia teselas dandose por buenas
  /// estando rotas.
  ///
  /// Que solo le pasara a el cuadra: con la rueda o con un pellizco se abortan
  /// cientos de peticiones de golpe -medido: 647 en un zumbido-, y con el doble
  /// de teselas por pantalla la loteria le tocaba a el.
  ///
  /// El arreglo, en dos lineas y en el paquete vendorizado
  /// (`vendor/flutter_map/lib/src/layer/tile_layer/tile_image.dart`, buscar
  /// PARCHE DE MOODI):
  ///
  ///  · una tesela rota **no** se declara lista para pintar (salvo que haya
  ///    `errorImage`), asi que vuelve a verse el nivel anterior estirado;
  ///  · y se vuelve a pedir sola a los 0,6 s, 2 s, 5 s y 12 s.
  ///
  /// La tercera pata esta en `panel/serve.py`: una tesela que el dibujante no
  /// llego a hacer se contesta con un **503** en vez de con un PNG transparente,
  /// que es lo que la convierte en «rota» y la mete en ese reintento. La que
  /// sale entera del color del papel a proposito sigue siendo un 200
  /// transparente: esa no hay que reintentarla nunca.

  void _volverAMi() {
    _mapa.move(widget.centro, _zoomInicial);
    _programarVista();
  }

  /// ¿Queda sitio para alejarse (o para acercarse)? Se mira contra
  /// [_zoomVista], que es el zoom de la cámara redondeado a [_pasoZoom]: es lo
  /// único que provoca `setState`, así que es lo único con lo que los botones
  /// pueden repintarse a tiempo. El margen de medio paso evita que el botón se
  /// quede encendido en el tope por un resto de coma flotante.
  bool get _puedeAlejar => _zoomVista > _minZoom + _pasoZoom / 2;
  bool get _puedeAcercar => _zoomVista < _maxZoom - _pasoZoom / 2;

  void _zoom(double delta) {
    final c = _mapa.camera;
    // **Desde el planeta, el + salta fuera de una vez.**
    //
    // Subir de cuarto en cuarto desde el tope costaba una docena de toques, y
    // el dueño lo vivió como lo viviría cualquiera: *«no deja ampliar»*. Un
    // botón que hay que pulsar doce veces para que se note no es un botón
    // lento, es un botón roto.
    //
    // El 6 es la vuelta corta: un país, no la calle. Volver al zoom de siempre
    // se sentiría como que la app te ha echado del globo.
    if (delta > 0 && _enGlobo && _globoEncendido) {
      _mapa.move(widget.centro, 6);
      _programarVista();
      return;
    }
    _mapa.move(c.center, (c.zoom + delta).clamp(_minZoom, _maxZoom));
    _programarVista();
  }

  /// Acercarse a un grupo hasta deshacerlo. Es lo que hace tocar un marcador
  /// de grupo: un grupo no es una persona ni una celda, así que no hay ficha
  /// ni popover que abrir; lo que quiere quien lo toca es ver qué hay dentro,
  /// y eso es acercar. Dos niveles porque la rejilla de agrupación se mide en
  /// píxeles y cada nivel dobla la escala: dos saltos multiplican por cuatro
  /// el hueco entre marcadores, que casi siempre basta para partir el grupo.
  void _acercarA(LatLng punto) {
    final z = (_mapa.camera.zoom + 2).clamp(_minZoom, _maxZoom);
    _mapa.move(punto, z);
    _programarVista();
  }

  /// El tope de acercamiento lo pone la privacidad, no la cartografía: por
  /// encima de 18 se distinguirían portales, y las posiciones que se pintan
  /// están redondeadas a 50 y 250 m — acercar más sólo daría una precisión que
  /// no existe. Del 17 al 18 no hay tesela propia y se estira la última
  /// ([_Paleta.maxNativoTeselas]), así que por arriba nunca falta nada.
  ///
  /// **El de alejamiento lo pone la cobertura de las teselas**, y eso costó un
  /// «se sigue viendo gris cuando me alejo» (21-ago-2026). El área generada es
  /// un rectángulo fijo de terreno: a z17 son 183 columnas de teselas, pero a
  /// z11 el MISMO rectángulo son **cuatro** — 1.024 x 768 px de mapa en total,
  /// menos que la pantalla de un móvil—. Al llegar al tope salía una franja de
  /// mapa y el resto papel liso, que parece roto aunque no lo esté.
  ///
  /// **13 es el primer nivel que sale entero en cualquier pantalla**, medido y
  /// no supuesto (`qa/mapa-cobertura-zoom.mjs`, cinco tamaños de pantalla):
  ///
  /// | nivel | móvil 430x932 | escritorio 1440x900 |
  /// |---|---|---|
  /// | z11 | 6 teselas sí, **4 no** | 12 sí, **18 no** |
  /// | z12 | 15 sí, 0 no | 30 sí, **5 no** |
  /// | z13 | 12 sí, **0 no** | 28 sí, **0 no** |
  ///
  /// Y no valía «pues que falten»: un hueco sin tesela se pinta del color del
  /// papel ([fondoHueco] es EXACTAMENTE el `PAPEL` de `render.py`), que en mar
  /// abierto o en monte pelado no se nota —por eso el generador ni escribe esas
  /// teselas—, pero **al lado de mapa de verdad se lee como una avería**.
  ///
  /// ── Y POR QUÉ AHORA SÍ SE PUEDE BAJAR A z0 ───────────────────────────────
  ///
  /// El dueño lo cortó en seco: *«no deja minimizar tanto; quiero que de tanto
  /// minimizar se pueda ver el mundo»*. Y con el tope en 13 el botón de alejar
  /// se apagaba enseguida, que para quien lo pulsa no se lee como un límite,
  /// se lee como **un botón roto**.
  ///
  /// El tope existía porque el detalle sale de un `.osm.pbf` y sólo tenemos el
  /// trozo de Barcelona. Pero **para mirar el mundo no hace falta detalle**:
  /// hace falta saber dónde está el mar. Eso es Natural Earth —dominio
  /// público, 1,4 MB— y con él el mundo entero de z0 a z6 son **4.173 teselas
  /// y 2,5 MB**, más 2.405 teselas y 1,1 MB para rellenar de z7 a z10 sobre
  /// Europa occidental. 3,6 MB en total: menos que una foto.
  ///
  /// Lo importante es que **no hay ningún nivel a medias**, que era la razón
  /// del tope: de z0 a z10 lo cubre el mar del mundo y de z11 a z18 el detalle
  /// de OSM. Ver `tools/mapa-propio/mundo.py`.
  ///
  /// Si algún día se abre otra ciudad, lo que hay que generar es su detalle
  /// (z11+); los niveles lejanos ya están hechos para todo el planeta.
  // **El tope de alejar es 2 y no 0**, y el motivo es que a 0 sobra pantalla.
  //
  // El mundo entero mide 256 px a zoom 0 y se dobla en cada nivel. Con una
  // pantalla mas alta que eso, alejar del todo dejaba franjas de papel arriba y
  // abajo -fuera del mapa no hay mapa: Mercator se acaba en los polos-, y una
  // franja de papel en una pantalla llena de mapa se lee como que algo no ha
  // cargado. El dueno, tres veces: <<no quiero que sea gris>>.
  //
  // A zoom 2 el mundo mide 1.024 px de alto, que llena de sobra cualquier
  // movil y casi cualquier ventana. Se pierde poder verlo TODO de un vistazo en
  // una pantalla estrecha -a 2 el mundo mide 1.024 de ancho y un movil son
  // 420-, pero se gana que el mapa llegue siempre hasta el borde. Entre ver el
  // planeta entero y no ver papel, el dueno ya eligio.
  static const _minZoom = 2.0, _maxZoom = 19.0;

  /// **A partir de aqui, el mundo es una esfera.**
  ///
  /// El dueno, tras ver el mundo plano de lado a lado: *«al mundo me refiero a
  /// la esfera y todo»*. Y tiene razon en lo de fondo: a esta distancia un
  /// planeta plano no es un planeta, es un cartel de un planeta.
  ///
  /// El 3 no es redondo por gusto: es el ultimo nivel en el que las teselas
  /// todavia llenan la pantalla de un movil. Por debajo, el mundo plano deja
  /// bandas arriba y abajo -Mercator no tiene nada mas alla de los polos-, que
  /// es precisamente donde el globo se ve mejor. Se cambia una cosa por otra
  /// justo donde la primera empieza a fallar.
  static const _zoomGlobo = 2.5;

  /// Y hasta dónde hay que ACERCAR para que se vaya. No es el mismo número a
  /// propósito: con uno solo, quedarse rondando el umbral encendía y apagaba el
  /// planeta a cada cuarto de zoom — que es la mitad de los «parpadeos» que
  /// vio el dueño. Con dos, entrar y salir cuestan gestos distintos, que es lo
  /// que hace que un cambio de vista se sienta deliberado y no nervioso.
  static const _zoomSalirGlobo = 4.0;

  /// El zoom a partir del cual los marcadores ya no encogen mas: de aqui hacia
  /// fuera se ve una comarca o un pais, y ahi un marcador es una chincheta.
  static const _zoomLejos = 13.0;

  /// **¿Se le han visto TODAS?** Es lo que decide si su aro va a color o gris.
  ///
  /// Todas y no alguna, y ésa es la regla entera: con dos historias y una
  /// vista el aro sigue de color, porque queda algo por ver y el aro promete
  /// exactamente eso. Sólo cuando no queda ninguna se apaga.
  ///
  /// Sin historias vivas devuelve `false`, pero da igual: sin historias no hay
  /// aro que pintar. Está escrito así para que la respuesta no dependa de que
  /// quien llame se acuerde de mirar antes si hay algo.
  static bool _todasVistas(String uid, List<Foto> historias, Set<String> vistas) {
    var alguna = false;
    for (final f in historias) {
      if (f.userId != uid) continue;
      alguna = true;
      if (!vistas.contains(f.id)) return false;
    }
    return alguna;
  }

  /// Abre el visor con **las historias de esa persona y de nadie más**.
  ///
  /// Lo dispara el toque sobre el marcador con aro, y también el botón
  /// «Historia» de su popover ([_PopoverPersona]).
  ///
  /// Aquí ponía lo contrario: que al aro se entraba sólo por el botón, «para
  /// que no entre quien roza el mapa». Sonaba prudente y era el fallo — el aro
  /// alrededor de una cara significa lo mismo en toda la app, y aquí no
  /// cumplía. El dueño mandó la captura de una de estas caritas: «al pulsar no
  /// me abre una historia», y lo dejó dicho para todas las pantallas: «siempre
  /// que me ponga en la foto de perfil que alguien tiene redondita, ha de
  /// abrir la historia sí o sí».
  ///
  /// **UNA SOLA PERSONA, no la cola del mapa entero.** Esto abría
  /// `abrirColaHistoriasDe` con toda la gente con historia que hubiera en el
  /// mapa, así que al acabarse las de uno el visor seguía con el siguiente,
  /// como la tira de la Home. El dueño lo vio en cuanto el aro empezó a abrir:
  /// «se ha abierto la historia bien, pero me continúa con la de los demás y
  /// no solo quería ver esa. En el mapa, ¿sabes?, solo una, y se cierra cuando
  /// pasa el tiempo».
  ///
  /// Y tiene razón en el fondo, no sólo en la forma: en la tira de la Home se
  /// entra por «lo que hay nuevo» y encadenar es el sentido de la tira; en el
  /// mapa se pulsa a alguien **concreto**, señalado con el dedo sobre su sitio.
  /// Encadenar ahí es contestar a otra pregunta.
  ///
  /// Sus historias sí van todas seguidas —son suyas—, y al acabarse (o al
  /// cerrar a mano) el visor se cierra y se vuelve al mapa tal y como estaba:
  /// esto es un `push` por encima, así que el encuadre y el zoom no se tocan.
  ///
  /// La tira de la Home no se entera de nada de esto: quien encadena es
  /// `abrirColaHistoriasDe`, que sigue donde estaba y la usan quienes deben.
  void _abrirHistoria(BuildContext context, NearbyUser p, List<Foto> historias) {
    final suyas = [for (final f in historias) if (f.userId == p.uid) f];
    if (suyas.isEmpty) return;
    abrirHistoriasDe(context, p, suyas, 0);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;

    // Las historias vivas de la gente de alrededor: hacen falta enteras (no
    // basta el `conHistoria` de uids que llega por parámetro) para poder abrir
    // el visor desde el propio marcador. `viva` es el mismo filtro de 24 h que
    // usa `deHoyDe` en el resto de la app.
    return Consumer(builder: (context, ref, _) {
      final historias = [
        for (final f in ref.watch(historiasCercaProvider).value ?? const <Foto>[])
          if (f.viva) f,
      ];
      // **Cuáles ya has visto**, para que el aro se apague a gris. El dato ya
      // existía —el servidor apunta cada vista en `fotos/{id}/vistas/{uid}` y
      // `historiasVistasProvider` lo sirve— y es el mismo que mira la ficha de
      // Cerca: si el mapa lo calculara por su cuenta, el aro de la misma
      // persona diría una cosa en el mapa y otra en la ficha.
      final vistas = ref.watch(historiasVistasProvider).value ?? const <String>{};
      return _lienzo(context, t, historias, vistas);
    });
  }

  /// Tumba la cámara: el mapa deja de verse a plomo y se ve en fuga, con el
  /// fondo arriba y más pequeño.
  ///
  /// Es una transformación con perspectiva sobre el mapa ENTERO —teselas y
  /// marcadores a la vez—, no sobre las teselas solas: si sólo se inclinara el
  /// dibujo del suelo, los marcadores se quedarían donde estaban y dejarían de
  /// señalar su sitio. Al ir todo junto, cada marcador sigue clavado en su
  /// coordenada; lo único que hay que deshacer es que salga tumbado, y eso lo
  /// hace [_Volumen] girándolo al revés sobre sus pies.
  ///
  /// El giro va en **negativo** y no es un detalle: con el signo al derecho se
  /// tumba al revés —el borde de abajo se va al fondo y el de arriba se te
  /// echa encima—, que es un mapa visto desde debajo del suelo. Se vio en la
  /// primera prueba: parecía un mapa aplastado, no uno en fuga, y encima
  /// dejaba una franja en blanco abajo porque el borde lejano se encogía y no
  /// llegaba al recorte.
  ///
  /// Los gestos siguen funcionando sin tocar nada: Flutter aplica la matriz
  /// **inversa** al hit-test, así que el punto que hay bajo el dedo se traduce
  /// al del mapa sin escorzo, que es justo lo que hace que arrastrar siga al
  /// terreno en vez de a la pantalla.
  Widget _enEscorzo(Widget mapa) {
    if (_inclinacion == 0) return mapa;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, _perspectiva)
        ..rotateX(-_inclinacion)
        ..scaleByDouble(_escorzo, _escorzo, 1, 1),
      child: mapa,
    );
  }

  Widget _lienzo(
      BuildContext context, AppLocalizations t, List<Foto> historias, Set<String> vistas) {
    return ClipRRect(
      // **Redondeado SÓLO ARRIBA.** El mapa es un `Positioned.fill`: arriba
      // termina contra la cabecera y ahí la curva es la que separa las dos
      // cosas, pero abajo termina pegado a la barra de navegación. Redondear
      // también abajo dejaba dos muescas claras en las esquinas —el fondo de la
      // app asomando entre la curva del mapa y la barra recta—, y es lo que
      // fotografió el dueño: «no está del todo bien encuadrado». Contra algo
      // recto, borde recto.
      borderRadius: BorderRadius.vertical(top: Radius.circular(T.rLg)),
      child: Stack(
        children: [
          Semantics(
            container: true,
            label: t.mapA11yMap,
            child: _enEscorzo(FlutterMap(
              mapController: _mapa,
              options: MapOptions(
                initialCenter: widget.centro,
                initialZoom: _zoomInicial,
                minZoom: _minZoom,
                maxZoom: _maxZoom,
                // El hueco sin tesela, del color del papel de la propuesta y no
                // del gris cemento de fábrica: la primera carga deja de ser un
                // fogonazo gris que se aclara y pasa a ser el dibujo
                // apareciendo sobre su propio fondo (ver [_Paleta.fondoHueco]).
                backgroundColor: _estilo.fondoHueco,
                // Girar el mapa no aporta nada aquí y se dispara sin querer con
                // dos dedos mientras se hace zoom, dejando el norte torcido.
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapEvent: (e) {
                  _programarVista();
                  _quizaRedibujar(e);
                },
                // Tocar el mapa fuera de cualquier marcador cierra el popover
                // que hubiera abierto (de una celda o de una persona). Los
                // marcadores tienen su propio gesto y ganan el hit-test antes
                // de llegar aquí, así que esto sólo dispara sobre suelo vacío.
                onTap: (_, _) => _cerrarPopovers(),
              ),
              children: [
                TileLayer(
                  // HTTPS a propósito: la app se sirve por HTTPS y el navegador
                  // bloquea cualquier tesela pedida en claro (mixed content).
                  //
                  // Los subdominios a/b/c/d NO son decoración: el navegador
                  // limita las peticiones en paralelo **por host**, así que con
                  // un solo host media pantalla se quedaba esperando y salía el
                  // cuadrado gris. Repartidas entre cuatro, entran a la vez.
                  //
                  // **Cuál se pide lo decide la propuesta elegida**
                  // ([_Paleta.teselas]). Las tres son de CARTO sobre datos de
                  // OpenStreetMap y **no piden clave de API ni registro**, que
                  // es condición del encargo: se sirven abiertas, con CORS, a
                  // cambio de citar a las dos fuentes en la esquina.
                  urlTemplate: _estilo.teselas,
                  subdomains: _estilo.subdominios,
                  // Hay que identificarse igual que con OSM: es la política de
                  // uso de cualquiera de estos servidores abiertos. En Android
                  // va al User-Agent; en web lo pone el navegador y esto es
                  // informativo.
                  userAgentPackageName: 'org.moodi.app',
                  maxNativeZoom: _estilo.maxNativoTeselas,
                  // **Una tesela que falla se tira EN EL ACTO y se vuelve a
                  // pedir.** Antes se tiraba sólo cuando ya no se veía
                  // (`notVisibleRespectMargin`), y ahí está la otra mitad de
                  // los «parpadeos»: zumbando el zoom con la rueda, el
                  // navegador ABORTA las peticiones del nivel que acabas de
                  // dejar atrás —medido: 647 de golpe en un zumbido—, y cada
                  // una abortada se quedaba de hueco hasta que la sacabas de la
                  // pantalla y la volvías a traer.
                  //
                  // Esto sólo se puede hacer ahora: mientras las teselas que no
                  // existen contestaban 404, `dispose` las habría pedido una y
                  // otra vez sin descanso. Desde que un hueco a propósito se
                  // contesta con una tesela transparente (`panel/serve.py`), un
                  // error es SIEMPRE un error de verdad, y volver a pedirlo es
                  // exactamente lo que hay que hacer.
                  evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                  // **Sin desvanecido.** Por defecto cada tesela entra
                  // subiendo de transparente a opaca en 100 ms. Con la rueda se
                  // atraviesan varios niveles por segundo, asi que lo que se ve
                  // no es una tesela apareciendo: son CIENTOS a medio aparecer a
                  // la vez, y eso es exactamente el parpadeo. Medido fotograma a
                  // fotograma con qa/ver-parpadeo.mjs.
                  //
                  // Un desvanecido es para disimular una espera larga; estas
                  // teselas salen del mismo servidor que la app y llegan en
                  // milisegundos. Aqui el efecto solo puede estorbar.
                  tileDisplay: const TileDisplay.instantaneous(),
                  // Mientras carga, se estira la del zoom anterior en vez de
                  // dejar el hueco en gris. Mas alto que antes (4) porque con
                  // la rueda se saltan varios niveles seguidos y hace falta
                  // mas cuerda para no quedarse en papel entre uno y otro.
                  keepBuffer: 8,
                  panBuffer: 3,
                ),
                // **El relieve.** Una segunda capa de teselas encima de la de
                // OSM, translúcida: el sombreado de terreno de Esri (World
                // Hillshade), que es una imagen en gris donde las laderas que
                // dan al sol salen claras y las que no, oscuras. Sobre el mapa
                // de calles, los montes dejan de ser una mancha verde plana y
                // se ve dónde sube y dónde baja — que aquí se nota, con
                // Collserola justo al lado.
                //
                // Va al 30 %: es un realce, no un mapa de excursionismo. Más
                // opacidad y el gris se come el color de las calles, que es lo
                // que de verdad hay que leer.
                //
                // **La atribución cambia por usarla** y eso NO es opcional: la
                // esquina dice ahora también de dónde sale el relieve (ver más
                // abajo). Sirve las teselas con `Access-Control-Allow-Origin:
                // *`, así que en web se pintan sin proxy.
                //
                // La opacidad la pone la propuesta ([_Paleta.relieve]), y en
                // la nocturna vale **0 y ni se pide la capa**: el hillshade es
                // una imagen en grises claros, así que sobre un mapa negro no
                // hunde los valles, los aclara — saldría el relieve invertido
                // y de paso deslavado el negro, que es lo único que hace que
                // los moods brillen.
                if (_estilo.relieve > 0)
                Opacity(
                  opacity: _estilo.relieve,
                  child: TileLayer(
                    // Ojo al orden: Esri sirve {z}/{y}/{x}, al revés que OSM.
                    urlTemplate:
                        'https://services.arcgisonline.com/arcgis/rest/services/Elevation/World_Hillshade/MapServer/tile/{z}/{y}/{x}',
                    userAgentPackageName: 'org.moodi.app',
                    // El servicio llega hasta 16; más allá se estira la última
                    // en vez de dejar el hueco. El relieve estirado no molesta
                    // porque es una sombra suave, no un dibujo con detalle.
                    maxNativeZoom: 16,
                    evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
                    keepBuffer: 4,
                  ),
                ),
                // **El velo de [EstiloMapa.nieve].** Una lámina blanca al 40 %
                // que baja la tinta de las teselas sin cambiar de proveedor:
                // las calles quedan insinuadas y las etiquetas susurradas, y
                // el único color de la pantalla pasa a ser la gente.
                //
                // El sitio importa: va DESPUÉS de las teselas y el relieve, y
                // ANTES de los círculos y de los marcadores. Por encima de la
                // gente lavaría las caras y los moods, que es lo contrario de
                // lo que busca. `IgnorePointer` porque es decoración: si se
                // comiera los punteros, el mapa dejaría de arrastrarse.
                if (_estilo.velo != null)
                  Positioned.fill(
                    child: IgnorePointer(child: ColoredBox(color: _estilo.velo!)),
                  ),
                // **Los rótulos, devueltos por encima del velo.**
                //
                // Ésta es la única pieza nueva de las paletas [EstiloMapa.malva]
                // y [EstiloMapa.lino], y es lo que rompe el compromiso que tenía
                // atada a [EstiloMapa.nieve]: allí el velo blanqueaba el papel y
                // los nombres de calle a la vez, así que hubo que dejarlo a
                // medias (0,28) para que se siguiera leyendo la ciudad. Pidiendo
                // el dibujo sin nombres (`*_nolabels`) y los nombres aparte
                // (`*_only_labels`), el velo puede ir al 50 % —papel del color
                // de moodi— y los rótulos salen enteros por encima.
                //
                // Es la MISMA fuente, el mismo servidor y la misma atribución:
                // una URL más, ni un requisito nuevo. Y va **por debajo** de los
                // marcadores, que es donde tiene que estar: un nombre de calle
                // no puede taparle la cara a nadie.
                if (_estilo.rotulos != null)
                  TileLayer(
                    urlTemplate: _estilo.rotulos!,
                    subdomains: _estilo.subdominios,
                    userAgentPackageName: 'org.moodi.app',
                    maxNativeZoom: _estilo.maxNativoTeselas,
                    evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
                    keepBuffer: 4,
                    panBuffer: 2,
                    // Sin `backgroundColor`: esta versión de flutter_map ya no
                    // lo tiene en la capa (el color del hueco vive en
                    // `MapOptions`) y las teselas de sólo rótulos son PNG casi
                    // enteros transparentes, así que se superponen tal cual.
                  ),
                // **Tus 500 m, como un halo y no como un borde.**
                //
                // La franja rosa con filete de antes se quitó porque ensuciaba,
                // y con ella se perdió lo único que explicaba la regla del mapa
                // sin escribirla: dentro hay personas que se pueden tocar,
                // fuera hay ambiente que no. Vuelve tratada como luz: tres
                // discos concéntricos de rosa casi transparente que se van
                // encendiendo hacia dentro —en un círculo de mapa no se puede
                // pedir un degradado, pero tres alturas lo fingen bien— y un
                // filete finísimo sólo en el de 500 m, que es la frontera de
                // verdad. En oscuro sube el brillo: sobre negro, el rosa que en
                // claro ya se veía no se vería.
                //
                // **Y se apaga al acercarse.** El halo explica una frontera: el
                // rosa dice «hasta aquí». Acercándose, el disco de 500 m acaba
                // siendo más grande que la pantalla, su borde se va fuera y lo
                // único que queda es el relleno tiñendo todo de lado a lado —
                // que ya no explica nada, porque si todo es rosa el rosa no
                // marca ningún límite, y encima se lleva por delante el mapa
                // blanco. Es la captura que mandó el dueño.
                //
                // Así que el relleno se desvanece justo cuando el disco deja de
                // caber: entero mientras el círculo ocupa media pantalla o
                // menos, y a cero cuando su radio llega al lado corto. El
                // filete no se toca: cuando importa se ve, y cuando no, está
                // fuera de la pantalla de todas formas.
                CircleLayer(
                  circles: [
                    for (final (r, k) in const [(kRadioCercaM, 1.0), (380.0, 0.7), (250.0, 0.5)])
                      CircleMarker(
                        point: widget.centro,
                        radius: r,
                        useRadiusInMeter: true,
                        color: T.pink.withValues(alpha: _estilo.haloRelleno * k * _haloVisible(context)),
                        borderColor: r == kRadioCercaM
                            ? T.pink.withValues(alpha: _estilo.haloFilete)
                            : Colors.transparent,
                        borderStrokeWidth: r == kRadioCercaM ? 1.2 : 0,
                      ),
                  ],
                ),
                MarkerLayer(markers: _marcadoresLejos(t)),
                MarkerLayer(markers: _marcadoresCerca(t, historias, vistas)),
                MarkerLayer(markers: [_marcadorTu(t)]),
                // Los popovers van en su propia capa y la última de todas:
                // tienen que quedar por encima de cualquier punto o avatar con
                // el que se solapen, o parte del texto quedaría tapado.
                MarkerLayer(markers: [
                  ..._marcadorPopoverLejos(),
                  ..._marcadorPopoverPersona(historias, vistas),
                ]),
              ],
            )),
          ),
          // **EL GLOBO.** Encima del mapa y no en su lugar: el mapa sigue vivo
          // debajo, con su zoom y su centro, asi que los botones de mas y menos
          // no tienen que aprender nada nuevo y volver es moverlo, no montar
          // otra pantalla.
          //
          // Los colores son los mismos que las teselas del mundo plano (el AGUA
          // y el PAPEL de render.py), para que pasar de uno a otro no parezca
          // cambiar de app: lo que cambia es la forma, no la paleta.
          if (_enGlobo && _globoEncendido)
            Positioned.fill(
              child: DecoratedBox(
                // **Ni papel ni gris: noche.**
                //
                // Alrededor de una bola no hay mapa, y ahí estaba el problema:
                // el hueco se pintaba del papel de la app, que es justo lo que
                // se ve cuando algo NO ha cargado. La misma pantalla decía dos
                // cosas contrarias, y ganaba la mala.
                //
                // Un fondo oscuro no puede confundirse con un fallo: nadie ha
                // visto nunca una avería de color noche. Y es lo que hace que
                // se lea como lo que es —un planeta visto desde fuera— en vez
                // de como un mapa al que le falta la mitad.
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.85,
                    colors: [
                      Color.lerp(T.ink, T.pink, 0.10)!,
                      Color.lerp(T.ink, const Color(0xFF0B0713), 0.55)!,
                    ],
                  ),
                ),
                child: Globo(
                  centro: (lat: widget.centro.latitude, lng: widget.centro.longitude),
                  // Los MISMOS dos colores que las teselas del mundo plano
                  // (el AGUA y el VERDE de render.py). Antes la tierra iba del
                  // color del papel, que era coherente con el mundo plano de
                  // entonces; ahora que ese mundo tiene los continentes verdes,
                  // el planeta tenia que seguirle. Pasar de la bola al mapa no
                  // puede parecer cambiar de app: lo que cambia es la forma.
                  mar: const Color(0xFF9EC7E8),
                  tierra: const Color(0xFFC6E0BD),
                  punto: T.pink,
                  // Tocar el planeta te devuelve a donde estas. El 6 es la
                  // vuelta corta: un pais, no la calle -si devolviera al zoom de
                  // siempre, el viaje de ida y vuelta se sentiria como que la
                  // app te ha echado del globo.
                  onZoom: () => _mapa.move(widget.centro, 6),
                  // Y un pellizco (o un toque doble, o la rueda) te acerca a lo
                  // que estas mirando, que es lo que pidio el dueno: *<<cuando
                  // me acerco desde la esfera no me deja, solo la muevo>>*.
                  onAcercar: (lat, lng) => _mapa.move(LatLng(lat, lng), 6),
                ),
              ),
            ),
          // **La atmósfera: una viñeta.**
          //
          // Antes aquí había un velo blanco en la franja de arriba que se
          // desvanecía hacia el centro. No contaba ninguna profundidad: sobre
          // teselas planas se leía como niebla de fallo de render, y encima
          // deslavaba justo la banda donde caen los marcadores de más al norte,
          // que salían lechosos. Una viñeta sí es un recurso de foto y de
          // cartel: hunde los cuatro cantos, deja el centro intacto y empuja la
          // mirada a donde está la gente. La suya la pone cada propuesta
          // ([_Paleta.vineta]) y en la nocturna es la mitad del estilo.
          //
          // `IgnorePointer` obligatorio: es decoración, y si se comiera los
          // toques el mapa dejaría de arrastrarse.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(decoration: BoxDecoration(gradient: _estilo.vineta)),
            ),
          ),
          // La atribución NO se puede quitar: los datos son de OpenStreetMap
          // (licencia ODbL), el estilo de las teselas es de CARTO y el relieve
          // de Esri, y las tres piden que se les cite de forma visible, no
          // detrás de un botón. Es la contrapartida de que no haya que
          // registrarse ni llevar una clave de API. Lo que sí se puede es que
          // no moleste: minúscula, translúcida y pegada a la esquina.
          //
          // El texto **lo dice la propuesta** ([_Paleta.atribucion]) porque las
          // fuentes cambian con ella: la nocturna no lleva capa de relieve, así
          // que no cita a Esri. Si se cambia de proveedor, se cambia ahí.
          //
          // Va FUERA del mapa, en la capa de arriba del `Stack`, para que ni la
          // viñeta ni ningún marcador la deslaven: si la tapa algo, deja de
          // cumplir.
          // Iba a `right: 4, bottom: 3`, o sea metida en la esquina justo donde
          // el recorte redondeado la mordía, con la pastilla al 72 % sobre un
          // mapa casi del mismo color y la tinta suave encima: cumplir la
          // licencia «de forma visible» y no leerse son cosas distintas, y el
          // dueño la fotografió sin leerse. Se separa de las dos esquinas, la
          // pastilla se hace opaca y la tinta pasa a ser la normal.
          Positioned(
            right: 8,
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _estilo.superficie.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(
                  _estilo.atribucion,
                  style: T.caption.copyWith(fontSize: 9, color: _estilo.tinta, height: 1.2),
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            top: 10,
            child: Column(
              children: [
                // Apagados en el tope, y no es cosmética: pulsar «menos» y que
                // no pase nada es la forma más rápida de que la app parezca
                // rota. Si no se puede alejar más, que se vea que no se puede.
                _BotonMapa(
                  icono: Icons.add,
                  etiqueta: t.mapZoomIn,
                  onTap: _puedeAcercar ? () => _zoom(1) : null,
                ),
                const SizedBox(height: 6),
                _BotonMapa(
                  icono: Icons.remove,
                  etiqueta: t.mapZoomOut,
                  onTap: _puedeAlejar ? () => _zoom(-1) : null,
                ),
                const SizedBox(height: 10),
                _BotonMapa(icono: Icons.my_location, etiqueta: t.mapRecenter, onTap: _volverAMi, destacado: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// **Tú: la misma gota que los demás**, con tu foto dentro y la chapita de tu
  /// mood colgando. El encargo fue literal —«a mí me ha de ver con mi foto de
  /// perfil y mi emoji también en el mapa»—, y tenía razón de fondo: en una
  /// pantalla que va entera de caras, el único sin cara eras tú. Antes esto
  /// era un punto rosa liso.
  ///
  /// **Cómo se sigue sabiendo que ése eres tú**, que era la otra mitad del
  /// encargo («que no pueda confundirse con un vecino»). Tres cosas, y ninguna
  /// es una pieza nueva:
  ///
  ///  - el cuerpo de la gota va **rosa** en vez de blanco, así que tu foto
  ///    lleva canto rosa y la punta que se clava en el suelo también;
  ///  - lleva **halo rosa siempre**, en las tres propuestas de aspecto y no
  ///    sólo en la nocturna. Es el mismo halo que tenía tu punto de antes, y es
  ///    lo que ata tu marcador al círculo de 500 m, que sale de aquí y es de
  ///    ese mismo rosa;
  ///  - es la única gota que **no encoge con el zoom** ([_ladoTu]).
  ///
  /// Y el rosa se puede gastar en esto porque en este mapa no lo lleva nadie
  /// más: el único otro marcador que se pone rosa es el de la persona con el
  /// popover abierto, y mientras lo está su propia pestañita lo tapa.
  ///
  /// Se pinta con [_PinPersona], el mismo widget que la gente, y no con una
  /// copia parecida. En este fichero ya escoció separar lo que va junto: el aro
  /// de historia se pintaba por un lado y el gesto se decidía por otro, y
  /// acabaron diciendo cosas distintas (ver [_PinPersona.conHistoria]). Una
  /// segunda gota con foto e insignia sería la misma trampa: dos sitios que
  /// hay que acordarse de tocar a la vez.
  ///
  /// **Sigue sin toque** (`onTap: null`), y es a propósito: abrirte tu propia
  /// ficha desde el mapa no lleva a ningún sitio al que no llegues por Perfil,
  /// y sin gesto tampoco se anuncia como botón. La etiqueta del lector de
  /// pantalla (`mapA11yYou`) se queda igual.
  Marker _marcadorTu(AppLocalizations t) {
    final yo = widget.yo;
    // Sin perfil todavía no hay foto ni mood: se cae al punto rosa de siempre,
    // que además es un disco y no una gota (ver [_Volumen.enGota]).
    final enGota = yo != null && _estilo.gota;
    return Marker(
      point: widget.centro,
      width: _Volumen.ancho(_ladoTu),
      height: _Volumen.altoCaja(_ladoTu, enGota),
      alignment: _Volumen.anclaje(enGota),
      child: _Volumen(
        punto: widget.centro,
        lado: _ladoTu,
        enGota: enGota,
        etiqueta: t.mapA11yYou,
        onTap: null,
        pin: yo == null
            ? (l) => Container(
                  width: l,
                  height: l,
                  decoration: BoxDecoration(
                    color: T.pink,
                    shape: BoxShape.circle,
                    border: Border.all(color: T.white, width: (l * 0.14).clamp(2.0, 3.0)),
                    boxShadow: [
                      ...T.e1,
                      BoxShadow(color: T.pink.withValues(alpha: 0.45), blurRadius: l * 0.9, spreadRadius: l * 0.06),
                    ],
                  ),
                )
            : (l) => _PinPersona(
                  persona: _yoComoPersona(yo),
                  lado: l,
                  // Tu marcador no lleva aro: el aro dice «tiene algo que ver»
                  // y de tus propias historias eso no se pregunta.
                  conHistoria: false,
                  yaVistas: false,
                  anchoAro: (3 * _escala).clamp(2.0, 4.0),
                  // El rosa tuyo no sale de aquí sino de `esTu`: `destacado` es
                  // «esta persona es la que estás mirando o buscando», que de ti
                  // no se puede decir.
                  destacado: false,
                  esTu: true,
                ),
      ),
    );
  }

  /// Tú, envuelto en la misma ficha con la que viaja todo el mundo por este
  /// mapa, para poder dársela a [_PinPersona] tal cual.
  ///
  /// De los campos de [NearbyUser] el pin sólo mira cuatro —nombre, foto, mood
  /// y mood propio— y de esos cuatro tenemos el valor bueno. Los demás van en
  /// blanco a conciencia: nadie los va a leer, porque tu marcador no se toca,
  /// no abre popover y no entra en la agrupación. La distancia es 0 porque de
  /// ti a ti no hay ninguna.
  static NearbyUser _yoComoPersona(AppUser yo) => NearbyUser(
        uid: yo.uid,
        name: yo.name,
        age: 0,
        city: '',
        bio: '',
        // El mood ACTIVO y no el guardado: si ha caducado, `activeMood` da
        // `null` y la chapita no se pinta, igual que le pasa a cualquiera.
        mood: yo.activeMood,
        moodPropio: yo.activeMoodPropio,
        photoUrl: yo.photoUrl,
        meters: 0,
        lastOnline: yo.lastOnline,
      );

  /// Cuánto se encoge o se estira todo con el zoom actual.
  ///
  /// Es una recta partida en dos tramos, con [_zoomInicial] de bisagra y
  /// valiendo ahí exactamente 1; los topes de verdad (los que garantizan que
  /// una bolita siga siendo visible y tocable) los ponen los `clamp` de
  /// [_tamAvatar] y [_tamPunto], porque el mínimo útil se mide en píxeles, no
  /// en proporción.
  ///
  /// Hacia fuera baja a 0,45 y no a 0,55 como antes: el encargo fue que «los
  /// marcadores son enormes para ese zoom, ocupan media manzana». A zoom 11 se
  /// ve una comarca entera, y ahí un marcador es una chincheta, no una ficha.
  double get _escala {
    final z = _zoomVista.clamp(_minZoom, _maxZoom);
    if (z <= _zoomInicial) {
      // La bisagra de abajo es [_zoomLejos] y NO [_minZoom]. Eran lo mismo
      // mientras el tope de alejar era 13; al abrirlo hasta 0 para poder ver el
      // mundo, atar la recta al tope habria estirado los marcadores justo donde
      // el dueno ya se quejo de que eran enormes (<<ocupan media manzana>>).
      // Con la bisagra fija, de z13 hacia fuera se quedan en su tamano minimo,
      // que es lo que estaba medido.
      final t = ((z - _zoomLejos) / (_zoomInicial - _zoomLejos)).clamp(0.0, 1.0);
      return 0.45 + (1.0 - 0.45) * t;
    }
    final t = (z - _zoomInicial) / (_maxZoom - _zoomInicial);
    return 1.0 + (1.3 - 1.0) * t;
  }

  /// Lado del avatar de alguien de tu radio.
  ///
  /// Baja de 40 a 34 px a [_zoomInicial] por lo mismo que [_escala]: a zoom de
  /// barrio, cuarenta píxeles de cara tapan la calle en la que está esa
  /// persona. 34 sigue siendo cara reconocible y sobra para el dedo (la caja
  /// del marcador es mayor que el pin). 22 el suelo y 46 el techo.
  double get _tamAvatar => (34 * _escala).clamp(22.0, 46.0);

  /// Lado de la bolita de ambiente. Más pequeña que un avatar porque pesa
  /// menos en la vista a propósito (ver [_PuntoAmbiente]), pero encoge con el
  /// mismo criterio. El suelo de 12 px es el punto en el que todavía se ve que
  /// hay algo ahí.
  double _tamPunto(bool grande) => ((grande ? 22.0 : 17.0) * _escala).clamp(12.0, 30.0);

  /// Metros de terreno que mide un píxel **de los que se ven** al zoom actual,
  /// en la latitud en la que estás (Web Mercator). Es lo que traduce «se
  /// solapan en pantalla» a una distancia sobre el mapa.
  ///
  /// Dividido por [_escorzo] y no es un detalle: el escorzo agranda el mapa
  /// entero, así que un píxel de la pantalla es la mitad de terreno de lo que
  /// dice la cuenta del zoom. Sin dividir, la agrupación creía que todo estaba
  /// el doble de junto y **volvía a salir un solo pegote** con todo el mundo
  /// dentro — el fallo que se acababa de arreglar, reaparecido por otra puerta.
  /// Cuánto queda del relleno del halo, de 1 (entero) a 0 (apagado del todo).
  ///
  /// Ver el comentario del `CircleLayer` en [_lienzo]: el halo sólo significa
  /// algo mientras se le vea el borde. En cuanto el disco de 500 m es más
  /// grande que la pantalla, el relleno deja de marcar una frontera y pasa a
  /// ser un tinte rosa encima del mapa.
  ///
  /// Entre media pantalla y una pantalla de radio se va apagando en vez de
  /// desaparecer de golpe: un salto en mitad de un gesto de zoom se ve como un
  /// parpadeo y parece un fallo.
  double _haloVisible(BuildContext context) {
    final ladoCorto = MediaQuery.sizeOf(context).shortestSide;
    if (ladoCorto <= 0) return 1;
    final radioPx = 500 / _metrosPorPixel;
    final mitad = ladoCorto / 2;
    if (radioPx <= mitad) return 1;
    return (1 - (radioPx - mitad) / mitad).clamp(0.0, 1.0);
  }

  double get _metrosPorPixel {
    final cos = math.cos(widget.centro.latitude * math.pi / 180).abs();
    return 156543.03392 * (cos < 0.01 ? 0.01 : cos) / math.pow(2, _zoomVista) / _escorzo;
  }

  /// Junta en montones lo que **se solaparía en pantalla**, y devuelve los
  /// montones. Dos cosas se funden cuando sus centros quedan a menos de
  /// [ladoPx] píxeles, que es justo el ancho de un marcador: si están más
  /// cerca que eso, uno tapa al otro y salen apilados.
  ///
  /// Antes esto era una rejilla (celdas de tantos píxeles, cada uno a su
  /// casilla) y **por eso seguían viéndose pegotes**: dos personas a un píxel
  /// una de otra, pero a lados distintos de una raya de la rejilla, iban a
  /// casillas distintas y se pintaban por separado, encima la una de la otra.
  /// Una rejilla responde «¿en qué casilla caes?», y la pregunta buena es
  /// «¿te tapa alguien?». Así que se pregunta eso: montones de uno, y mientras
  /// haya dos montones cuyos centros estén a menos de [ladoPx], se funden y se
  /// recalcula el centro.
  ///
  /// **Con un tope de tamaño**, y ése es el segundo fallo que hubo que
  /// arreglar: fundir en cadena sin freno acaba comiéndoselo todo. A→B porque
  /// se tocan, AB→C porque C toca a B, ABC→D… y con gente repartida por el
  /// barrio salía **un solo pegote gigante** en mitad de la calle y el resto
  /// del mapa vacío, que es justo lo contrario de lo que se pedía. Así que dos
  /// montones sólo se funden si el resultado sigue siendo **un marcador**: que
  /// nadie quede a más de [_anchoMonton] veces [ladoPx] del centro nuevo. Un
  /// grupo es «esta gente cabe donde cabe un marcador», no «esta gente está
  /// más o menos por ahí».
  ///
  /// Es O(n³) en el peor caso y da igual: aquí `n` son las personas visibles
  /// (decenas), no un mapa de miles de puntos, y sólo se recalcula cuando
  /// cambia el zoom un cuarto de nivel ([_pasoZoom]).
  ///
  /// Todo se mide en distancias **relativas** entre puntos, nunca contra el
  /// centro de la pantalla: arrastrar el mapa no recompone los montones, sólo
  /// cambiarlo de zoom.
  List<List<E>> _juntar<E>(
    Iterable<E> items,
    double Function(E) lat,
    double Function(E) lng,
    double ladoPx, {
    double reservaPx = 0,
  }) {
    const mLat = 111320.0;
    final cos0 = math.cos(widget.centro.latitude * math.pi / 180).abs();
    final cos = cos0 < 0.01 ? 0.01 : cos0;
    final radio = ladoPx * _metrosPorPixel;
    final radio2 = radio * radio;
    final tope2 = math.pow(ladoPx * _anchoMonton * _metrosPorPixel, 2).toDouble();
    // **La celda del centro está ocupada por ti.** Ningún montón puede quedar
    // centrado a menos de esto de tu punto; ver [_reservaCentroPx].
    final reserva2 = math.pow(reservaPx * _metrosPorPixel, 2).toDouble();

    // Orden estable (sur→norte, oeste→este) para que el resultado no dependa
    // del orden en que llegó la lista del servidor: el mismo mapa, los mismos
    // grupos, siempre.
    final lista = items.toList()
      ..sort((a, b) {
        final c = lat(a).compareTo(lat(b));
        return c != 0 ? c : lng(a).compareTo(lng(b));
      });

    final montones = [for (final e in lista) <E>[e]];
    final cLat = [for (final e in lista) lat(e)];
    final cLng = [for (final e in lista) lng(e)];

    var cambio = true;
    while (cambio) {
      cambio = false;
      buscar:
      for (var i = 0; i < montones.length; i++) {
        for (var j = i + 1; j < montones.length; j++) {
          final dy = (cLat[j] - cLat[i]) * mLat;
          final dx = (cLng[j] - cLng[i]) * mLat * cos;
          if (dx * dx + dy * dy > radio2) continue;
          // Media ponderada por cuánta gente lleva cada montón: si no, un
          // montón de cinco y uno de uno acabarían con el centro a medio
          // camino y el grupo dejaría de estar donde está la gente.
          final n = montones[i].length, m = montones[j].length;
          final nLat = (cLat[i] * n + cLat[j] * m) / (n + m);
          final nLng = (cLng[i] * n + cLng[j] * m) / (n + m);
          // **El segundo freno: tu casilla.** Si el montón resultante se
          // sentaría encima de tu punto, no se funde. Un montón es un disco
          // gordo con una chapa colgando, y tu punto es lo único del mapa que
          // no se puede tapar: es desde donde sale el círculo de los 500 m y
          // es la respuesta a «¿dónde estoy?». Se veía un «19 · Acercar»
          // clavado sobre el punto rosa.
          //
          // Se mira el centro NUEVO, no el de ninguno de los dos montones: lo
          // que tapa es el marcador que se pintaría, y ése va en el centro
          // resultante. Un montón que ya estuviera fuera puede acabar dentro al
          // fundirse, y es justo ese caso el que se ve mal.
          if (reserva2 > 0) {
            final ry = (nLat - widget.centro.latitude) * mLat;
            final rx = (nLng - widget.centro.longitude) * mLat * cos;
            if (rx * rx + ry * ry < reserva2) continue;
          }
          // El freno de la cadena: si con la fusión alguien quedaría lejos del
          // centro nuevo, no es un marcador, es una mancha. No se funden y se
          // sigue buscando otra pareja.
          var cabe = true;
          for (final e in [...montones[i], ...montones[j]]) {
            final ey = (lat(e) - nLat) * mLat;
            final ex = (lng(e) - nLng) * mLat * cos;
            if (ex * ex + ey * ey > tope2) {
              cabe = false;
              break;
            }
          }
          if (!cabe) continue;
          cLat[i] = nLat;
          cLng[i] = nLng;
          montones[i].addAll(montones[j]);
          montones.removeAt(j);
          cLat.removeAt(j);
          cLng.removeAt(j);
          cambio = true;
          break buscar;
        }
      }
    }
    return montones;
  }

  /// **Cuánto sitio se le guarda a tu punto**, en píxeles, para que ningún
  /// montón se le siente encima.
  ///
  /// Es la suma de los dos medios lados —el de tu punto ([_ladoTu], fijo) y el
  /// del marcador de montón ([_tamAvatar], que encoge con el zoom)— más lo que
  /// le vuela la chapita del número por la esquina ([_vueloChapa]). O sea: la
  /// distancia a la que los dos discos se rozan sin morderse. Menos que eso y
  /// se pisan; más, y se abriría un claro artificial alrededor de ti que se
  /// leería como «aquí no hay nadie», que es mentira.
  ///
  /// **Por qué se arregla aquí y no pintando tu punto por encima.** Tu punto ya
  /// va en la última capa de marcadores, así que encima ya está; lo que se veía
  /// mal no era el orden, era que debajo había un disco de 34 px con un «19» en
  /// una chapa blanca justo donde tiene que estar tu posición, y el punto rosa
  /// salía flotando dentro del montón como si fuera parte de él.
  ///
  /// **Y con tope, que es lo que costó una vuelta.** La reserva se mide en
  /// píxeles pero el agrupador trabaja en metros, así que al alejar valía cada
  /// vez más terreno: a zoom 12 esos 38 px son 1,4 km, o sea que la reserva se
  /// tragaba entera tu radio de 500 m y **ningún montón podía formarse**. En el
  /// barrido salió clarísimo — 24 caras sueltas apiladas donde antes había
  /// cinco montones—, y eso es peor que el defecto que se venía a arreglar.
  ///
  /// El tope es **la mitad de tu propio círculo de 500 m**, que es la única
  /// medida que hay a mano con significado: la casilla que se te guarda no
  /// puede ser nunca más de medio radio tuyo. A zoom de barrio no muerde (los
  /// 38 px de colisión son menos que eso) y a zoom de comarca deja al
  /// agrupador trabajar como siempre — que es lo que toca, porque ahí tus
  /// 500 m enteros miden trece píxeles y lo único que te separa del montón es
  /// que tu punto se pinta en la última capa.
  double get _reservaCentroPx => math.min(
        (_ladoTu + _tamAvatar) / 2 * (1 + _vueloChapa),
        500 / _metrosPorPixel / 2,
      );

  /// El mood que manda en un montón: el más repetido, y `null` si nadie lo
  /// lleva puesto. Mismo criterio que usa el servidor para la celda de
  /// ambiente, para que un grupo y una celda digan lo mismo.
  static Mood? _moodQueManda(Iterable<Mood?> moods) {
    final cuenta = <Mood, int>{};
    for (final m in moods) {
      if (m != null) cuenta[m] = (cuenta[m] ?? 0) + 1;
    }
    Mood? mejor;
    var top = 0;
    cuenta.forEach((m, c) {
      if (c > top) {
        top = c;
        mejor = m;
      }
    });
    return mejor;
  }

  /// Los de tu radio: foto, aro del color de su mood, y la ficha al tocarlos
  /// — **mientras quepan**. Cuando el zoom es tan lejano que se pisarían unos
  /// a otros, los que caen en la misma celda salen como un solo marcador de
  /// grupo con el mood que manda y cuántos son, y tocarlo acerca el mapa hasta
  /// deshacerlo ([_acercarA]) en vez de abrir la ficha de nadie: un grupo no
  /// es una persona, y elegir por ti a cuál de los cinco abres sería inventar.
  ///
  /// Quien entra sólo por Bluetooth no tiene coordenadas (por eso entra por
  /// Bluetooth), así que en el mapa no está: está en la pestaña Lista, que es
  /// donde se le puede escribir igual.
  List<Marker> _marcadoresCerca(AppLocalizations t, List<Foto> historias, Set<String> vistas) {
    final tam = _tamAvatar;
    final conSitio = <({NearbyUser p, double lat, double lng})>[];
    for (final p in widget.people) {
      final la = p.lat, ln = p.lng;
      if (la == null || ln == null) continue;
      final g = posAproximada(p.uid, la, ln, kCeldaFinaM);
      // El redondeo puede sacar a alguien de tu radio: a 480 m reales le tocaba
      // a veces una casilla de 540 m, y salia con cara y mood FUERA del circulo
      // rosa, que es exactamente lo que el circulo promete que no pasa. Se le
      // trae al borde por la misma recta. Ver [dentroDelRadio].
      final d = dentroDelRadio(
          widget.centro.latitude, widget.centro.longitude, g.lat, g.lng);
      conSitio.add((p: p, lat: d.lat, lng: d.lng));
    }
    // El umbral es el lado del avatar **más lo que le vuela la chapita del
    // número por la esquina** ([_vueloChapa]): dos marcadores a exactamente un
    // lado de distancia no se tapan el disco, pero sí se pisan las insignias,
    // y así se veían en la captura del dueño («un 22 encima de otro 22»). Si
    // dos números se tapan, es que ese par tenía que haber sido un solo grupo.
    // **Quien coincide con la búsqueda no se agrupa.** Se saca de la mezcla y
    // se pinta suelto siempre: si lo estás buscando, esconderlo dentro de un
    // «4» sería justo lo contrario de lo que has pedido. Los demás se juntan
    // como siempre.
    final sueltos = [for (final e in conSitio) if (_coincide(e.p)) e];
    final agrupables = [for (final e in conSitio) if (!_coincide(e.p)) e];
    final montones = [
      for (final e in sueltos) [e],
      ..._juntar(
        agrupables,
        (e) => e.lat,
        (e) => e.lng,
        tam * (1 + _vueloChapa),
        // La casilla del centro es tuya: ningún montón se centra ahí (ver
        // [_reservaCentroPx]). Sólo se le pide a la gente de tu radio; el
        // ambiente de fuera empieza a 500 m y nunca cae encima de ti.
        reservaPx: _reservaCentroPx,
      ),
    ];
    final out = <Marker>[];
    for (final m in montones) {
      final lat = m.map((e) => e.lat).reduce((a, b) => a + b) / m.length;
      final lng = m.map((e) => e.lng).reduce((a, b) => a + b) / m.length;
      final punto = LatLng(lat, lng);
      if (m.length == 1) {
        final p = m.first.p;
        // El aro y el gesto salen del MISMO dato a propósito: si hay aro, hay
        // historia que abrir, y si no la hay no puede haber aro. Se pide las
        // dos cosas (el `conHistoria` que llega de fuera y las fotos que se
        // han bajado aquí) porque un aro que al tocarlo no hace nada es peor
        // que no tener aro.
        final conHistoria =
            widget.conHistoria.contains(p.uid) && historias.any((f) => f.userId == p.uid);
        // TOCAR UNA CHINCHETA ABRE EL CARTEL. SIEMPRE.
        //
        // Aquí el toque se bifurcaba: con historia se iba al visor y sin ella
        // al cartel. El dueño lo vio y pidió lo contrario (28-ago-2026): «da
        // igual que tenga una historia; en el mapa se ha de abrir ese menú».
        // Y tenía razón de sobra ahora que el cartel lleva las acciones de la
        // lista (mensaje y corazón): con la bifurcación, quien tenía historia
        // —o sea, casi todo el mundo— no llegaba a ver esos botones nunca.
        //
        // La historia no se pierde ni se esconde: el cartel abre con su botón
        // «Historia» el primero, y el aro del pin sigue diciendo quién tiene
        // algo que ver. Lo que cambia es a dónde va el toque, no el aro.
        final abierto = _personaAbierta == p.uid;
        final hallado = _coincide(p);
        out.add(Marker(
          point: punto,
          width: _Volumen.ancho(tam),
          height: _Volumen.altoCaja(tam, _estilo.gota),
          alignment: _Volumen.anclaje(_estilo.gota),
          child: _Volumen(
            punto: punto,
            lado: tam,
            enGota: _estilo.gota,
            atenuado: _buscando && !hallado,
            // La etiqueta dice lo que va a pasar, y ahora pasa lo mismo con
            // todo el mundo: se abre su cartel. Ya no hay que elegir cadena
            // según el aro, porque el toque ya no depende del aro.
            etiqueta: t.mapA11yPerson(p.name),
            onTap: () => setState(() {
              _lejosAbierto = null;
              _personaAbierta = abierto ? null : p.uid;
            }),
            pin: (l) => _PinPersona(
              persona: p,
              lado: l,
              conHistoria: conHistoria,
              // El tercer estado del aro: con historia sin ver va del rosa de
              // la marca, con todas vistas se apaga a gris ([_todasVistas]).
              // Lo pinta `MAvatar`, aquí sólo se le dice cuál de los dos.
              yaVistas: _todasVistas(p.uid, historias, vistas),
              // El aro encoge con el resto: 3 px sobre un avatar de 22 se
              // come la cara. Nunca por debajo de 2 o desaparece.
              anchoAro: (3 * _escala).clamp(2.0, 4.0),
              // El filete se pone rosa con el popover abierto y también cuando
              // esta persona es la que se está buscando: en los dos casos dice
              // lo mismo —«ésta»—, y son dos estados que no se dan a la vez
              // sin querer decirlo.
              destacado: abierto || hallado,
            ),
          ),
        ));
        continue;
      }
      final mood = _moodQueManda(m.map((e) => e.p.mood));
      out.add(Marker(
        point: punto,
        width: _Volumen.ancho(tam),
        height: _Volumen.altoCaja(tam, _estilo.gota),
        alignment: _Volumen.anclaje(_estilo.gota),
        child: _Volumen(
          punto: punto,
          lado: tam,
          enGota: _estilo.gota,
          atenuado: _buscando,
          // Sin cadena propia para no tocar los cinco idiomas desde aquí: se
          // dice cuántos son y qué hace tocarlo, que es lo que necesita quien
          // no ve el mapa.
          etiqueta: '${m.length} · ${t.mapZoomIn}',
          onTap: () => _acercarA(punto),
          pin: (l) => _GrupoCerca(mood: mood, n: m.length, lado: l),
        ),
      ));
    }
    return out;
  }

  /// Los de fuera: color del mood y nada más. Sin foto, sin nombre, y sin
  /// ficha que abrir. Tocar una celda suelta no lleva a ningún sitio: sólo
  /// abre (o cierra, si ya estaba abierto) su popover con el mood, ver
  /// `_marcadorPopoverLejos`.
  ///
  /// Al alejar, varias celdas vecinas se funden en una sola bolita con la suma
  /// de la gente y el mood que manda — y siguen siendo igual de anónimas, que
  /// juntar no puede destapar nada: un grupo dice menos que sus partes. Ésa
  /// sí cambia de gesto: tocarla acerca, porque el popover de un montón de
  /// celdas no sabría a cuál está señalando.
  List<Marker> _marcadoresLejos(AppLocalizations t) {
    final montones =
        _juntar(widget.puntos, (z) => z.lat, (z) => z.lng, _tamPunto(true) * (1 + _vueloChapa));
    final out = <Marker>[];
    for (final m in montones) {
      final n = m.fold<int>(0, (a, z) => a + z.n);
      final lado = _tamPunto(n > 1);
      if (m.length == 1) {
        final z = m.first;
        final punto = LatLng(z.lat, z.lng);
        out.add(Marker(
          // Una bolita, no una burbuja con texto: el nombre del mood se lee al
          // tocarla (`_PopoverLejos`). Cuadrado y pequeño para que las celdas
          // vecinas no se monten entre ellas ni tapen el mapa.
          point: punto,
          width: _Volumen.ancho(lado),
          height: _Volumen.altoCaja(lado, false),
          child: _Volumen(
            punto: punto,
            lado: lado,
            // El ambiente **no lleva gota en ninguna propuesta**: la gota es de
            // la gente a la que se puede llegar, y esto es una celda anónima.
            // Que las dos cosas no compartan silueta es media explicación de la
            // regla del mapa, gratis.
            atenuado: _buscando,
            etiqueta: t.mapA11yAmbiente(z.n),
            // Sombra floja: el ambiente pesa poco en la vista a propósito, y
            // una sombra dura lo subiría al primer plano.
            suave: true,
            onTap: () => setState(() {
              _personaAbierta = null;
              _lejosAbierto = identical(_lejosAbierto, z) ? null : z;
            }),
            pin: (l) => _PuntoAmbiente(mood: z.mood, n: z.n, lado: l),
          ),
        ));
        continue;
      }
      final lat = m.map((z) => z.lat).reduce((a, b) => a + b) / m.length;
      final lng = m.map((z) => z.lng).reduce((a, b) => a + b) / m.length;
      final punto = LatLng(lat, lng);
      out.add(Marker(
        point: punto,
        width: _Volumen.ancho(lado),
        height: _Volumen.altoCaja(lado, false),
        child: _Volumen(
          punto: punto,
          lado: lado,
          atenuado: _buscando,
          etiqueta: t.mapA11yAmbiente(n),
          suave: true,
          onTap: () => _acercarA(punto),
          pin: (l) => _PuntoAmbiente(mood: _moodQueManda(m.map((z) => z.mood)), n: n, lado: l),
        ),
      ));
    }
    return out;
  }

  /// Cuánto hay que **correr de lado** un cartel de ancho [ancho] anclado en
  /// [donde] para que no se salga por el borde izquierdo ni por el derecho del
  /// mapa. Positivo = hacia la derecha.
  ///
  /// Los popovers van centrados en su marcador, así que a alguien pegado al
  /// canto del mapa el cartel se le salía y se leía a medias: media foto, el
  /// nombre cortado, un botón fuera. Arriba ya estaba resuelto volteándolo
  /// debajo del pin; de lado no se puede voltear, así que se **desliza**: se
  /// mete entero dentro dejando [_kMargenBorde] de aire, y quien sigue
  /// señalando al marcador es el pico ([_PicoPopover]), que se queda donde
  /// está el pin. El cartel se mueve, el ancla no.
  ///
  /// El deslizamiento se topa en media anchura para los dos lados: más allá el
  /// pico se saldría del propio cartel y ya no señalaría a nada. En un mapa
  /// más estrecho que el cartel no se toca nada (no hay sitio que ganar).
  double _desplazaLateral(LatLng donde, double ancho) {
    final cam = _mapa.camera;
    if (cam.size.width <= 0) return 0;
    final izq = cam.latLngToScreenOffset(donde).dx - ancho / 2;
    final tope = cam.size.width - ancho - _kMargenBorde;
    if (tope <= _kMargenBorde) return 0;
    return (izq.clamp(_kMargenBorde, tope) - izq).clamp(-ancho / 2, ancho / 2).toDouble();
  }

  /// El popover de la celda tocada: sólo si sigue en `widget.puntos` — si
  /// llegó un ambiente nuevo y ya no está, no hay a qué anclarlo, y un
  /// popover señalando al vacío es peor que ninguno. `Alignment.topCenter`
  /// deja el marcador entero por ENCIMA del punto (el punto queda en su
  /// borde inferior), que es anclarlo sin taparlo.
  List<Marker> _marcadorPopoverLejos() {
    final z = _lejosAbierto;
    if (z == null || !widget.puntos.any((p) => identical(p, z))) return const [];
    // La bolita ya no se pinta sobre el punto: flota por encima de su sombra
    // (ver [_Volumen]), así que el popover tiene que subir lo que mide la
    // bolita más el aire que la separa del suelo, o le caería encima.
    final alto = _Volumen.alto(_tamPunto(z.n > 1), false) + 8;
    const ancho = 160.0;
    final donde = LatLng(z.lat, z.lng);
    // Lo mismo que el de una persona: si la celda está pegada al canto del
    // mapa, el cartel se corre hacia dentro y el pico se queda señalando.
    final dx = _desplazaLateral(donde, ancho);
    return [
      Marker(
        point: donde,
        // El doble de ancho que el cartel: es el sitio que necesita para
        // correrse hasta media anchura a un lado o al otro SIN salirse de su
        // propio marcador (fuera de él lo recortaría la capa de marcadores).
        width: ancho * 2,
        height: 52 + _kPicoAlto + alto,
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: alto),
          // De pie y a su tamaño, igual que los pines: sin esto el escorzo lo
          // tumbaría contra el suelo y lo pintaría al doble, y un cartel con
          // texto tumbado no se lee.
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..rotateX(_inclinacion)
              ..scaleByDouble(1 / _escorzo, 1 / _escorzo, 1, 1),
            child: Align(
              alignment: Alignment(dx / (ancho / 2), 0),
              child: SizedBox(
                width: ancho,
                height: double.infinity,
                child: _PopoverLejos(punto: z, picoAlineado: _alineaPico(dx, ancho)),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  /// El popover de la persona tocada. Mismo patrón que el de la celda de
  /// fuera —anclado a su marcador, uno solo a la vez, se cierra tocando otra
  /// vez o tocando el mapa vacío— pero con lo suyo dentro: foto, nombre, mood,
  /// y desde ahí los dos sitios a los que se puede ir.
  ///
  /// Se busca por uid en `widget.people` en cada `build` y no se guarda el
  /// objeto: la lista se refresca sola, y si esa persona se ha ido del radio
  /// (o se ha metido en un grupo por el zoom) no hay a qué anclar el cartel.
  /// Se pinta sólo si sigue **suelta**, es decir, si el zoom actual la deja
  /// con marcador propio; si no, sale del `firstWhere` y no se pinta nada.
  List<Marker> _marcadorPopoverPersona(List<Foto> historias, Set<String> vistas) {
    final uid = _personaAbierta;
    if (uid == null) return const [];
    NearbyUser? buscada;
    for (final q in widget.people) {
      if (q.uid == uid) buscada = q;
    }
    final persona = buscada;
    if (persona == null) return const [];
    final la = persona.lat, ln = persona.lng;
    if (la == null || ln == null) return const [];
    final g = posAproximada(persona.uid, la, ln, kCeldaFinaM);
    final conHistoria = widget.conHistoria.contains(persona.uid) &&
        historias.any((f) => f.userId == persona.uid);
    // Igual que en el del ambiente: el cartel sube lo que mide el pin más el
    // aire que lo separa del suelo, o le caería encima.
    final alto = _Volumen.alto(_tamAvatar, _estilo.gota) + 8;
    // 138 + la fila de acciones (38 de botón + 8 de aire). El alto va a mano
    // porque de él salen las dos decisiones de colocación del cartel (si cabe
    // arriba del pin y cuánto ocupa el marcador); si crece el contenido y esto
    // no, el cartel se recorta por abajo.
    const altoCartel = 184.0;
    const ancho = 226.0;
    final donde = LatLng(g.lat, g.lng);

    // **Arriba o abajo, según quepa.** Un cartel siempre por encima del pin se
    // sale del mapa cuando tocas a alguien que está en la franja de arriba: se
    // vio en la primera prueba, con el nombre y el chip cortados por el borde
    // de la tarjeta. Si no cabe arriba, se pone debajo del pin, que es lo que
    // hace cualquier mapa. `topCenter` deja el cartel POR ENCIMA del punto (el
    // punto le queda en el borde de abajo) y `bottomCenter`, por debajo.
    var arriba = true;
    final cam = _mapa.camera;
    if (cam.size.height > 0) {
      arriba = cam.latLngToScreenOffset(donde).dy > altoCartel + _kPicoAlto + alto + 8;
    }
    // **Y de lado, deslizando.** De izquierda a derecha no hay nada que
    // voltear, así que el cartel se corre hacia dentro lo justo para no
    // recortarse (ver [_desplazaLateral]) y el pico se queda sobre el pin.
    final dx = _desplazaLateral(donde, ancho);
    return [
      Marker(
        point: donde,
        // El doble de ancho que el cartel: es el sitio que necesita para
        // correrse hasta media anchura a un lado o al otro SIN salirse de su
        // propio marcador (fuera de él lo recortaría la capa de marcadores).
        width: ancho * 2,
        height: altoCartel + _kPicoAlto + alto,
        alignment: arriba ? Alignment.topCenter : Alignment.bottomCenter,
        child: Padding(
          padding: arriba ? EdgeInsets.only(bottom: alto) : EdgeInsets.only(top: alto),
          // De pie y a su tamaño, igual que los pines: con el mapa plano esto
          // es la identidad y no cuesta nada, y si algún día se vuelve a
          // encender [_inclinacion] el cartel sigue leyéndose.
          child: Transform(
            alignment: arriba ? Alignment.bottomCenter : Alignment.topCenter,
            transform: Matrix4.identity()
              ..rotateX(_inclinacion)
              ..scaleByDouble(1 / _escorzo, 1 / _escorzo, 1, 1),
            child: Align(
              alignment: Alignment(dx / (ancho / 2), 0),
              child: SizedBox(
                width: ancho,
                height: double.infinity,
                child: _PopoverPersona(
                  persona: persona,
                  conHistoria: conHistoria,
                  yaVistas: _todasVistas(persona.uid, historias, vistas),
                  // El pico va al pie si el cartel está encima del pin, y en la
                  // cabeza si está debajo: siempre por el lado que mira al pin.
                  picoAbajo: arriba,
                  picoAlineado: _alineaPico(dx, ancho),
                  onHistoria: () {
                    _cerrarPopovers();
                    _abrirHistoria(context, persona, historias);
                  },
                  onFicha: () {
                    _cerrarPopovers();
                    widget.onPersona(persona);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// La caja de un marcador: lo centra en su coordenada, le da etiqueta y gesto,
/// y —si hay escorzo— lo deja erguido mirando a la cámara.
///
/// **Ya no pinta ni sombra en el suelo ni alza.** Es el cambio que pidió el
/// dueño después de ver la captura: «las sombras se ven como manchas grises
/// sueltas bajo los pines, despegadas. O las pegas bien o las quitas». Se
/// intentó pegarlas dos veces —elipse más pequeña, más clara, más aplastada,
/// sin desplazamiento lateral— y sobre un mapa de calles claro con marcadores
/// de 22 a 46 px seguía leyéndose como una pelusa gris debajo de cada pin: a
/// ese tamaño no hay elipse que parezca una sombra de contacto, sólo una
/// mancha. Quitarlas arregla de paso el otro defecto que arrastraban, que el
/// pin quedara **descolocado respecto a su marca**: ahora el pin va centrado
/// justo en su coordenada y ya no hay dos cosas que alinear.
///
/// Lo que sí queda de aquello, y hace el mismo papel sin ensuciar, es la
/// sombra **propia** de cada pin (`T.e1`, la misma de las tarjetas de la app):
/// pegada al canto, corta y translúcida. Despega el marcador del mapa sin
/// dejar nada suelto debajo.
///
/// Tampoco queda la corrección de tamaño por altura en pantalla: era la
/// convención del dibujo en perspectiva, y con el mapa plano ([_inclinacion] a
/// 0) sólo conseguía que dos personas del mismo grupo salieran de tamaños
/// distintos sin motivo.
class _Volumen extends StatelessWidget {
  const _Volumen({
    required this.punto,
    required this.lado,
    required this.etiqueta,
    required this.onTap,
    required this.pin,
    this.suave = false,
    this.enGota = false,
    this.atenuado = false,
  });

  /// Dónde está de verdad. Ya no decide el tamaño (ver arriba), pero se queda
  /// porque es lo que identifica al marcador y lo que usan los popovers.
  final LatLng punto;

  /// Lado del pin, el que ya decide el zoom (`_tamAvatar`, `_tamPunto`).
  final double lado;

  final String etiqueta;

  /// Qué hace tocarlo, o `null` si no se toca (tu propio punto). Sin gesto no
  /// se anuncia como botón: prometer un toque que no hace nada es peor que no
  /// prometer ninguno.
  final VoidCallback? onTap;

  /// El marcador en sí, pedido al lado que toque. Se pasa como función y no
  /// como widget ya hecho porque el lado depende del escorzo.
  final Widget Function(double lado) pin;

  /// Sin uso desde que no hay sombra en el suelo. Se deja el parámetro para no
  /// tocar las llamadas del ambiente, que sí distinguen «esto pesa menos».
  final bool suave;

  /// El pin es una **gota** ([_PintaGota]) y no un disco. Cambia la geometría
  /// entera del marcador: una gota no se centra en su punto, se **clava** en
  /// él con la punta, así que es más alta que ancha y la caja cuelga por
  /// encima de la coordenada en vez de repartirse a los dos lados.
  final bool enGota;

  /// Está atenuado porque hay una búsqueda en marcha y éste no coincide (ver
  /// [MapaMoodis.filtro]). No desaparece: baja de intensidad para que lo que sí
  /// coincide se lea el primero.
  final bool atenuado;

  /// Cuánto mide una gota de alto en anchos de su cabeza. 1,34 es lo que deja
  /// la punta afilada sin que parezca un globo con hilo.
  static const double kGotaAlto = 1.34;

  /// Ancho de la caja del [Marker]. Sobra sitio a los lados para la chapita del
  /// número, que sale por la esquina, y para que el dedo acierte aunque el pin
  /// sea pequeño. La caja va vacía salvo el pin: el gesto vive dentro y no se
  /// come los toques de los marcadores vecinos.
  static double ancho(double lado) => lado * (1 + _vueloChapa * 2);

  /// Alto de la caja del [Marker]. Un disco la tiene cuadrada; una gota es más
  /// alta —lo que mide ella, más el vuelo de la chapa, que sólo le sobresale
  /// por ARRIBA porque abajo está la punta y ahí no cuelga nada—.
  static double altoCaja(double lado, bool enGota) =>
      enGota ? lado * (kGotaAlto + _vueloChapa) : ancho(lado);

  /// Lo que ocupa el marcador por ENCIMA de su coordenada; lo necesitan los
  /// popovers para anclarse sin taparlo. Un disco está centrado en su punto, así
  /// que es media altura; una gota está entera por encima de él.
  static double alto(double lado, bool enGota) =>
      enGota ? altoCaja(lado, enGota) : lado / 2;

  /// Dónde cae la coordenada dentro de la caja. Un disco, en el centro; una
  /// gota, en el borde de abajo, que es donde tiene la punta.
  static Alignment anclaje(bool enGota) => enGota ? Alignment.topCenter : Alignment.center;

  @override
  Widget build(BuildContext context) {
    // Dividido por [_escorzo] porque, cuando hay inclinación, el mapa entero
    // va agrandado para que el trapecio tape el recorte: sin esto, tumbar la
    // cámara engordaría de paso todos los marcadores. Con el mapa plano
    // `_escorzo` vale 1 y esto no hace nada.
    final l = lado / _escorzo;

    return SizedBox(
      width: ancho(lado),
      height: altoCaja(lado, enGota),
      // Una gota se apoya en el suelo: se alinea al fondo de su caja, que es
      // donde está su coordenada. Un disco va centrado, como siempre.
      child: Align(
        alignment: enGota ? Alignment.bottomCenter : Alignment.center,
        child: Opacity(
          // Atenuado, no escondido: durante una búsqueda el resto del barrio
          // se queda de fondo. Al 34 % se sigue viendo que hay gente y ya no
          // compite con quien se está buscando.
          opacity: atenuado ? 0.34 : 1,
          child: SizedBox(
          width: l,
          height: enGota ? l * kGotaAlto : l,
          // El pin se gira al REVÉS que el mapa, sobre sus propios pies: si
          // hay escorzo, éste lo tumbaría contra el suelo —una cara vista
          // desde arriba deja de ser una cara— y esto lo vuelve a poner de
          // pie, como una figurita clavada en el terreno. Con `_inclinacion` a
          // 0 es la identidad.
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()..rotateX(_inclinacion),
            child: Semantics(
              button: onTap != null,
              label: etiqueta,
              child: onTap == null
                  ? pin(l)
                  : GestureDetector(
                      onTap: onTap,
                      behavior: HitTestBehavior.opaque,
                      child: pin(l),
                    ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

/// **La gota**: la silueta de la propuesta [EstiloMapa.gota]. Un círculo arriba
/// —la cabeza, donde va la foto o el icono del mood— y dos tangentes que bajan
/// a cerrar en punta abajo, que es la chincheta de los mapas de toda la vida.
///
/// Por qué merece ser una propuesta y no un adorno: un disco flota, y sobre un
/// mapa **no se sabe dónde está clavado** —¿en su centro?, ¿en su borde de
/// abajo?—. Una gota lo dice sola: está donde tiene la punta. Es lo que hace
/// que un mapa con marcadores en gota se lea como un mapa y uno con discos como
/// una lista de caras encima de un mapa.
///
/// Se pinta a mano y no con `BoxDecoration` porque la forma no es ningún
/// rectángulo redondeado: la sombra tiene que seguir la silueta (por eso
/// `drawShadow` con el mismo camino) o se vería un rectángulo de sombra
/// asomando por la punta.
class _PintaGota extends CustomPainter {
  const _PintaGota({required this.relleno, this.aura});

  /// El cuerpo de la gota. Blanco para las personas (recorta la foto contra el
  /// mapa) y el color del mood para los grupos.
  final Color relleno;

  /// Halo difuminado del color del mood, o `null`. Sólo lo pide la propuesta
  /// nocturna: sobre negro es lo que hace que el mood **brille**.
  final Color? aura;

  /// El camino de la gota para una caja de [s].
  ///
  /// La cuenta: la cabeza es un círculo de radio `r` centrado a `r` del borde
  /// de arriba, y la punta cae en el centro del borde de abajo, a `d = alto - r`
  /// del centro del círculo. Las dos rectas que unen punta y cabeza tienen que
  /// ser **tangentes**, o se vería el codo: el punto de tangencia está a un
  /// ángulo `θ = acos(r / d)` de la vertical, así que el arco va del uno al
  /// otro por el lado de ARRIBA (barrido negativo) y luego se baja a la punta.
  static ui.Path camino(Size s) {
    final r = s.width / 2;
    final d = s.height - r;
    // Si la caja fuera casi cuadrada no habría tangente que valga (`r/d > 1`):
    // se topa para que la forma degenere en un círculo en vez de reventar.
    final cos = (r / d).clamp(-1.0, 1.0).toDouble();
    final ang = math.acos(cos);
    final desde = math.pi / 2 - ang;
    final barrido = 2 * ang - 2 * math.pi;
    return ui.Path()
      ..arcTo(Rect.fromCircle(center: Offset(r, r), radius: r), desde, barrido, true)
      ..lineTo(r, s.height)
      ..close();
  }

  @override
  void paint(Canvas lienzo, Size s) {
    final c = camino(s);
    final a = aura;
    if (a != null) {
      lienzo.drawPath(
        c,
        Paint()
          ..color = a
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.30),
      );
    }
    // La sombra sigue la silueta, no una caja: por la punta se vería el canto.
    lienzo.drawShadow(c, T.ink.withValues(alpha: 0.55), s.width * 0.10, false);
    lienzo.drawPath(c, Paint()..color = relleno..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(_PintaGota otro) => otro.relleno != relleno || otro.aura != aura;
}

/// Una celda de ambiente: un disco **gris y apagado**, con cuántas personas hay
/// si son más de una. Ni foto ni nombre: no hay identidad que enseñar y tampoco
/// hueco donde colarla.
///
/// Gris y no del color del mood **a propósito**: el color es de la gente con la
/// que puedes hacer algo. Pintar de rosa a quien está a dos kilómetros y no
/// puedes ni tocar prometía una cercanía que no existe, y el mapa parecía lleno
/// de gente alcanzable. Apagado se lee de un vistazo: eso es ambiente, no
/// alguien a quien escribir.
class _PuntoAmbiente extends StatelessWidget {
  const _PuntoAmbiente({required this.mood, required this.n, required this.lado});

  final Mood? mood;

  /// Cuánta gente representa: la de una celda, o la suma de las celdas que se
  /// han fundido al alejar. Nunca quién.
  final int n;

  /// Diámetro en píxeles, que lo decide el zoom (`_tamPunto`). No es una
  /// constante porque una bolita de tamaño fijo, vista desde lejos, es una
  /// mancha del tamaño de un barrio.
  final double lado;

  @override
  Widget build(BuildContext context) {
    // Una bolita OSCURA y ya: ni texto, ni borde blanco, ni bocadillo. Es
    // ambiente de fondo, no un sitio al que ir, así que cuanto menos pese en la
    // vista, mejor se lee el mapa. El nombre del mood se lee al tocarla
    // (`_PopoverLejos`), que es donde hay sitio para escribirlo entero.
    //
    // Oscura con el emoji del mood dentro en gris: el apagado dice "con esto no
    // puedes hacer nada" y el dibujo dice "pero hay ambiente, y es de este
    // tipo". El emoji sustituye al pictograma; el gris se queda.
    // El número sólo sale cuando hay más de uno; con uno solo sobra y engorda la
    // bolita.
    final m = mood;
    final grande = n > 1;
    return Center(
      child: SizedBox(
        width: lado,
        height: lado,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: lado,
              height: lado,
              decoration: BoxDecoration(
                // Misma bola que el grupo de cerca, pero en oscuro: brillo
                // arriba a la izquierda para que no sea un agujero negro
                // recortado, y borde inferior más apagado.
                //
                // Los dos tonos los pone la propuesta: en las claras siguen
                // siendo los de siempre (gris oscuro sobre tinta), y en la
                // nocturna suben un punto y se les añade un filete tenue,
                // porque un disco casi negro sobre un mapa casi negro no es
                // discreto, es invisible. Sigue sin color y sigue sin
                // identidad, que es lo que tenía que decir.
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.5),
                  radius: 1.05,
                  colors: [
                    _estilo.ambienteAlto.withValues(alpha: 0.78),
                    _estilo.ambienteBajo.withValues(alpha: 0.74),
                    _estilo.ambienteBajo.withValues(alpha: 0.84),
                  ],
                  stops: const [0, 0.55, 1],
                ),
                shape: BoxShape.circle,
                border: _estilo.ambienteFilete == null
                    ? null
                    : Border.all(color: _estilo.ambienteFilete!, width: (lado * 0.05).clamp(0.8, 1.4)),
              ),
              alignment: Alignment.center,
              // El 0,46 no es capricho: el icono va dentro de un disco, y en
              // un disco lo que cabe es el cuadrado inscrito (0,70 del
              // diámetro). Con 0,54 los iconos anchos —el gorro de fiesta, la
              // mano saludando— se salían por los cantos. Con 0,46 caben
              // enteros y centrados, que era lo que se pedía.
              // Apagado, que es lo que era el `T.gray200` del icono: sin
              // color, pero en la banda clara para que se recorte contra el
              // disco oscuro (ver [MoodEmoji3DApagado], modo `sobreOscuro`).
              child: m == null ? null : MoodEmoji3DApagado(m, size: lado * 0.46, sobreOscuro: true),
            ),
            if (grande) _Chapa(n: n, fondo: T.ink, tinta: T.white, borde: T.white, lado: lado),
          ],
        ),
      ),
    );
  }
}

/// Varias personas **de tu radio** que al zoom actual caerían una encima de
/// otra: un disco del color del mood que manda, su icono y cuántos son.
///
/// Con color y no en gris como el ambiente de fuera, y a propósito: esta gente
/// sigue siendo tuya —alcanzable, con ficha y con chat—, sólo que ahora mismo
/// no cabe dibujada de uno en uno. El gris significa "no puedes hacer nada con
/// esto"; aquí sí puedes: acercas y ahí están.
///
/// Lo que **no** lleva es ninguna foto ni ningún nombre. No por privacidad
/// (son de tu radio, sus caras salen al acercar), sino porque un grupo no
/// tiene cara: enseñar la del primero de la lista sería decir que el marcador
/// es esa persona.
class _GrupoCerca extends StatelessWidget {
  const _GrupoCerca({required this.mood, required this.n, required this.lado});

  final Mood? mood;
  final int n;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final color = mood?.solid ?? T.pink;
    // Mismo 0,46 que en la bolita de ambiente: es lo que hace que el icono
    // quepa entero dentro del disco en vez de asomar por los cantos.
    // Con mood, su emoji; sin mood **se queda el icono de gente**: un grupo sin
    // mood común no tiene cara propia y no hay emoji que lo diga, así que ahí
    // el pictograma sigue siendo lo correcto. Aquí no se apaga nada: este grupo
    // SÍ es alcanzable.
    final dentro = mood == null
        ? Icon(Icons.group, size: lado * 0.46, color: T.white)
        : MoodEmoji3D(mood!, size: lado * 0.46);

    // **En gota**: el cuerpo entero va del color del mood y el icono se centra
    // en la cabeza, no en la caja —la caja es más alta que la cabeza y el
    // icono se iría a la barbilla—. La chapa del número sigue colgando de la
    // esquina de arriba, que es donde no hay nada.
    if (_estilo.gota) {
      final cabeza = lado;
      return SizedBox(
        width: lado,
        height: lado * _Volumen.kGotaAlto,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _PintaGota(
                  relleno: color,
                  aura: _estilo.aura ? color.withValues(alpha: 0.5) : null,
                ),
              ),
            ),
            Positioned(left: 0, top: 0, width: cabeza, height: cabeza, child: Center(child: dentro)),
            _Chapa(n: n, fondo: T.white, tinta: mood?.on ?? T.ink, borde: color, lado: lado),
          ],
        ),
      );
    }

    return Center(
      child: SizedBox(
        width: lado,
        height: lado,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: lado,
              height: lado,
              decoration: BoxDecoration(
                // Degradado radial y no color plano: un disco de un solo color
                // es una pegatina, y con el brillo arriba a la izquierda y la
                // sombra abajo a la derecha se lee como una bola.
                //
                // El brillo se ha bajado de 0,34 a 0,14: con 0,34 más de medio
                // disco salía lavado hacia el blanco y **todos los moods
                // acababan pareciendo el mismo lila pálido** sobre un mapa
                // claro — el «todo se ve lavado» de la revisión. La gramática
                // buena ya estaba escrita en Home: el chip activo es el color
                // del mood a pelo con el icono en blanco encima
                // (`MoodChipLarge`), y eso es lo que se copia aquí.
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.5),
                  radius: 1.05,
                  colors: [
                    Color.lerp(color, T.white, 0.14)!,
                    color,
                    Color.lerp(color, T.ink, 0.22)!,
                  ],
                  stops: const [0, 0.55, 1],
                ),
                shape: BoxShape.circle,
                border: Border.all(color: T.white, width: (lado * 0.07).clamp(1.5, 3.0)),
                boxShadow: [
                  ...T.e1,
                  // El aura del mood, sólo en la propuesta nocturna: sobre
                  // negro es lo que hace que el color **encienda** en vez de
                  // quedarse en una pegatina de color.
                  if (_estilo.aura)
                    BoxShadow(
                      color: color.withValues(alpha: 0.55),
                      blurRadius: lado * 0.62,
                      spreadRadius: lado * 0.06,
                    ),
                ],
              ),
              alignment: Alignment.center,
              child: dentro,
            ),
            // El número va en chapa blanca con la tinta del mood: en blanco
            // sobre el propio color se perdía con los moods claros.
            _Chapa(n: n, fondo: T.white, tinta: mood?.on ?? T.ink, borde: color, lado: lado),
          ],
        ),
      ),
    );
  }
}

/// La chapita del número que le cuelga a un grupo (o a un montón de celdas) de
/// la esquina.
///
/// Existe como widget propio porque era **el defecto más gordo** de la captura
/// que motivó «el mapa se ve como el culo»: estaba escrita con rellenos y
/// cuerpos de letra en píxeles fijos (`padding: 4/1`, `fontSize` con un
/// `clamp` por abajo de 8), y con el escorzo el mapa iba agrandado al doble,
/// así que la chapa se veía al doble mientras el disco encogía con el zoom.
/// Resultado: una pastilla blanca que ocupaba media chapa y **mordía el
/// disco**, tapándole el icono del mood.
///
/// Aquí todo se mide en proporción al lado del marcador, así que la chapa
/// encoge con él, y va **fuera** del disco —colgando de la esquina superior
/// derecha— en vez de encima: se lee el número y se sigue leyendo el mood.
class _Chapa extends StatelessWidget {
  const _Chapa({
    required this.n,
    required this.fondo,
    required this.tinta,
    required this.borde,
    required this.lado,
  });

  final int n;

  /// Fondo, texto y filete. El filete es lo que la despega del disco cuando
  /// los dos son claros (chapa blanca sobre mood amarillo, por ejemplo).
  final Color fondo, tinta, borde;

  /// Lado del marcador al que le cuelga. De aquí sale todo lo demás.
  final double lado;

  @override
  Widget build(BuildContext context) {
    // Alto de la chapa. El suelo de 12 px es el mínimo en el que un número de
    // dos cifras todavía se lee; el techo evita que a zoom máximo la chapa
    // crezca más que el propio icono.
    final d = (lado * 0.40).clamp(12.0, 18.0);
    return Positioned(
      // Pegada a la esquina y **hacia fuera**, no encima. La caja del marcador
      // ([_Volumen.caja]) reserva `_vueloChapa` de aire a cada lado justo para
      // esto, y el umbral de agrupación cuenta con ello para que dos chapas
      // vecinas no se pisen.
      right: -d * 0.34,
      top: -d * 0.22,
      child: Container(
        height: d,
        constraints: BoxConstraints(minWidth: d),
        padding: EdgeInsets.symmetric(horizontal: d * 0.2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: T.brFull,
          border: Border.all(color: borde, width: (lado * 0.035).clamp(1.0, 1.6)),
          boxShadow: T.e1,
        ),
        child: Text(
          '$n',
          style: T.tabular(T.caption).copyWith(
            fontSize: d * 0.6,
            fontWeight: FontWeight.w700,
            color: tinta,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// El mood de una persona, **como se pinta en Home y en Cerca**, reducido a
/// una insignia que quepa colgando de un avatar del mapa.
///
/// Era la segunda queja del dueño: «los emojis para los moods, y como salía en
/// el Home era mucho mejor». En el mapa el mood de alguien sólo se veía en el
/// color del aro —y sólo si tenía historia—, así que un mood compuesto por su
/// dueño (la bola 3D del constructor) o un emoji del catálogo de 430
/// **no se veía por ningún lado**: se perdía justo lo que esa persona se ha
/// molestado en componer.
///
/// Lo que se trae es el mismo reparto que ya usan `ChipMoodPropio` (Cerca) y
/// `MoodChipSmall`/`MoodChipLarge` (Home), sin el texto, que en el mapa no
/// cabe:
///
///  - **Mood propio** ⇒ el dibujo de verdad, pedido a `EmojiMoodOTexto`: la
///    bola compuesta si la hay (`comp`) y si no el emoji 3D del catálogo. Los
///    widgets son de `core/emoji_builder.dart` y aquí sólo se llaman. Van
///    sobre blanco con el filete del color de la bola, que es de donde
///    `ChipMoodPropio` saca su color: de la bola, no del mood de familia.
///  - **Mood del catálogo** ⇒ el color del mood a pelo con su icono en blanco
///    encima, que es exactamente el chip activo de Home. Nada de fondos
///    lavados: sobre un mapa claro, `soft` desaparecía.
///
/// A tamaño pequeño el sistema de emojis ya simplifica solo (por debajo de
/// 30 px se quita difuminados y detalle), así que no hace falta dibujar aquí
/// ninguna versión reducida: basta con no pedirla más pequeña de la cuenta,
/// y de eso se encarga el suelo de [_MapaMoodisState._tamAvatar].
class _MoodMini extends StatelessWidget {
  const _MoodMini({required this.persona, required this.lado});

  /// Diámetro por debajo del cual la bola 3D deja de ser un dibujo y pasa a ser
  /// una mancha de color, y hay que pintar el pictograma plano.
  ///
  /// El dueño mandó el recorte de una insignia del mapa: «el estado del emoji
  /// 3D sale muy raro». No estaba recortada ni descentrada, y `MoodEmoji3D` no
  /// tiene nada roto —el mismo emoji, en el marcador de un grupo, sale
  /// perfecto—. Era aritmética: la insignia mide 13 px en el mapa y la bola de
  /// dentro acaba dibujándose a unos 8. Una bola con brillos, sombra y
  /// accesorios a 8 px no puede leerse, y encima varias se funden con su
  /// propio fondo (😊 sobre ámbar, 🍹 sobre naranja, 🎉 sobre morado).
  ///
  /// Un pictograma plano sí está hecho para eso: una silueta de un color sobre
  /// otro, legible a 10 px, que es de donde venían los seis moods. Así que la
  /// bola se queda para cuando hay sitio (insignias grandes, popovers, fichas)
  /// y aquí abajo manda la silueta. El emoji que no se lee no informa de nada.
  ///
  /// 20 px sale de mirar los seis a tamaño real sobre el mapa claro
  /// (`docs/qa-capturas/mood-insignia/`): por encima la bola aguanta, por
  /// debajo se va.
  static const double _ladoMinimoParaBola = 20;

  final NearbyUser persona;

  /// Diámetro de la insignia.
  final double lado;

  @override
  Widget build(BuildContext context) {
    final mp = persona.moodPropio;
    final m = persona.mood;
    if (mp == null && m == null) return const SizedBox.shrink();

    final Color fondo, filete;
    final Widget dentro;
    if (mp != null) {
      final col = coloresDeMoodPropio(mp);
      fondo = T.white;
      filete = col.solid;
      // 0,74 y no 0,6: `EmojiMoodOTexto` ya compensa por dentro el aire de la
      // caja (×1,4 la bola, ×1,2 el emoji), así que el dibujo sale más chico
      // que el número que se le pide.
      dentro = EmojiMoodOTexto(comp: mp.comp, emoji: mp.emoji, size: lado * 0.5);
    } else if (lado >= _ladoMinimoParaBola) {
      fondo = T.white;
      filete = m!.solid;
      // 0,5 y no el 0,56 del icono: `EmojiMoodOTexto` ya compensa por
      // dentro el aire de la caja (×1,2 el emoji), así que con 0,56 el
      // dibujo se salía del disco. Mismo número que el mood propio de
      // arriba, que es lo que hace que las dos insignias midan igual.
      dentro = MoodEmoji3D(m, size: lado * 0.5);
    } else {
      // Insignia pequeña ⇒ pictograma plano. Ver [_ladoMinimoParaBola].
      //
      // Los tres colores son la terna que el mood ya trae para justo esto:
      // `soft` de fondo, `on` para lo que va encima —está elegido para leerse
      // sobre `soft`— y `solid` en el filete, que es quien sigue cantando de
      // qué mood se trata a un metro de distancia.
      fondo = m!.soft;
      filete = m.solid;
      dentro = Icon(m.icon, size: lado * 0.58, color: m.on);
    }

    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fondo,
        shape: BoxShape.circle,
        border: Border.all(color: filete, width: (lado * 0.1).clamp(1.2, 2.2)),
        boxShadow: T.e1,
      ),
      child: dentro,
    );
  }
}

/// El marcador de una persona de tu radio: su foto, y colgando de la esquina
/// la insignia de su mood ([_MoodMini]).
///
/// El disco blanco de debajo no es decoración: sobre un mapa de calles con
/// manchas verdes, rosas y grises, una foto recortada a círculo se confunde
/// con el terreno. El filete blanco la recorta, y la sombra propia (`T.e1`, la
/// misma de las tarjetas de la app) la despega **sin dejar ninguna mancha
/// suelta debajo** — que era la otra queja de la revisión.
///
/// Cuando su popover está abierto el filete se pone rosa: con varios avatares
/// juntos hay que poder ver de cuál sale el cartel.
class _PinPersona extends StatelessWidget {
  const _PinPersona({
    required this.persona,
    required this.lado,
    required this.conHistoria,
    required this.yaVistas,
    required this.anchoAro,
    required this.destacado,
    this.esTu = false,
  });

  final NearbyUser persona;
  final double lado;

  /// Tiene historia viva ⇒ lleva anillo de color, igual que en Home y en Cerca.
  ///
  /// **Aquí se pasa el dato, no la puerta — y el porqué importa.** Esto era un
  /// `VoidCallback? abrirHistoria`: el aro era «hay callback» y el avatar se
  /// pedía con [MAvatar.conHistoria], que trae aro y gesto atados. Se hizo así
  /// tras una queja del dueño («al pulsar no me abre una historia») porque
  /// pintar el aro en un sitio y decidir el toque en otro ya los había separado
  /// una vez.
  ///
  /// Lo que se ata sigue atado, pero un escalón más arriba: el toque es ahora
  /// del MARCADOR entero y abre el cartel de esa persona, y es el cartel el que
  /// lleva el botón «Historia». Así que el avatar del pin no abre nada por su
  /// cuenta y se pide con [MAvatar.aroHistoria] —el aro sin gesto, con los tres
  /// estados decididos dentro de `MAvatar` como siempre—. Un aro que no lleve a
  /// ninguna parte sigue sin poder existir: para que este `bool` sea cierto,
  /// quien monta el marcador ya ha comprobado que hay historia viva, y el
  /// camino para verla está a un toque.
  final bool conHistoria;

  bool get aro => conHistoria;

  /// Ya se le han visto **todas** las historias vivas: el aro se pinta gris en
  /// vez de a color. El aro tiene tres estados —color (queda algo por ver),
  /// gris (nada por ver) y ninguno (no tiene)— y sin esto sólo tenía dos, que
  /// era la queja: «no se queda gris».
  final bool yaVistas;

  final double anchoAro;

  /// Su popover está abierto ahora mismo.
  final bool destacado;

  /// **Esta gota eres tú** ([_MapaMoodisState._marcadorTu]).
  ///
  /// Cambia dos cosas y ninguna estructural: el cuerpo de la gota se pinta
  /// rosa y el halo del mood se cambia por un halo rosa que sale en las tres
  /// propuestas, también en las claras. Todo lo demás —la foto, la insignia,
  /// la silueta, la sombra— es exactamente lo mismo que se pinta para un
  /// vecino, que es lo que pedía el encargo: salir igual que los demás, pero
  /// que no te confundan con uno.
  final bool esTu;

  @override
  Widget build(BuildContext context) {
    // SIN CANTO. La foto ocupa la cabeza entera de la gota.
    //
    // Esto era `lado * 0.06` (hasta 3 px) y luego un filo de 1,2, y las dos
    // veces el dueño lo vio como lo que era: una aureola blanca rodeando la
    // cara, con la cara encogida dentro. Lo que ese margen hacía —separar la
    // foto del mapa— lo hace ya la sombra de la gota (`_Volumen`) y la punta
    // blanca de abajo. Si algún día hiciera falta separar más, se toca la
    // sombra: un anillo alrededor de la cara se lee como adorno.
    //
    // La única excepción eres TÚ, y por lo contrario de lo que se quitó: aquí
    // el canto no es un adorno alrededor de una cara, es lo que dice cuál de
    // todas esas caras es la tuya. Va rosa (`cuerpo`), no blanco, así que no
    // reaparece la aureola: reaparece un aro de color de la marca, y sólo en un
    // marcador de todo el mapa. Sin él no se distinguiría nada, porque con la
    // foto pegada al borde el cuerpo de la gota queda tapado del todo en la
    // propuesta de disco.
    final borde = esTu ? (lado * 0.09).clamp(2.0, 3.5) : 0.0;
    // El suelo sube de 13 a 15: 13 era justo donde el dueño lo vio y donde no
    // cabe ni la silueta con su filete. El techo sube a 24 para que en los
    // marcadores grandes la insignia llegue a los 20 de la bola.
    final mini = (lado * 0.5).clamp(15.0, 24.0);
    final cuerpo = destacado || esTu ? T.pink : T.white;
    // El color del aura sale del mood de esa persona; sin mood, del rosa de la
    // marca, que es el color que ya lleva todo lo demás sin color propio.
    //
    // El tuyo es la excepción: rosa fijo y en TODAS las propuestas, no sólo en
    // la nocturna. En las claras un aura de color ensucia (ver [_estilo.aura]),
    // pero la tuya no es adorno: es lo que te encuentra de un vistazo y lo que
    // te ata al círculo de 500 m, que sale de tu punto y es de este mismo rosa.
    // Era lo que ya hacía tu punto liso de antes y no se pierde al ponerte
    // cara.
    final Color? aura = esTu
        ? T.pink.withValues(alpha: 0.5)
        : (_estilo.aura ? (persona.mood?.solid ?? T.pink).withValues(alpha: 0.55) : null);
    // Con historia, [MAvatar.aroHistoria]: el aro con sus tres estados y NADA
    // de gesto propio. El toque es del marcador entero y abre el cartel, que es
    // lo que pidió el dueño; si el avatar se quedase el suyo (que es lo que
    // hacía [MAvatar.conHistoria]) volvería a comerse el toque justo encima de
    // la cara, que es donde la gente pulsa. Sin historia, `MAvatar` a secas.
    //
    // Ya no hace falta el `ExcludeSemantics` que llevaba: estaba porque
    // `MAvatar.conHistoria` anunciaba su propio botón —«Ver las historias de
    // Fulana»— encima del botón del marcador, y un lector de pantalla leía a
    // esa persona dos veces (de ahí que un barrido contase 24 donde el rótulo
    // decía 23). Sin gesto no hay segundo botón que callar.
    final foto = conHistoria
        ? MAvatar.aroHistoria(
            persona.name,
            yaVistas: yaVistas,
            // `mood` NO tiñe el aro: desde que el aro significa historia, el
            // color del mood sólo pinta el disco de debajo de la inicial
            // cuando alguien no tiene foto. Se sigue pasando por eso.
            mood: persona.mood,
            size: lado - borde * 2,
            ringWidth: anchoAro,
            photoUrl: urlFoto(persona.photoUrl),
          )
        : MAvatar(
            persona.name,
            mood: persona.mood,
            size: lado - borde * 2,
            photoUrl: urlFoto(persona.photoUrl),
          );

    // **En gota**: la foto va en la cabeza y la insignia del mood se baja a la
    // altura de la barbilla, colgando por la derecha. En el disco iba en la
    // esquina de abajo; aquí abajo está la punta, y taparla con la insignia
    // sería quitarle a la gota lo único que la hace gota.
    if (_estilo.gota) {
      return SizedBox(
        width: lado,
        height: lado * _Volumen.kGotaAlto,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _PintaGota(relleno: cuerpo, aura: aura))),
            Positioned(left: borde, top: borde, width: lado - borde * 2, height: lado - borde * 2, child: foto),
            Positioned(
              right: -mini * 0.16,
              top: lado - mini * 0.72,
              child: _MoodMini(persona: persona, lado: mini),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: lado,
      height: lado,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: lado,
            height: lado,
            padding: EdgeInsets.all(borde),
            decoration: BoxDecoration(
              color: cuerpo,
              shape: BoxShape.circle,
              boxShadow: [
                ...(destacado ? T.e2 : T.e1),
                if (aura != null)
                  BoxShadow(color: aura, blurRadius: lado * 0.62, spreadRadius: lado * 0.06),
              ],
            ),
            child: foto,
          ),
          // Abajo a la derecha y no arriba: arriba es donde le cuelga la chapa
          // del número a los grupos, y así las dos insignias del mapa no
          // ocupan nunca la misma esquina.
          Positioned(
            right: -mini * 0.22,
            bottom: -mini * 0.14,
            child: _MoodMini(persona: persona, lado: mini),
          ),
        ],
      ),
    );
  }
}

/// Popover de una persona del mapa, ya tocada: foto, nombre y su mood, y desde
/// ahí los dos sitios a los que se puede ir.
///
/// Es lo que pidió el dueño: «cuando pulso un perfil en el mapa me ha de salir
/// una pestañita de ahí». Antes, tocar a alguien saltaba directo —al visor de
/// historias si tenía aro, a la ficha si no—, así que el mapa se vaciaba de un
/// roce y no había forma de mirar quién es alguien sin salir del mapa.
///
/// **Cómo queda repartido el toque**, que es lo que hay que revisar si al
/// dueño no le encaja:
///
///  - Tocar a una **persona** abre esta pestañita. Ya no salta a ningún sitio.
///  - El **aro** sigue significando lo mismo (hay historia que ver) y ahora lo
///    cumple el botón «Historia», que sólo aparece si de verdad la hay.
///  - «Perfil» abre la ficha de siempre.
///  - Un **grupo** sigue acercando el mapa, y una **celda de fuera** sigue
///    sacando su popover anónimo de sólo el mood. Eso no cambia.
///
/// Los textos son cadenas que ya existen en los cinco idiomas: no se inventa
/// ninguna clave nueva desde aquí. Las cortas van en los botones y las largas
/// —«Ver las historias de X», «Ver la ficha de X»— en la semántica, que es
/// donde hace falta el nombre.
class _PopoverPersona extends StatelessWidget {
  const _PopoverPersona({
    required this.persona,
    required this.conHistoria,
    required this.yaVistas,
    required this.picoAbajo,
    required this.picoAlineado,
    required this.onHistoria,
    required this.onFicha,
  });

  final NearbyUser persona;
  final bool conHistoria;

  /// Ya se le han visto todas: el aro de la tarjeta se apaga a gris, igual que
  /// el del marcador. Los dos salen del mismo cálculo
  /// ([_MapaMoodisState._todasVistas]) para que no puedan decir cosas
  /// distintas de la misma persona a la vez y en la misma pantalla.
  final bool yaVistas;

  /// Por qué lado sale el pico: al pie (cartel encima del pin) o en la cabeza.
  final bool picoAbajo;

  /// Dónde va el pico a lo ancho del cartel, de -1 (canto izquierdo) a 1
  /// (canto derecho). Lo calcula quien ancla el cartel, porque sólo él sabe
  /// cuánto ha tenido que correrlo para que no se recortara.
  final double picoAlineado;

  final VoidCallback onHistoria, onFicha;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final mp = persona.moodPropio;
    final m = persona.mood;
    // La separación del marcador NO se pone aquí: la pone quien lo ancla
    // (`_marcadorPopoverPersona`), porque depende de si el cartel va encima o
    // debajo del pin. Poniéndola en los dos sitios el cartel salía descolgado.
    //
    // El pico va FUERA de la tarjeta, en la columna: es lo que sigue señalando
    // al pin cuando la tarjeta se ha corrido de lado para no salirse del mapa.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!picoAbajo) _PicoPopover(haciaAbajo: false, alineado: picoAlineado),
        Expanded(
          child: Container(
        padding: const EdgeInsets.all(T.s3),
        decoration: BoxDecoration(color: _estilo.superficie, borderRadius: T.brMd, boxShadow: T.e2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MAvatar(
                  persona.name,
                  mood: m,
                  size: 38,
                  ring: conHistoria,
                  // Aquí el aro se pide a mano (`ring`) y no por
                  // `MAvatar.conHistoria`, porque la tarjeta no abre nada al
                  // tocar el avatar: para eso tiene su botón «Historia». Así
                  // que el color hay que decirlo, y se dicen los dos mismos
                  // tonos que pinta el avatar solo.
                  ringColor: yaVistas ? T.gray400 : T.pink,
                  ringWidth: 2.5,
                  photoUrl: urlFoto(persona.photoUrl),
                ),
                const SizedBox(width: T.s2),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        persona.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        // `T.label` trae la tinta clavada: sobre una tarjeta
                        // oscura habría que leer un nombre casi negro.
                        style: T.label.copyWith(color: _estilo.tinta),
                      ),
                      // El mood, con el MISMO chip que la fila de Cerca: el de
                      // mood propio si esa persona se compuso uno, y el del
                      // catálogo si lleva uno de los seis. `FittedBox` y no un
                      // ancho máximo, por lo mismo que allí: con un ancho
                      // máximo la etiqueta salía recortada a «Quiero conoce…»,
                      // que no es ningún mood.
                      if (mp != null || m != null) ...[
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: mp != null
                              ? ChipMoodPropio(
                                  emoji: mp.emoji,
                                  texto: mp.texto,
                                  base: mp.base,
                                  comp: mp.comp,
                                )
                              : MoodChipSmall(m!),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: T.s2),
            Row(
              children: [
                if (conHistoria) ...[
                  Expanded(
                    child: _BotonPopover(
                      texto: t.storyMenuTitle,
                      etiqueta: t.personA11yOpenStories(persona.name),
                      icono: Icons.auto_stories_outlined,
                      relleno: true,
                      onTap: onHistoria,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: _BotonPopover(
                    texto: t.navProfile,
                    etiqueta: t.mapA11yPerson(persona.name),
                    icono: Icons.person_outline,
                    relleno: false,
                    onTap: onFicha,
                  ),
                ),
              ],
            ),
            // LAS MISMAS ACCIONES QUE EN LA LISTA.
            //
            // Al tocar una chincheta se llegaba al perfil y poco más, y el
            // dueño lo dijo así (28-ago-2026): «a los del mapa, aparte de
            // perfil, me han de salir los iconitos estos de enviar mensaje y
            // todo esto que sale en lista». Es `AccionesPersona`, el MISMO
            // widget que pinta la fila de Cerca: escribir/solicitar (con sus
            // estados) y el corazón. Nada de botones nuevos aquí — dibujarlos
            // otra vez es como se llega a que el mapa y la lista digan cosas
            // distintas de la misma persona.
            //
            // Centrados y no pegados a un lado: el cartel es estrecho y son
            // dos círculos sueltos, no una columna al final de una fila.
            const SizedBox(height: T.s2),
            Center(child: AccionesPersona(person: persona, onFicha: onFicha)),
          ],
        ),
          ),
        ),
        if (picoAbajo) _PicoPopover(haciaAbajo: true, alineado: picoAlineado),
      ],
    );
  }
}

/// Uno de los dos botoncitos del popover de una persona. Rosa relleno el que
/// lleva a la historia (es lo que promete el aro) y perfilado el de la ficha:
/// dos botones iguales no dicen cuál es el que se esperaba.
class _BotonPopover extends StatelessWidget {
  const _BotonPopover({
    required this.texto,
    required this.etiqueta,
    required this.icono,
    required this.relleno,
    required this.onTap,
  });

  final String texto, etiqueta;
  final IconData icono;
  final bool relleno;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // El relleno rosa manda sobre el estilo (es la acción principal y su tinta
    // es blanca en las tres propuestas); el perfilado se va con la tarjeta:
    // sobre una tarjeta oscura, un botón blanco con filete gris claro es un
    // parche.
    final tinta = relleno ? T.white : _estilo.tinta;
    return Semantics(
      button: true,
      label: etiqueta,
      child: Material(
        color: relleno ? T.pink : _estilo.superficie,
        shape: RoundedRectangleBorder(
          borderRadius: T.brFull,
          side: BorderSide(color: relleno ? T.pink : _estilo.bordeSuave),
        ),
        child: InkWell(
          borderRadius: T.brFull,
          onTap: onTap,
          child: SizedBox(
            height: 32,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icono, size: 14, color: tinta),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.caption.copyWith(fontWeight: FontWeight.w600, color: tinta),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
/// Popover de una celda de fuera, ya tocada: el mood de la celda con icono y
/// texto, **y nada más** — sin nombre, sin edad, sin ficha, sin chat. La
/// bolita gris de abajo ya dice el mood a quien mira el mapa entero; esto es
/// para quien ha tocado UNA celda en concreto y quiere confirmarlo, con el
/// mismo icono que usa el resto de la app para ese mood en vez de tener que
/// leer sólo texto pequeño.
///
/// Se cierra tocando otra vez la celda o tocando el mapa en cualquier otro
/// sitio (`_MapaMoodisState`); no lleva ninguna acción propia.
class _PopoverLejos extends StatelessWidget {
  const _PopoverLejos({required this.punto, required this.picoAlineado});

  final MoodPunto punto;

  /// Dónde va el pico a lo ancho del cartel (-1 izquierda, 1 derecha). Igual
  /// que en [_PopoverPersona]: si el cartel se ha corrido para no salirse por
  /// el canto del mapa, el pico se queda encima del punto.
  final double picoAlineado;

  @override
  Widget build(BuildContext context) {
    final m = punto.mood;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: _estilo.superficie, borderRadius: T.brMd, boxShadow: T.e2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (m != null) ...[
                  // 17 y no 16: es el suelo por debajo del cual el confeti
                  // de Fiesta y la copa del After se vuelven mancha. Un píxel
                  // no mueve el cartel.
                  MoodEmoji3D(m, size: 17),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    m?.etiquetaCorta(context.t) ?? context.t.mapLegendFar,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.caption
                        .copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: _estilo.tinta),
                  ),
                ),
              ],
            ),
          ),
        ),
        _PicoPopover(haciaAbajo: true, alineado: picoAlineado),
        // Separación del punto: si el pico tocara la bolita gris, no se leería
        // cuál señala.
        const SizedBox(height: 8),
      ],
    );
  }
}

/// La punta del cartel: el triangulito que lo pega a su marcador.
///
/// Existe por el deslizamiento lateral. Mientras el cartel iba siempre
/// centrado en el pin, el ancla se veía sola; en cuanto se corre para no
/// recortarse contra el borde del mapa, sin pico el cartel queda flotando al
/// lado de nadie. El pico se queda en la vertical del marcador y es lo que
/// dice a quién señala.
class _PicoPopover extends StatelessWidget {
  const _PicoPopover({required this.haciaAbajo, required this.alineado});

  /// Hacia dónde apunta: abajo si el cartel está encima del pin.
  final bool haciaAbajo;

  /// De -1 (canto izquierdo del cartel) a 1 (canto derecho).
  final double alineado;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment(alineado, 0),
      child: CustomPaint(
        size: const Size(_kPicoAncho, _kPicoAlto),
        painter: _PintaPico(haciaAbajo),
      ),
    );
  }
}

class _PintaPico extends CustomPainter {
  const _PintaPico(this.haciaAbajo);

  final bool haciaAbajo;

  @override
  void paint(Canvas lienzo, Size s) {
    final camino = ui.Path();
    if (haciaAbajo) {
      camino
        ..moveTo(0, 0)
        ..lineTo(s.width, 0)
        ..lineTo(s.width / 2, s.height);
    } else {
      camino
        ..moveTo(0, s.height)
        ..lineTo(s.width, s.height)
        ..lineTo(s.width / 2, 0);
    }
    camino.close();
    // Del color de la tarjeta a la que le cuelga, o el pico se vería como un
    // triangulito blanco pegado a un cartel oscuro.
    lienzo.drawPath(camino, Paint()..color = _estilo.superficie);
  }

  @override
  bool shouldRepaint(_PintaPico otro) => otro.haciaAbajo != haciaAbajo;
}

/// Botón redondo sobre el mapa (zoom y volver a mi posición).
class _BotonMapa extends StatelessWidget {
  const _BotonMapa({required this.icono, required this.etiqueta, required this.onTap, this.destacado = false});

  final IconData icono;
  final String etiqueta;

  /// Qué hace tocarlo, o `null` si no se toca (tu propio punto, o el «menos»
  /// cuando ya no se puede alejar más). Sin gesto no se anuncia como botón ni
  /// se pinta encendido: prometer un toque que no hace nada es peor que no
  /// prometer ninguno.
  final VoidCallback? onTap;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    final apagado = onTap == null && !destacado;
    return Semantics(
      button: onTap != null,
      enabled: onTap != null,
      label: etiqueta,
      child: Tooltip(
        message: etiqueta,
        child: Material(
          color: destacado ? T.pink : _estilo.superficie,
          shape: const CircleBorder(),
          // Sin sombra cuando está apagado: un botón que no se puede pulsar
          // tampoco se levanta del mapa.
          elevation: apagado ? 0 : 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(
                icono,
                size: 20,
                color: destacado
                    ? T.white
                    : _estilo.tinta.withValues(alpha: apagado ? 0.28 : 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Leyenda del mapa: qué se puede tocar y qué no. Sin esto, la primera vez que
/// alguien toca un punto de fuera y no pasa nada, la app parece rota.
class LeyendaMapa extends StatelessWidget {
  const LeyendaMapa({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(Widget muestra, String texto) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            muestra,
            const SizedBox(width: 6),
            Flexible(child: Text(texto, style: T.caption.copyWith(fontSize: 11))),
          ],
        );

    return Wrap(
      spacing: T.s4,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        item(
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: T.pinkWash,
              shape: BoxShape.circle,
              border: Border.all(color: T.pink, width: 2),
            ),
          ),
          context.t.mapLegendNear,
        ),
        item(
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: T.gray400,
              shape: BoxShape.circle,
              border: Border.all(color: T.white, width: 2),
            ),
          ),
          context.t.mapLegendFar,
        ),
      ],
    );
  }
}
