"""Sigue un punto LiDAR de principio a fin: coordenadas -> mundo -> cámara -> píxel -> clase -> vóxel.

Usa el mismo código que el sistema (semantic_mapping/) sobre un barrido real de la secuencia.
  python3 scripts/ejemplo_punto.py --data /data/sequences/2024-03-18-christ-church-02 --out /outputs/ejemplo
Escribe por pantalla cada paso y guarda una imagen con el píxel marcado.
"""
import argparse
from pathlib import Path

import cv2
import numpy as np

from semantic_mapping.calib import inv_T, load_config
from semantic_mapping.fusion import keys_to_centers, voxel_keys
from semantic_mapping.io_utils import IMAGE_EXTS, Trajectory, list_stamped, nearest, read_pcd_xyz, transform
from semantic_mapping.labels import NAMES, colorize
from semantic_mapping.pipeline import ScanLabeler
from semantic_mapping.projection import visible_projection
from semantic_mapping.segmenters import build_segmenter


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", default="/data/sequences/2024-03-18-christ-church-02")
    ap.add_argument("--config", default="configs/oxford_spires.yaml")
    ap.add_argument("--scan", type=int, default=300, help="índice del barrido")
    ap.add_argument("--out", default="outputs/ejemplo")
    args = ap.parse_args()
    np.set_printoptions(precision=3, suppress=True)

    cfg = load_config(args.config)
    lab = ScanLabeler(cfg)                      # poses y nubes del dataset en el frame "base"
    cam = lab.sensor.cameras[0]                 # cámara frontal
    traj = Trajectory(f"{args.data}/processed/trajectory/gt-tum.txt")
    cs, cf = list_stamped(f"{args.data}/processed/vilens-slam/undist-clouds", (".pcd",))
    t = cs[args.scan]
    pts_b = read_pcd_xyz(cf[args.scan])
    T_W_B = traj.pose(t)
    pts_w = transform(T_W_B, pts_b)

    ts, fs = list_stamped(Path(args.data) / "raw" / cam.folder, IMAGE_EXTS)
    k, dt = nearest(ts, t)
    bgr = cv2.imread(str(fs[k]))
    seg = build_segmenter("segformer", model="nvidia/segformer-b2-finetuned-cityscapes-1024-1024")
    lab_img, conf_img = seg(cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB))

    # Proyección de todo el barrido con la pose del instante de la imagen
    T_C_W = lab.T_cam_P[cam.label] @ inv_T(traj.pose(ts[k]))
    pts_c = transform(T_C_W, pts_w)
    idx, u, v, d = visible_projection(pts_c, cam, lab.pp)
    # Elegimos un punto de fachada a media distancia, cerca del centro de la imagen
    r = 25   # que todo su entorno en la imagen sea fachada, para que el ejemplo no sea ambiguo
    cand = [c for c in np.nonzero((lab_img[v, u] == 1) & (d > 6) & (d < 20) & (v < cam.height * 0.45))[0]
            if (lab_img[v[c] - r:v[c] + r, u[c] - r:u[c] + r] == 1).all()]
    cand = np.array(cand)
    j = cand[np.argmin(np.hypot(u[cand] - cam.width / 2, v[cand] - cam.height * 0.35))]
    i = idx[j]

    w = conf_img[v[j], u[j]] / (1 + d[j] / 10)
    key = voxel_keys(pts_w[i:i + 1], cfg["fusion"]["voxel_size"])
    ijk = np.floor(pts_w[i] / cfg["fusion"]["voxel_size"]).astype(int)
    print(f"Barrido {args.scan}: t = {t:.3f} s, {len(pts_b)} puntos")
    print(f"1. Punto en el frame base (m):            {pts_b[i]}")
    print(f"2. Pose del robot (traslación, m):        {T_W_B[:3, 3]}")
    print(f"   Punto en el mundo (m):                 {pts_w[i]}")
    print(f"3. Imagen de cam_front más cercana:       desfase {1000 * dt:.1f} ms")
    print(f"   Punto en el frame de la cámara (m):    {pts_c[i]}  (z hacia delante)")
    ang = np.degrees(np.arccos(pts_c[i, 2] / d[j]))
    print(f"   Distancia {d[j]:.2f} m, ángulo con el eje óptico {ang:.1f}° (FOV/2 = {cam.fov_deg / 2:.0f}°)")
    print(f"4. Píxel (modelo fisheye):                u = {u[j]}, v = {v[j]}  (imagen {cam.width}x{cam.height})")
    print(f"   Visible: no ocluido según el z-buffer ({len(idx)} de {len(pts_b)} puntos del barrido son visibles)")
    print(f"5. Clase en ese píxel: {NAMES[lab_img[v[j], u[j]]]}, confianza {conf_img[v[j], u[j]]:.3f}")
    print(f"   Peso del voto = confianza / (1 + d/10) = {w:.3f}")
    print(f"6. Vóxel de {cfg['fusion']['voxel_size']} m: índices {ijk}, clave {int(key[0])}, "
          f"centro {keys_to_centers(key, cfg['fusion']['voxel_size'])[0]}")

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    viz = cv2.addWeighted(bgr, 0.5, colorize(lab_img)[..., ::-1], 0.5, 0)
    for img in (bgr, viz):
        cv2.circle(img, (int(u[j]), int(v[j])), 18, (0, 255, 255), 4)
        cv2.circle(img, (int(u[j]), int(v[j])), 4, (0, 255, 255), -1)
    cv2.imwrite(str(out / "ejemplo_punto.jpg"), cv2.resize(np.hstack([bgr, viz]), None, fx=0.5, fy=0.5))


if __name__ == "__main__":
    main()
