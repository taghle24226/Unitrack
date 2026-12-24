"""Vecteurs du modèle e5-small officiel, à partir des jetons de l'application.

Usage : vecteurs.py dossier_modele jetons.json sortie.json [fichier.onnx]
Sans fichier précisé, le modèle compact livré à l'application est utilisé.
"""
import json, statistics, sys, time
import numpy as np, onnxruntime as ort

dossier, entree, sortie, *reste = sys.argv[1:]
o = ort.SessionOptions(); o.intra_op_num_threads = 2
s = ort.InferenceSession(f"{dossier}/{reste[0] if reste else 'model_qint8_avx512_vnni.onnx'}", o,
                         providers=['CPUExecutionProvider'])
temps = []
def encoder(ids):
    x = np.array([ids], dtype=np.int64); m = np.ones_like(x); d = time.perf_counter()
    h = s.run(None, {'input_ids': x, 'attention_mask': m, 'token_type_ids': np.zeros_like(x)})[0][0]
    temps.append((time.perf_counter() - d) * 1000)
    v = h.mean(0)
    return (v / np.linalg.norm(v)).round(6).tolist()
jeu = json.load(open(entree))
json.dump({k: [encoder(i) for i in v] for k, v in jeu.items()}, open(sortie, 'w'))
t = sorted(temps)
print(f'{len(t)} textes, médiane {statistics.median(t):.1f} ms, p95 {t[int(len(t)*.95)]:.1f} ms', file=sys.stderr)
