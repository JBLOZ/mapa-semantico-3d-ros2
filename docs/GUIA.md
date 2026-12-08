# Guía paso a paso: cómo se ha hecho

## 1. Datos
Secuencia `2024-03-18-christ-church-02` de Oxford Spires: 3 cámaras fisheye, LiDAR con tiempo por punto, IMU y
trayectoria de referencia. `scripts/download_sequence.py` la descarga (lo llama `run_docker.sh` si falta).

## 2. Núcleo sin ROS (`semantic_mapping/`)
- `calib.py`: calibración y árbol de transformaciones entre frames.
- `segmenters.py`: SegFormer, YOLO11, SAM 2, Grounding DINO y el modo híbrido; usa la GPU si existe.
- `projection.py`: modelo fisheye y z-buffer para descartar puntos ocultos.
- `fusion.py`: vóxeles de 10 cm con votos ponderados y propagación a vecinos.
- `pipeline.py`: etiqueta un barrido completo (`ScanLabeler`). Lo usan los nodos, los scripts y el notebook.

## 3. Capa ROS 2 (`ros2_ws/src/semantic_mapping_ros`)
Reproductor, segmentación y mapa, con launch y parámetros YAML. `rko_lio` (de la imagen del curso) calcula la
odometría con IMU y LiDAR en bruto. Las conversiones numpy ↔ mensaje están en `ros_utils.py`.

## 4. Docker y GPU
`docker/Dockerfile.ros` parte de la imagen del curso y añade PyTorch (CUDA 12.6), `transformers` y `ultralytics`.
`scripts/env.sh` detecta la GPU NVIDIA: añade `docker-compose.gpu.yml` y elige modelo y velocidad.
`ROS_AUTOMATIC_DISCOVERY_RANGE=LOCALHOST` evita mezclar tópicos con otros equipos del laboratorio.

## 5. Sincronización
Con imágenes cada 0,5 s, subir la tolerancia imagen↔barrido de 0,05 a 0,26 s pasa de 23,5 % a 69,7 % de puntos
etiquetados (la pose compensa el desfase).

## 6. Evaluación
- Odometría: `./eval_lio.sh` (`scripts/eval_trajectory.py`).
- B0 frente a B2: `scripts/eval_segmentation.py` (acuerdo entre modelos, no acierto).
- YOLO + SAM 2: `scripts/compare_hybrid.py`.
- Geometría: `tests/test_synthetic.py`.

## 7. Memoria
```bash
cd memoria && latexmk -pdf memoria.tex
```

## Para la defensa
- **¿Por qué dos poses en la proyección?** El robot se mueve entre el barrido y la imagen.
- **¿Para qué el z-buffer?** LiDAR y cámara no ven desde el mismo punto.
- **¿Qué es la confianza de un vóxel?** La fracción de votos de la clase ganadora.
- **¿Qué hace la IMU?** Predice el movimiento y permite corregir la distorsión del barrido.
- **¿Qué falla?** Madera oscura como «vehículo», retratos como «persona»; el modelo está fuera de su dominio.
