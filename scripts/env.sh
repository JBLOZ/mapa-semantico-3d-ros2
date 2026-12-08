# Detecta la GPU y fija la configuración (lo cargan run_docker.sh, run_rviz.sh y eval_lio.sh).
if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then
  echo ">>> GPU NVIDIA detectada"
  export COMPOSE_FILE=docker-compose.yml:docker-compose.gpu.yml
  export TORCH_INDEX=${TORCH_INDEX:-https://download.pytorch.org/whl/cu126}
  MODEL=${MODEL:-nvidia/segformer-b2-finetuned-cityscapes-1024-1024}
  RATE=${RATE:-1.0}
else
  echo ">>> Sin GPU NVIDIA: se usa CPU con un modelo más ligero y reproducción más lenta"
  export COMPOSE_FILE=docker-compose.yml
  export TORCH_INDEX=${TORCH_INDEX:-https://download.pytorch.org/whl/cpu}
  MODEL=${MODEL:-nvidia/segformer-b0-finetuned-cityscapes-1024-1024}
  RATE=${RATE:-0.25}
fi
BACKEND=${BACKEND:-segformer}
DURATION=${DURATION:-60.0}
ROS_ARGS="rate:=$RATE duration:=$DURATION backend:=$BACKEND model:=$MODEL"
