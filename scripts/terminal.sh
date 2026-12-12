#!/usr/bin/env bash
# Abre una terminal dentro del contenedor para lanzar los nodos a mano (uno por terminal).
# La primera llamada crea el contenedor "semantic_terminal"; las siguientes abren otra terminal en el mismo.
#   ./scripts/terminal.sh        (en tantas ventanas como nodos se quieran lanzar)
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh >/dev/null
NAME=semantic_terminal
if [ -n "$(docker ps -qf name=^${NAME}$)" ]; then
  exec docker exec -it "$NAME" bash
fi
docker compose build -q
./scripts/fetch_data.sh
DISPLAY_ARGS=()
if [ -d /mnt/wslg/.X11-unix ]; then        # Windows 11 + WSL2: ventanas en el escritorio de Windows
  DISPLAY_ARGS=(-e DISPLAY=:0 -e WAYLAND_DISPLAY=wayland-0 -e XDG_RUNTIME_DIR=/mnt/wslg/runtime-dir
                -v /mnt/wslg:/mnt/wslg -v /mnt/wslg/.X11-unix:/tmp/.X11-unix)
elif [ -n "${DISPLAY:-}" ] && [ -d /tmp/.X11-unix ]; then   # Linux con escritorio
  DISPLAY_ARGS=(-e DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix)
fi
exec docker compose run --rm --name "$NAME" "${DISPLAY_ARGS[@]}" semantic_mapping_ros bash
