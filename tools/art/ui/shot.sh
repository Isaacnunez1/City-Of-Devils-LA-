# shot.sh name width height : name.html -> ../serve/ui-name.png (see-through background)
mkdir -p "$(dirname "$0")/../serve"; D="$(cd "$(dirname "$0")" && pwd -W)"
"/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" --headless=new --disable-gpu --user-data-dir="$D/prof" --hide-scrollbars --default-background-color=00000000 --window-size=$2,$3 --screenshot="$D/../serve/ui-$1.png" "file:///$(echo "$D/$1.html" | sed 's/ /%20/g')" >/dev/null 2>&1
ls -la "$D/../serve/ui-$1.png"
