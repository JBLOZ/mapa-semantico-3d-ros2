# Mapa semántico 3D sobre Oxford Spires

Robótica Inteligente · Práctica II · Opción 4 · Universidad de Alicante

Alexander Herasimovich · Alejandro Parra · Alejandro Martínez · Mauro Valls · Jordi Blasco

LiDAR + IMU → odometría (`rko_lio`) → nube 3D; 3 cámaras → segmentación 2D (SegFormer, YOLO11, SAM 2) → **mapa 3D etiquetado**.

![Mapa en RViz](memoria/figuras/ros_rviz_final.jpg)

Memoria: [memoria/memoria.pdf](memoria/memoria.pdf) · Guía paso a paso: [docs/GUIA.md](docs/GUIA.md)

## Requisitos

- Docker y la imagen del curso `robotica_inteligente_grado:latest`.
- Probado en Linux y en Windows 11 con WSL2 (Docker Desktop con integración WSL).
- GPU NVIDIA con `nvidia-container-toolkit` (recomendado). Sin GPU también funciona, más lento.
- Unos 45 GB libres la primera vez (datos).

## Reproducir con un comando

```bash
./run_docker.sh
```

Construye la imagen, descarga los datos si faltan, procesa 60 s de secuencia y deja el resultado en
`outputs/ros_run/` (`semantic_map.ply`, `summary.json`, `trajectory.txt`).

El script detecta la GPU: con GPU usa SegFormer-B2 y reproduce a velocidad real; sin GPU, SegFormer-B0 a 0,25×.
El modo híbrido con GPU se reproduce a 0,5× (con muchos objetos tarda hasta ~0,27 s por imagen). `RATE=...` lo cambia.

Tiempos medidos (60 s de secuencia):

| Equipo | Segmentación | Reproducción | Tiempo | Puntos etiquetados |
|---|---|---|---|---|
| Sin GPU | SegFormer-B0 | 0,25× | 245 s | 70 % |
| RTX 3070 | SegFormer-B2 | 1,0× | 70,8 s | 70,8 % |
| RTX 3070 | Híbrido | 1,0× | 73,8 s | 71,0 % |

| Comando | Qué hace |
|---|---|
| `./run_docker.sh` | Experimento completo ROS 2 |
| `DURATION=0 ./run_docker.sh` | Secuencia completa |
| `BACKEND=hybrid ./run_docker.sh` | SegFormer + YOLO11 + SAM 2 (pesos descargados la primera vez) |
| `./run_rviz.sh` | Igual, viendo RViz: en WSL2 abre la ventana en Windows (WSLg); si no, por VNC en `localhost:5900` (contraseña `ros`, o `VNC=1`) |
| `./eval_lio.sh` | Odometría en toda la secuencia y su error frente a la referencia |

`BACKEND` admite `segformer`, `yolo`, `yolo_sam`, `grounded_sam` e `hybrid`.

## Nodos

| Nodo | Entrada | Salida |
|---|---|---|
| `dataset_player` | ficheros del dataset | `/camN/image_raw`, `/imu/data`, `/lidar/raw` |
| `rko_lio_online_node` | IMU y LiDAR | `/rko_lio/odom`, `/rko_lio/frame` |
| `segmentation_node` | imágenes | `/camN/semantic`, `/camN/confidence`, `/camN/semantic_viz` |
| `semantic_mapper_node` | segmentación, odometría, scans | `/semantic_map`, `/semantic_overlay`, srv `~/save_map` |

Lanzamiento: `ros2 launch semantic_mapping_ros semantic_mapping.launch.py` (argumentos `rviz`, `rate`, `duration`,
`backend`, `model`, `lio`). Con `lio:=false` se usa la trayectoria de referencia en lugar de `rko_lio`.

## Procesado por lotes y notebook

Para la secuencia completa sin ROS (usa la trayectoria de referencia del dataset):

```bash
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
```

```bash
./run_local.sh
```

El notebook [notebooks/semantic_mapping.ipynb](notebooks/semantic_mapping.ipynb) explica cada paso con sus figuras.

## Resultados

| Medida | Valor |
|---|---|
| Error de odometría (ATE RMSE, 642 m) | 0,29 m |
| Puntos etiquetados directamente (ROS 2, 60 s) | 70 % |
| Prueba sintética de la geometría | 98,6 % |

No hay verdad terreno semántica, así que no se da mIoU. Limitaciones completas en la memoria.

## Test sin datos

```bash
.venv/bin/python tests/test_synthetic.py
```

Datos: [Oxford Spires Dataset](https://huggingface.co/datasets/ori-drs/oxford_spires_dataset), sujetos a su licencia.
