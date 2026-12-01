#!/bin/bash
cd ~/moodi/tools/filtros-src || exit 1
rm -rf crops && mkdir -p crops
c() { # fichero  WxH+X+Y  nombre
  magick "f3d/$1" -crop "$2" +repage -trim +repage -resize 200x200 "crops/$3.png"
}
# cuernos del diablillo (256x256)
c smiling_face_with_horns.png 90x70+8+0    cuerno-i-a
c smiling_face_with_horns.png 90x62+8+0    cuerno-i-b
c smiling_face_with_horns.png 90x70+158+0  cuerno-d-a
c smiling_face_with_horns.png 256x62+0+0   cuernos-banda
# orejas de gato
c cat_face.png 90x78+6+0    oreja-gato-i-a
c cat_face.png 90x66+6+0    oreja-gato-i-b
c cat_face.png 256x70+0+0   orejas-gato-banda
c cat_face.png 256x82+0+0   orejas-gato-banda2
# orejas de perro
c dog_face.png 80x140+4+34   oreja-perro-i-a
c dog_face.png 70x120+6+40   oreja-perro-i-b
c dog_face.png 80x140+172+34 oreja-perro-d-a
# aureola
c smiling_face_with_halo.png 256x56+0+0  aureola-a
c smiling_face_with_halo.png 256x48+0+0  aureola-b
# bigote del disfraz
c disguised_face.png 140x50+58+150  bigote-a
c disguised_face.png 160x60+48+142  bigote-b
# hocico de perro
c dog_face.png 96x80+80+130 hocico-a
magick montage -background "#303040" -label "%t" -tile 6x -geometry 200x200+6+6 crops/*.png /tmp/crops.png
identify /tmp/crops.png
