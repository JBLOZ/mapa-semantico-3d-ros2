#!/usr/bin/env bash
# Igual que run_docker.sh pero viendo RViz en vivo. El mapa sigue publicado al terminar; Ctrl+C para salir.
#   - En Windows 11 + WSL2 (WSLg) la ventana de RViz se abre directamente en el escritorio de Windows.
#   - En el resto de casos (o con VNC=1) se abre en un Xvfb y se ve por VNC en localhost:5900, contraseña "ros".
set -euo pipefail
cd "$(dirname "$0")"
source scripts/env.sh
docker compose build
./scripts/fetch_data.sh
LAUNCH="source /opt/ws/install/setup.bash && ros2 launch semantic_mapping_ros semantic_mapping.launch.py rviz:=true exit_on_finish:=false $ROS_ARGS"
if [ -d /mnt/wslg/.X11-unix ] && [ "${VNC:-0}" != 1 ]; then
  echo ">>> WSLg detectado: la ventana de RViz se abrirá en el escritorio de Windows"
  docker compose run --rm -e DISPLAY=:0 -e WAYLAND_DISPLAY=wayland-0 -e XDG_RUNTIME_DIR=/mnt/wslg/runtime-dir \
    -v /mnt/wslg:/mnt/wslg -v /mnt/wslg/.X11-unix:/tmp/.X11-unix semantic_mapping_ros bash -c "$LAUNCH"
else
  echo ">>> Conecta un cliente VNC a localhost:5900 (p. ej. vncviewer localhost:5900), contraseña: ros"
  docker compose run --rm -p 127.0.0.1:5900:5900 semantic_mapping_ros bash -c "
    Xvfb :1 -screen 0 1600x900x24 >/dev/null 2>&1 &
    sleep 2
    x11vnc -display :1 -passwd ros -forever -shared -quiet >/dev/null 2>&1 &
    export DISPLAY=:1
    $LAUNCH"
fi
