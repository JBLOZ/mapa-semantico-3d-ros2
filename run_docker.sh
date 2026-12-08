#!/usr/bin/env bash
# UN comando para reproducir el experimento completo en Docker + ROS 2 (usa la GPU NVIDIA si existe).
#   ./run_docker.sh                       -> 60 s de secuencia, resultado en outputs/ros_run/
#   DURATION=0 ./run_docker.sh            -> secuencia completa
#   BACKEND=hybrid ./run_docker.sh        -> SegFormer + YOLO11 + SAM 2
set -euo pipefail
cd "$(dirname "$0")"
source scripts/env.sh
docker compose build
./scripts/fetch_data.sh
docker compose run --rm semantic_mapping_ros bash -lc \
  "source /opt/ws/install/setup.bash && ros2 launch semantic_mapping_ros semantic_mapping.launch.py $ROS_ARGS"
echo "Resultado: outputs/ros_run/semantic_map.ply  y  summary.json"
