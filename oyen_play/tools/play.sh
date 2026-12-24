#!/bin/zsh
# Plays a list of commands and tiles the shots: tools/play.sh <out.png> <cols> <width> 'key right:down' 'advance 30' shot ...
cd "${0:A:h}/.."; out=$1 cols=$2 w=$3; shift 3; d=$(mktemp -d); i=0; c="advance 2\n"
for s in $@; do if [[ $s == shot ]]; then c+="screenshot $d/$(printf %03d $i).png\n"; i=$((i+1)); else c+="$s\n"; fi; done
printf "${c}quit\n" | rive . --commands 2>&1 | grep -E '^err|missing|oyen.luau|rror:' | grep -v warning
ffmpeg -v error -y -i $d/%03d.png -vf "scale=$w:-1,tile=${cols}x$(( (i+cols-1)/cols )):padding=4:color=gray" -frames:v 1 $out
