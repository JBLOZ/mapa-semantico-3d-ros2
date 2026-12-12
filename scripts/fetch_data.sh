#!/usr/bin/env bash
# Si faltan datos, los descarga desde dentro del contenedor (~16 GB de descarga, ~45 GB libres para descomprimir).
set -euo pipefail
cd "$(dirname "$0")/.."
S=data/sequences/2024-03-18-christ-church-02/raw
if [ -d "$S/cam0" ] && [ -d "$S/lidar-clouds" ] && [ -f "$S/imu.csv" ]; then exit 0; fi
mkdir -p data
# Se descarga como root (para escribir en ./data) con una caché temporal; /models (caché de modelos) se deja
# escribible para el usuario del contenedor, que es quien descarga los pesos de los modelos después.
docker compose run --rm --user root -e HF_HUB_DISABLE_XET=1 -e HF_HOME=/tmp/hf -v "$PWD/data:/dl" -v "$PWD/scripts:/scripts:ro" \
  semantic_mapping_ros bash -c "python3 /scripts/download_sequence.py --out /dl && chmod -R a+rwX /models /dl"
