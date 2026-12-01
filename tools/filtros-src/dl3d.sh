#!/bin/bash
# Baja candidatos 3D de Fluent Emoji (MIT) para inspeccion visual.
cd ~/moodi/tools/filtros-src || exit 1
mkdir -p f3d
B="https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/assets"
nombres=(
"Crown" "Sunglasses" "Glasses" "Goggles" "Red heart" "Sparkling heart" "Growing heart"
"Cherry blossom" "Sunflower" "Hibiscus" "Rose" "Blossom" "Tulip" "Rosette"
"Top hat" "Graduation cap" "Billed cap" "Woman s hat" "Crown" "Butterfly"
"Star" "Glowing star" "Sparkles" "Dog face" "Cat face" "Smiling face with horns"
"Disguised face" "Smiling face with halo" "Party popper" "Confetti ball" "Unicorn"
"Tongue" "Pig nose" "Fire" "Rainbow" "Balloon" "Ring" "Nazar amulet" "Bear"
"Face with cowboy hat" "Military helmet" "Rescue worker s helmet" "Angel" "Baby angel"
)
for n in "${nombres[@]}"; do
  slug=$(echo "$n" | tr 'A-Z' 'a-z' | sed 's/[^a-z0-9]\+/_/g; s/^_//; s/_$//')
  enc=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "$n")
  url="$B/$enc/3D/${slug}_3d.png"
  out="f3d/${slug}.png"
  code=$(curl -sS -o "$out" -w "%{http_code}" --max-time 25 "$url")
  if [ "$code" != "200" ]; then rm -f "$out"; echo "FALLA $n ($code)"; fi
done
ls f3d | wc -l
