# Detecta la GPU y fija la configuración (lo cargan run_docker.sh, run_rviz.sh y eval_lio.sh).
# En WSL2 nvidia-smi está en /usr/lib/wsl/lib y no siempre en el PATH.
[ -d /usr/lib/wsl/lib ] && export PATH="$PATH:/usr/lib/wsl/lib"
if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then
  echo ">>> GPU NVIDIA detectada"
  export COMPOSE_FILE=docker-compose.yml:docker-compose.gpu.yml
  export TORCH_INDEX=${TORCH_INDEX:-https://download.pytorch.org/whl/cu126}
  MODEL=${MODEL:-nvidia/segformer-b2-finetuned-cityscapes-1024-1024}
  # SegFormer-B2 (~40 ms/imagen, 6 imágenes/s) va en tiempo real; el híbrido (hasta ~0,3 s/imagen con muchos objetos) a 0,5x.
  if [ "${BACKEND:-segformer}" = segformer ]; then RATE=${RATE:-1.0}; else RATE=${RATE:-0.5}; fi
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
# Crear outputs/ antes de montarlo: si lo crea Docker, queda como root y el contenedor no puede escribir.
mkdir -p outputs && chmod a+rwx outputs 2>/dev/null || true
