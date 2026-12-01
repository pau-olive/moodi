# Moderación del texto libre

Un **mood propio** es un cartel público: es lo único que ve de ti la gente que
pasa a menos de 500 m, junto a tu cara y tu nombre. Lo escribe cualquiera, lo
lee cualquiera y nadie lo aprueba antes. Este documento cuenta qué lo filtra,
dónde se amplía y **hasta dónde llega**.

---

## 1 · Dónde está cada cosa

| Fichero | Qué es |
|---|---|
| `firebase/functions/moderacion-listas.json` | **Las listas.** El único sitio donde se tocan las palabras. Es un fichero de datos, no código. |
| `firebase/functions/moderacion.js` | El motor **y los dos disparadores**. Es quien MANDA. |
| `firebase/functions/denuncias.js` | La denuncia: `onDenunciaCreada` y `reclamarMood`. |
| `firebase/functions/index.js` | Unas líneas: engancha los disparadores y las dos callables. |
| `tools/genera-moderacion.mjs` | Copia el JSON a la app. |
| `app/lib/core/moderacion_listas.dart` | **Generado.** No se edita a mano. |
| `app/lib/core/moderacion.dart` | El mismo motor, en la app, para avisar mientras se escribe. |
| `app/lib/core/moderacion_textos.dart` | Lo que se le dice al usuario, en los cinco idiomas. |
| `app/test/moderacion_test.dart` | Lo que sí se bloquea y —más largo— lo que **no**. |
| `qa/moderacion-servidor.mjs` | La prueba de que el servidor retira aunque el cliente lo mande a mano. |
| `qa/moderacion-denuncias.mjs` | La prueba de la denuncia **y de que no sirve como arma**. |
| `qa/moderacion-catalogo.mjs` | La prueba de lo que cambia con el catálogo público. |
| `firebase/revisar-moods-existentes.js` | Repaso de lo que ya estaba escrito. En seco por defecto. |

## 2 · Cómo se amplía (sin tocar código)

1. Editar `firebase/functions/moderacion-listas.json`.
2. `node tools/genera-moderacion.mjs`
3. `~/moodi/publicar.sh`

Si te saltas el paso 2, `app/test/moderacion_test.dart` falla y te lo dice: la
pantalla dejaría escribir algo que el servidor va a retirar después, que es la
peor de las experiencias posibles.

**Los idiomas del JSON son sólo una etiqueta para ordenar.** La comprobación no
mira el idioma de nadie: un mood en castellano con un insulto en inglés se
bloquea igual, porque lo lee cualquiera que pase.

## 3 · Los niveles

| Nivel | Qué pasa | Qué hay dentro |
|---|---|---|
| `limpio` | se publica | — |
| `dudoso` | **se publica** y queda apuntado | `concha`, `coger`, `culo`, `damn`: insulto en un país y palabra normal en otro. Bloquearlas es bloquear a media Hispanoamérica por hablar su idioma. Se apuntan para poder decidir con datos. |
| `sospechoso` | no se publica **y se registra** | un DISFRAZ: dentro de una misma palabra se mezcla el alfabeto latino con otro que sabe imitarlo. No sabemos qué ponía, y por eso mismo no puede quedar sin rastro. |
| `bloqueo` | no se publica, **no se guarda el texto** | tacos e insultos |
| `grave` | no se publica **y se registra** en `moderacion/` | odio (racista, homófobo), amenazas, contenido sexual referido a menores |

Un taco bloqueado no le dice nada a nadie, y guardar el texto de todo el que
suelta un taco es acabar con una base de datos de tacos. Lo `grave` sí se
guarda: alguien tiene que poder mirarlo.

`moderacion/` no tiene regla en `firestore.rules`, así que **ningún cliente la
lee ni la escribe**. Sólo el servidor.

## 4 · El servidor es quien decide

La pantalla avisa mientras escribes porque es lo único que da una buena
experiencia. **Eso no es el filtro.** Un `curl` con el token de sesión que la
app guarda en el navegador escribe en `users/{uid}.moodPropio` sin pasar por
ninguna pantalla, y las reglas de Firestore lo aceptan: sólo miran tipos y
longitudes.

Quien decide es el disparador `onMoodPropioModerado`, que retira el mood
(borra `moodPropio` y sella `moodRetiradoAt` / `moodRetiradoNivel`). No se toca
`currentMood`: sin mood vigente no ves a nadie ni te ve nadie, así que quitar el
mood entero por un taco sería echar a alguien de la app. Se le quita el cartel,
no la puerta.

`onMiMoodModerado` hace lo propio con el cajón privado `users/{uid}/misMoods`:
no por pudor —ahí no lo ve nadie— sino porque de ese cajón se sacan los moods
para ponérselos. Y `onDestacadoModerado`, con el rótulo de una historia
destacada.

### Qué se hace con cada campo cuando salta

No es lo mismo, y es la decisión de diseño que más importa:

| Campo | Qué se hace | Por qué |
|---|---|---|
| `moodPropio` | se **borra** | Es un cartel. Sin él la persona sigue siendo ella. **No se toca `currentMood`**: sin mood vigente no ves a nadie ni te ve nadie, así que quitarlo entero sería echar a alguien de la app por un taco. Se le quita el cartel, no la puerta. |
| `name` | se **vacía** | Y eso hace una cosa más: `AppUser.isComplete` exige `name.isNotEmpty`, y `main.dart` manda a `CreateProfileScreen` a quien no lo cumple. Vaciar el nombre **le pide uno nuevo por un camino que ya existía**, sin pantallas nuevas. |
| `bio` | se **vacía** | Es opcional: no hay nada que pedirle. |
| `destacados.nombre` | se **vacía** | El destacado NO se borra: las historias de dentro no han hecho nada, y borrarlas por el rótulo sería castigar el contenido por la etiqueta. |
| `misMoods/{id}` | se **borra** | Es una copia guardada, no hay nada que conservar. |

**Lo que no se hace, y se pensó:** ponerle un nombre nosotros («Usuario4821»,
o su arroba). Es peor por dos motivos. Uno, no se entera de nada: se encuentra
otro nombre puesto y no sabe por qué. Y dos, la arroba también la eligió esa
persona, así que puede ser el mismo insulto con otra ropa.

El precio, dicho claro: **el nombre en blanco sale en Cerca** los segundos que
tarde en volver a entrar. Un hueco es mejor que un insulto, y es lo que cuesta
no inventarle una identidad a nadie.

### La puerta buena: `ponerMoodPropio`

El disparador actúa DESPUÉS de escribir. La callable `ponerMoodPropio`
comprueba ANTES, así que el mood prohibido no llega a existir. `repo.dart` ya
va por ahí.

Y **repite lo que comprueba la regla** (tipo, tope de 24, familia entre las
seis, `comp` de enteros): en cuanto la regla prohíba el camino directo, esta
función pasa a ser el único sitio donde eso se mira. Una callable que da por
hecho lo que comprobaba la regla que acaba de sustituir es un agujero con dos
dueños y ninguno mirando.

## 5 · Cómo esquiva los trucos

Antes de comparar, el texto se **normaliza**: minúsculas, tildes, `0`→`o`,
`1`→`i`, `3`→`e`, `4`→`a`, `5`→`s`, `7`→`t`, `@`→`a`, `$`→`s`, letras estiradas
y signos metidos en medio. Y se comparan además **tramos de palabras seguidas
pegadas**, que es lo que caza `p u t a`, `p.u.t.a`, `mier da` y
`te voy a matar`.

**Se compara por PALABRA ENTERA, nunca por subcadena.** Es la diferencia entre
un filtro y un filtro tonto: por subcadena caerían `disputa`, `reputación`,
`computadora`, `análisis`, `titular`, `especialista`, `class`, `bass`,
`therapist` y `Scunthorpe`.

### Y los disfraces de Unicode

Una auditoría atacó el filtro el 21-ago-2026 y encontró que se colaban términos
de nivel **`grave`** cambiando **una sola letra**:

| se escribía | se leía | quedaba en |
|---|---|---|
| `mаricon` (la `a` es cirílica, U+0430) | idéntico | `mricon` → **limpio** |
| `ｍａｒｉｃｏｎ` (ancho completo) | idéntico | *(vacío)* → **limpio** |
| `𝐦𝐚𝐫𝐢𝐜𝐨𝐧` (matemático negrita) | idéntico | *(vacío)* → **limpio** |
| `ᴘᴜᴛᴀ` (versalitas) | idéntico | *(vacío)* → **limpio** |

La causa era una línea: lo que no era `a-z` ni una tilde **se descartaba en
silencio**. El homoglifo no se traducía, *desaparecía*, y con él la palabra. Y
lo peor: al quedar «limpio» tampoco se registraba, así que no dejaba ni rastro
que revisar — justo lo contrario de lo que el nivel `grave` promete.

Se cierra con tres capas, y hacen falta las tres:

1. **Deshacer la decoración** — ancho completo, matemáticas, círculos,
   versalitas y letras voladas. Son letras latinas con otro dibujo. Y se hace
   sobre el texto **entero, antes de trocearlo en palabras**: para Unicode, `ⓟ`
   no es una letra sino un símbolo, así que el troceador la tomaba por un
   separador y la palabra desaparecía antes de que nadie la mirara.
2. **Traducir los confundibles** — una tabla de ~100 letras cirílicas, griegas,
   versalitas y voladas. Está en `moderacion.js` y en `moderacion.dart`, y se
   amplía añadiendo una línea.
3. **La red de lo que no está enumerado** — si dentro de **una misma palabra**
   se mezcla el alfabeto latino con otro que sabe imitarlo, eso no lo hace
   ningún idioma: es alguien escondiéndose. Sale nivel `sospechoso`, que no se
   publica y **sí se registra**. Da igual el alfabeto que se invente el
   atacante: no hace falta haberlo enumerado.

**Lo que no se hace, y era lo primero que se pensó: `normalize('NFKD')`.** NFKD
descompone las tildes, así que `coño` se convierte en `con` + una tilde suelta,
la tilde se descarta y queda `cono` — se lleva por delante justo la pieza que
salva a `cono` de bloquearse. Se usa **NFKC**, que hace la misma limpieza de
ancho completo y matemáticas pero deja la `ñ` de una pieza. Dart no tiene NFKC,
así que la app se apaña con la tabla; la diferencia deja al servidor **igual o
más estricto** que la pantalla, que es la única dirección segura.

**Y la otra mitad, que importa igual:** escribir en otro alfabeto **no** es un
disfraz. `привет`, `γεια σου`, `مرحبا`, `日本語`, `iPhone買った` y `안녕 hola`
se publican. Marcar como sospechosa la palabra entera en otro alfabeto se probó
y se descartó: bloqueaba a cualquiera que escribiese en ruso o en griego. Y las
escrituras que **no pueden imitar** al latino —CJK, kana, hangul, árabe, hebreo,
índicas— están en una lista negra explícita para que mezclarlas con letras
latinas nunca levante sospecha.

Dos detalles que parecen menores y no lo son:

* **Las tildes se comparan dos veces.** Con ellas puestas (ahí `coño` es `coño`
  y no se parece a nada normal) y sin ellas (para cazar `pütá`). En la segunda
  vuelta manda la lista `seguras`, que es donde `cono` se salva.
* **Las letras estiradas se admiten, pero no al revés.** `puta` ⊂ `putaaaa`,
  `ass` ⊂ `assss`, pero `ass` ⊄ `as`. Si en vez de esto se colapsaran las letras
  repetidas, `as` —palabra normal en castellano y en inglés— quedaría bloqueada
  para siempre.

## 6 · Qué NO cubre (los límites, sin adornos)

Una lista de palabras es una lista de palabras. Esto se salta:

* **Escribiendo mal a propósito.** `putta`, `pvta`, `puuta` con una letra
  cambiada, `p_u_t_a` con separadores raros que no están contemplados.
  Cada variante que se añade a la lista tapa una y deja veinte.
* **Con palabras que no están en la lista.** Insultos nuevos, jerga local,
  cualquier idioma que no sea uno de los cinco.
* **Sin ninguna palabrota.** «Ya sabes lo que le hiciste a mi hermana» no lleva
  ni un taco y puede ser lo peor que le pase a alguien ese día. Contra eso una
  lista no puede nada: hace falta que alguien pueda **denunciar** (ver abajo).
* **Una palabra ENTERA en otro alfabeto** puede colarse si se lee como latina
  y su traducción no coincide con ningún término. `марикон` traduce a `mapukoh`
  y no cae. Es el precio de no bloquear a quien escribe en ruso, y se asume.
* **En las cifras.** «14 años» no se detecta como edad: los números se
  normalizan a letras antes de comparar.
* **De más, a veces.** `de puta madre` es una expresión positiva en castellano y
  se bloquea, porque lleva la palabra. Es una decisión consciente: distinguirlo
  pide entender la frase, no mirarla.
* **Sólo cubre el mood propio** (`users.moodPropio`) y el cajón `misMoods`. **No
  cubre** el nombre visible, la biografía, los nombres de las historias
  destacadas ni el texto sobre las fotos. Ver el punto 7.

**Y una clase de fallo que ya mordió, para que no se repita: fallar ABIERTO.**
El 21-ago la función que calcula el umbral de denuncias devolvía un número en el
camino de fallo y un objeto en el bueno; quien la llamaba desestructuraba
`{ minimo }`, sacaba `undefined`, y **toda comparación con `undefined` es
`false`** — o sea que `1 < undefined` no cortaba y **una sola denuncia retiraba
el mood**. Y el camino de fallo estaba abierto de verdad: la consulta lleva
`.catch` y el emulador saturado devolvía `DEADLINE_EXCEEDED`.

Se arregló, y con él la puerta de `moodsRetirados` en `ponerMoodPropio`, que
tenía exactamente el mismo vicio (si la lectura fallaba, un texto retirado
volvía a publicarse). **La regla, escrita para la próxima vez: cuando no se
puede comprobar algo, se dice que no.** Una función devuelve una sola forma, y
quien la llama comprueba que es un número antes de comparar — una comparación
con `undefined` no falla, miente.

Lo que sí falla abierto **a propósito** es el freno de creación de moods
(`dentroDelRitmo`): si el contador se rompe, se deja poner el mood. Es una
decisión de producto —un freno roto no puede dejar a nadie sin mood— y no abre
nada, porque el filtro de palabras sigue delante.

Y una ventana temporal: el disparador retira el mood **después** de escribirlo,
así que un mood prohibido existe en la base de datos durante ~1 segundo.
Cerrarla del todo pide prohibir en `firestore.rules` que el cliente escriba
`moodPropio` y hacerlo pasar por una callable, como se hizo con la arroba.

## 7 · Qué campos están cubiertos

| Campo | Estado |
|---|---|
| `users.moodPropio` | **cubierto** (callable + disparador) |
| `users/{uid}/misMoods` | **cubierto** |
| `users.name` | **cubierto** |
| `users.bio` | **cubierto** |
| `destacados.nombre` | **cubierto** |
| Texto sobre las fotos | **NO**. Es una imagen: el filtro de texto no la ve. Sólo lo caza una denuncia. |
| Mensajes de chat | **NO, a propósito.** Un mensaje privado no es un cartel público, y filtrarlo es otra conversación —con otras consecuencias legales— que nadie ha pedido. |
| `users.arroba` | **NO.** Tiene su propio filtro (`arrobas.js`), pero es de nombres reservados, no de palabrotas. Se arregla llamando a `revisa()` en `reservarArroba`; son dos líneas en un fichero de otro. |

## 8 · Denunciar

Ninguna lista atrapa todo: **lo peor que se puede escribir no lleva ni un taco**
(«ya sabes lo que le hiciste a mi hermana» pasa limpio por cualquier filtro).
Por eso hay denuncia, y **está hecha** (`firebase/functions/denuncias.js`).

No hay colección nueva: se reaprovecha `reports`, que ya existía con
`create`-sólo, y se atiende un `context` nuevo, `'mood'`.

* **El texto denunciado lo pone el SERVIDOR**, leyendo el mood puesto en ese
  momento. Dos motivos: un mood caduca a las 8 h (cuando alguien mire la
  denuncia el texto ya no estaría), y si lo mandara el cliente, tres cuentas
  podrían ponerse de acuerdo en un texto inventado.
* **Denunciantes DISTINTOS, sobre el MISMO texto, en 24 h.** Distintos y no
  denuncias: si contáramos pulsaciones, una sola persona ofendida retiraría el
  mood de quien quisiera. Y sobre el mismo texto: tres personas molestas con
  tres moods distintos de la misma persona no suman — eso no es un mood que
  sobra, es alguien que cae mal.
* **Cuántos hacen falta no es un número: es una cuenta.** Tres personas en una
  calle son un grupito que se ha encontrado el mismo mood; tres en un catálogo
  abierto, donde el texto lo lleva media app, se juntan en un minuto. El umbral
  se ata a **cuánta gente usa ese texto**, que se sabe solo, y sube con él sin
  que nadie tenga que acordarse de nada:

  | lo llevan | hacen falta |
  |---|---|
  | nadie más | 3 |
  | 9 | 3 |
  | 25 | 5 |
  | 100 | 10 |
  | 400 | 20 |

  Es `√autores`, con suelo en 3 y **tope en 25**. La raíz es la misma cuenta que
  usa `catalogo.js` para decidir cuándo un recuento significa algo. Crece
  despacio a propósito: en proporción, un mood muy usado sería **irretirable**,
  que es el fallo contrario y peor. Y por eso hay tope.

  Se cuentan **personas distintas**, no usos: contar usos invitaría a inflar el
  umbral a propósito para volverse inmune. La ventana es la misma que la del
  catálogo (90 días): el umbral sube con quien lo lleva puesto ahora, no con
  quien se lo puso hace un año.

  Queda escrito en el apunte con qué umbral se retiró y cuánta gente lo llevaba
  — sin eso, un apunte de dentro de un año no se puede juzgar.

### Esto también es un arma. Qué se hace al respecto

Si tres personas pueden retirar el mood de una cuarta, tres amigos pueden
ponerse de acuerdo. No se puede impedir; se puede hacer que **no valga la pena**
y que **no quede impune**:

1. **El castigo es mínimo y reversible.** Se retira el cartel y nada más: no se
   bloquea la cuenta, no se prohíbe poner otro, no se acumula en ningún
   expediente. Se puede poner otro mood en cinco segundos. Un arma que sirve
   para molestar cinco segundos casi no es un arma.
2. **Los tres nombres quedan escritos** en `moderacion/{id}.denunciantes`, con
   su hora. La encerrona queda documentada, y es lo que se mira al reclamar.
3. **La persona se entera de qué le ha pasado.** Se le guarda el mood entero
   (`moodRetiradoMood`) y se sella `moodRetiradoNivel: 'denuncia'`, distinto de
   que se lo haya quitado el filtro. Sin eso no sabría ni de qué se le acusa,
   que es la parte más injusta de que te retiren algo.
4. **Sólo reclama aquel de quien se denunció.** No es una formalidad: es un
   agujero que abre el propio barrido del catálogo. Al retirar un texto se le
   quita a las N fichas que lo llevaban, y a todas les queda el mismo sello; sin
   esta comprobación, **cualquiera de esas N** podría reclamar, borrar
   `moodsRetirados/{clave}` y devolverle el texto a todo el mundo — deshacer con
   una cuenta cualquiera lo que costó tres denuncias. Quien reclama es quien
   tiene un apunte de denuncia a su nombre.
5. **Reclamar tiene efecto de verdad** (`reclamarMood`): si el texto está limpio
   para el filtro, se le devuelve el mood **y ese texto queda inmune a denuncias
   7 días**. O sea que la encerrona se monta una vez y luego ya no. Si el texto
   NO está limpio, no se devuelve nada: lo humano se discute, lo automático no.
   En los dos casos el apunte queda marcado `reclamada: true` para que lo mire
   un humano, que sigue teniendo la última palabra.

   **Y la reapertura es sólo para quien reclama.** Al principio reclamar borraba
   `moodsRetirados/{clave}`, o sea que **una sola persona** reabría el texto para
   toda la app — retirar cuesta N denuncias de N personas distintas y deshacerlo
   costaba un toque. No se sostiene ni siendo la agraviada. Ahora el texto sigue
   cerrado para los demás y la inmunidad es además **la llave de la puerta**:
   `ponerMoodPropio` deja pasar a quien la tenga para ese texto. Reabrirlo del
   todo lo decide una persona, mirando los apuntes `reclamada: true`.
6. **La inmunidad vive en `moderacionInmunidad/{uid}`, no en la ficha.** La
   regla de `users` no enumera los campos que se pueden escribir, así que un
   cliente hecho a mano puede meterse campos nuevos en su propia ficha: si la
   inmunidad viviera ahí, cualquiera se declararía inmune para siempre con dos
   líneas. Esa colección no tiene regla, así que sólo la escribe el servidor.

Lo que **falta**: el botón. `repo.denunciarMood(uid)` y `repo.reclamarMood()`
están hechos; hay que colgarlos de la fila de Cerca / la ficha y del aviso de
mood retirado. Los textos de los cinco idiomas ya están en
`moderacion_textos.dart`.

## 9 · El cambio de `firestore.rules` — APLICADO

**Hecho el 21-ago-2026** por el agente de seguridad, y atacado antes de darlo
por bueno: crear ficha con mood → **403**; escribirlo a pelo en la ficha →
**403**; con insulto disfrazado → **403**; la callable con texto limpio →
**200**; y la callable con el insulto disfrazado → **400**, porque repite el
filtro. **La ventana de ~1 s está cerrada**: un mood prohibido ya no llega a
existir.

Queda escrito aquí lo que se aplicó. En `match /users/{u}`, dentro de
`allow update`, en lugar del bloque que comprobaba el tipo y la longitud de
`moodPropio`:

```
        // El mood propio NO lo escribe el cliente: lo pone la callable
        // `ponerMoodPropio` (firebase/functions/moderacion.js), que filtra las
        // palabras ANTES de escribir. Es texto libre que leen desconocidos a
        // 500 m, y la regla no puede mirarlo: no sabe quitar tildes, deshacer
        // `p0rn0` ni recorrer una lista. Aquí sólo se exige que no cambie.
        && request.resource.data.get('moodPropio', null) == resource.data.get('moodPropio', null)
```

Y en el `allow create` de la ficha, junto a los `!('arroba' in …)` que ya están,
por el mismo motivo:

```
        && !('moodPropio' in request.resource.data)
```

El orden fue el correcto —**primero el cliente, después la regla**—: se
comprobó que `repo.dart` ya iba por la callable antes de cerrar la puerta, así
que no rompió nada.

## 10 · El catálogo público de moods

Los moods que se inventa la gente ya no se ven sólo a 500 m: entran en un
catálogo común (`docs/catalogo-moods.md`). Eso convierte este filtro en lo que
separa un catálogo compartido de un vertedero. Cómo encaja:

1. **El punto de entrada está cubierto.** Todo mood propio pasa por
   `ponerMoodPropio`, que filtra ANTES de escribir; el registro del que sale el
   recuento (`moodsPropios`) se escribe después, así que **al catálogo sólo
   llega lo que pasó el filtro**. No hay un segundo camino.

2. **Y la retirada alcanza a las N fichas.** Retirar el mood de quien lo
   escribió no es retirarlo: el mismo texto puede estar puesto en otras fichas
   que lo eligieron del catálogo. Los dos caminos de retirada —el filtro
   (`onMoodPropioModerado`) y las tres denuncias (`onDenunciaCreada`)— escriben
   `moodsRetirados/{clave}`, y su disparador barre por consulta a quien lo
   lleve puesto y cierra la puerta de entrada.

   Para el filtro esto hace falta por un caso muy concreto: **cuando se amplía
   la lista de palabras**. El término nuevo bloquea a quien lo escriba a partir
   de ahora, y sin esta línea los que ya lo llevaban puesto se lo quedaban.

3. **La reclamación deshace la retirada ENTERA.** `reclamarMood` borra también
   la entrada de `moodsRetirados`: si no, se le devolvería un mood que el
   servidor le vuelve a quitar al segundo siguiente.

4. **Lo `dudoso` se publica pero NO se promociona.** El filtro deja pasar
   `concha`, `coger`, `culo` o `pija` porque son un insulto en un país y una
   palabra corriente en otro, y bloquearlas es censurar a media Hispanoamérica
   por hablar su idioma. Esa decisión no se toca. Pero a 500 m quien lo lee está
   donde quien lo escribe y comparte su idioma, y en una lista que ve todo el
   mundo no: ponerlas **en el escaparate** es la app recomendándoselas a alguien
   que las lee de otra manera. Una cosa es dejar que exista y otra es empujarla.

   Cada candidato lleva `promocionable`, **y además la lista segura se sirve
   hecha**: `catalogo/{familia}.escaparate` viene ya sin los no promocionables.
   Quien quiera lo de por defecto lee `escaparate` y no puede equivocarse; quien
   busca o adopta un mood concreto lee `candidatos` a propósito.

   Eso último no es adorno. `promocionable` a secas es un contrato, y los
   contratos se pudren: no fallan, no avisan, y el día que alguien monte «los
   moods de hoy» leyendo `candidatos` sin filtrar, una palabra sensible sale
   recomendada y nadie se entera. **Un contrato que hay que recordar es una
   promesa; una estructura donde lo inseguro no está a mano es una garantía.**
   Cuando exista `catalogoPublicado`, lo mismo llevado al final: a los no
   promocionables **no se les escribe documento**.

   Al documento va **sólo el booleano, nunca el nivel**: `catalogo/{familia}` lo
   lee cualquier cliente, y publicar «esta frase es dudosa» sería repartir la
   lista de palabras, o sea el manual de evasión.

5. **Y el recuento repasa lo que YA está dentro.** Las listas se amplían — es su
   naturaleza — y un texto que entró limpio hace dos meses puede no serlo hoy.
   `ponerMoodPropio` sólo mira lo que entra; la pasada diaria vuelve a filtrar
   los candidatos y **cae** lo que hoy ya no pasaría. Es lo único que evita que
   el catálogo se quede con lo que se coló antes de que la lista lo cubriera.

6. **Y el umbral de las denuncias sube solo con el tráfico.** Era el otro aviso
   de esta sección: tres denunciantes en una calle son un grupito, en un
   catálogo abierto se juntan en un minuto. Ya no hay número fijo que nadie
   tenga que acordarse de subir — sale de cuánta gente usa ese texto. La cuenta
   y la tabla están en §8.

Lo que **queda pendiente** con el catálogo delante:

* **El techo del filtro se nota más** (§6): una lista de palabras que en un
  barrio aguanta, en un catálogo abierto la prueba todo el mundo a la vez. Eso
  pide un repaso humano de lo que entra, aunque sea en diferido;
  `moderacion/` ya guarda lo que hay que mirar.
