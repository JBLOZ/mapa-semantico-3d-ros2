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

En Linux o en una terminal de WSL2 (no en PowerShell):

```bash
git clone https://github.com/JBLOZ/mapa-semantico-3d-ros2.git
cd mapa-semantico-3d-ros2
docker image inspect robotica_inteligente_grado:latest >/dev/null && echo "imagen del curso OK"
./run_docker.sh
```

Si la tercera línea falla, falta la imagen del curso (la de la Práctica I) y hay que cargarla antes.

`./run_docker.sh` construye la imagen, descarga los datos si faltan, procesa 60 s de secuencia y deja el resultado en
`outputs/ros_run/` (`semantic_map.ply`, `summary.json`, `trajectory.txt`).

El script detecta la GPU: con GPU usa SegFormer-B2 y reproduce a velocidad real; sin GPU, SegFormer-B0 a 0,25×.
El modo híbrido con GPU se reproduce a 0,5× (con muchos objetos tarda hasta ~0,27 s por imagen). `RATE=...` lo cambia.

Tiempos medidos (60 s de secuencia):

| Equipo | Segmentación | Reproducción | Tiempo | Puntos etiquetados |
|---|---|---|---|---|
| Sin GPU | SegFormer-B0 | 0,25× | 245 s | 70 % |
| RTX 3070 | SegFormer-B2 | 1,0× | 70,8 s | 70,8 % |
| RTX 3070 | Híbrido | 1,0× | 73,8 s | 71,0 % |
| RTX 3060 portátil | SegFormer-B2 | 1,0× | 106,8 s | 64,8 % |
| RTX 3060 portátil | Híbrido | 0,5× | 184,2 s | 64,2 % |

| Comando | Qué hace |
|---|---|
| `./run_docker.sh` | Experimento completo ROS 2 |
| `DURATION=0 ./run_docker.sh` | Secuencia completa |
| `BACKEND=hybrid ./run_docker.sh` | SegFormer + YOLO11 + SAM 2 (pesos descargados la primera vez) |
| `./run_rviz.sh` | Igual, viendo RViz: en WSL2 abre la ventana en Windows (WSLg); si no, por VNC en `localhost:5900` (contraseña `ros`, o `VNC=1`) |
| `./eval_lio.sh` | Odometría en toda la secuencia y su error frente a la referencia |

`BACKEND` admite `segformer`, `yolo`, `yolo_sam`, `grounded_sam` e `hybrid`.

## Demostración

La demostración en vivo y la defensa oral se hicieron en el laboratorio. Como registro, en [`videos/`](videos/) hay
dos grabaciones de `./run_rviz.sh` en una RTX 3060: `ros2_segformer.mp4` (modo por defecto) y `ros2_hibrido.mp4`
(`BACKEND=hybrid`).

## Nodos

| Nodo | Entrada | Salida |
|---|---|---|
| `dataset_player` | ficheros del dataset | `/camN/image_raw`, `/imu/data`, `/lidar/raw` |
| `rko_lio_online_node` | IMU y LiDAR | `/rko_lio/odom`, `/rko_lio/frame` |
| `segmentation_node` | imágenes | `/camN/semantic`, `/camN/confidence`, `/camN/semantic_viz` |
| `semantic_mapper_node` | segmentación, odometría, scans | `/semantic_map`, `/semantic_overlay`, srv `~/save_map` |

Lanzamiento: `ros2 launch semantic_mapping_ros semantic_mapping.launch.py` (argumentos `rviz`, `rate`, `duration`,
`backend`, `model`, `lio`). Con `lio:=false` se usa la trayectoria de referencia en lugar de `rko_lio`.

### Paso a paso, un nodo por terminal

`./scripts/terminal.sh` abre una terminal dentro del contenedor (la primera vez lo crea; las siguientes abren otra
terminal en el mismo, con las ventanas gráficas en el escritorio si hay WSLg o X11). El orden no importa: el
reproductor espera a que haya suscriptores.

```bash
source /opt/ws/install/setup.bash
CFG=$(ros2 pkg prefix semantic_mapping_ros)/share/semantic_mapping_ros/config
# T1
ros2 run semantic_mapping_ros dataset_player --ros-args --params-file $CFG/params.yaml -p lio:=true -p rate:=1.0 -p duration:=60.0
# T2
ros2 run rko_lio online_node --ros-args --params-file $CFG/rko_lio.yaml
# T3
ros2 run semantic_mapping_ros segmentation_node --ros-args --params-file $CFG/params.yaml -p backend:=segformer
# T4
ros2 run semantic_mapping_ros semantic_mapper_node --ros-args --params-file $CFG/params.yaml \
  -p odom_topic:=/rko_lio/odom -p cloud_topic:=/rko_lio/frame -p pose_frame:=lidar -p cloud_frame:=lidar \
  -p min_scan_period:=1.0 -p exit_on_finish:=false
# T5: visualización e inspección
rviz2 -d $CFG/semantic.rviz
ros2 run rqt_image_view rqt_image_view /cam0/semantic_viz
rqt_graph
ros2 topic hz /lidar/raw
ros2 run tf2_tools view_frames
ros2 service call /semantic_mapper_node/save_map std_srvs/srv/Trigger
```

### Un punto de principio a fin

`scripts/ejemplo_punto.py` sigue un punto LiDAR real por todo el proceso (sensor → mundo → cámara → píxel → clase →
vóxel) con el mismo código del sistema:

```bash
docker compose run --rm -v $PWD/scripts:/s:ro semantic_mapping_ros bash -c "cd /opt/oxford-mvp && python3 /s/ejemplo_punto.py --out /outputs/ejemplo"
```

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
| Tiempo para 60 s de secuencia (RTX 3070, SegFormer-B2) | 70,8 s (tiempo real) |
| Prueba sintética de la geometría | 98,6 % |

No hay verdad terreno semántica, así que no se da mIoU. Limitaciones completas en la memoria.

## Test sin datos

```bash
.venv/bin/python tests/test_synthetic.py
```

Datos: [Oxford Spires Dataset](https://huggingface.co/datasets/ori-drs/oxford_spires_dataset), sujetos a su licencia.
