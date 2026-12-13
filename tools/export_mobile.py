#!/usr/bin/env python
"""
Export everything the offline Flutter app needs into --out:
    birdnet_emb.tflite   BirdNET v2.4 FP32 with a 2nd output = 1024-D embedding (penultimate layer)
    head.bin             float32 LE: W1[1024*H] b1[H] W2[H*C] b2[C]  (your trained MLP head)
    head.json            class names, BirdNET label index per class, dims, detection params
Run it with the BirdEar venv active (needs tensorflow, birdnetlib, scikit-learn).
"""
import argparse
import json
from pathlib import Path

import flatbuffers
import joblib
import numpy as np
from tensorflow.lite.python import schema_py_generated as fb

from birdear.core import (EMBED_DIM, FEATURES_DIR, birdnet_label_index,
                          class_names_from_label_map, l2_normalize, load_analyzer, load_label_map)
from birdear.detect import DetectParams

ap = argparse.ArgumentParser()
ap.add_argument("--out", default="assets")
ap.add_argument("--features", default=str(FEATURES_DIR))
args = ap.parse_args()
out = Path(args.out).expanduser()
out.mkdir(parents=True, exist_ok=True)
feat = Path(args.features)

# ---- head -----------------------------------------------------------------
names = class_names_from_label_map(load_label_map(feat))
head = joblib.load(feat / "segment_head.pkl")
assert len(head.coefs_) == 2, "expected exactly one hidden layer"
assert head.activation == "relu" and head.out_activation_ == "logistic", (head.activation, head.out_activation_)
w1, w2 = head.coefs_[0].astype("<f4"), head.coefs_[1].astype("<f4")
b1, b2 = head.intercepts_[0].astype("<f4"), head.intercepts_[1].astype("<f4")
n_in, n_hidden = w1.shape
n_out = w2.shape[1]
assert n_in == EMBED_DIM and n_out == len(names), (n_in, n_out, len(names))

x = l2_normalize(np.random.default_rng(0).standard_normal((8, n_in)).astype(np.float32), axis=1)
mine = 1 / (1 + np.exp(-(np.maximum(x @ w1 + b1, 0) @ w2 + b2)))
assert np.allclose(mine, head.predict_proba(x), atol=1e-5), "numpy head != sklearn head"

# ---- BirdNET with embedding output ------------------------------------------
analyzer = load_analyzer()
label_idx = birdnet_label_index(analyzer, names)
src = Path(analyzer.model_path)
m = fb.ModelT.InitFromObj(fb.Model.GetRootAsModel(bytearray(src.read_bytes()), 0))
sg = m.subgraphs[0]
logit_t = int(sg.outputs[0])
emb_t = logit_t - 1
assert list(sg.tensors[emb_t].shape) == [1, EMBED_DIM], list(sg.tensors[emb_t].shape)
sg.outputs = np.array([logit_t, emb_t], dtype=np.int32)
b = flatbuffers.Builder(1024)
b.Finish(m.Pack(b), b"TFL3")
(out / "birdnet_emb.tflite").write_bytes(bytes(b.Output()))

# verify against the interpreter the server uses (same tensors, bit-exact expected)
import tensorflow as tf
new = tf.lite.Interpreter(model_path=str(out / "birdnet_emb.tflite"))
new.allocate_tensors()
ref = analyzer.interpreter
xin = (np.random.default_rng(1).standard_normal((1, 144000)) * 0.05).astype(np.float32)
ref.set_tensor(analyzer.input_layer_index, xin); ref.invoke()
new.set_tensor(new.get_input_details()[0]["index"], xin); new.invoke()
od = new.get_output_details()
assert np.array_equal(new.get_tensor(od[0]["index"]), ref.get_tensor(analyzer.output_layer_index))
assert np.array_equal(new.get_tensor(od[1]["index"]), ref.get_tensor(analyzer.output_layer_index - 1))

# ---- write ---------------------------------------------------------------------
(out / "head.bin").write_bytes(b"".join(a.tobytes() for a in (w1, b1, w2, b2)))
p = DetectParams()
(out / "head.json").write_text(json.dumps({
    "names": names,
    "label_idx": [int(i) for i in label_idx],
    "n_in": int(n_in), "n_hidden": int(n_hidden), "n_out": int(n_out),
    "params": p.as_dict(),
}, indent=1), encoding="utf-8")
print(f"OK: {len(names)} classes ({int((label_idx >= 0).sum())} with BirdNET scores) -> {out}")
