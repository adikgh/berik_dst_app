"""SFace (OpenCV Zoo, Apache-2.0) ONNX моделін CoreML-ге айналдырады: python3 convert.py sface.onnx SFace.mlpackage"""
import sys

import coremltools as ct
import numpy as np
import onnx
import onnxruntime as ort
import torch
from onnx2torch import convert

src, dst = sys.argv[1:3]
proto = onnx.load(src)
net = convert(proto).eval()
x = np.random.RandomState(0).randint(0, 256, (1, 3, 112, 112)).astype(np.float32)
sess = ort.InferenceSession(src)
want = sess.run(None, {sess.get_inputs()[0].name: x})[0].reshape(-1)
with torch.no_grad():
    got = net(torch.from_numpy(x)).numpy().reshape(-1)
print("onnx/torch max diff", np.abs(want - got).max(), "size", want.size)
assert want.size == 128 and np.abs(want - got).max() < 1e-2

m = ct.convert(
    torch.jit.trace(net, torch.from_numpy(x)),
    inputs=[ct.TensorType(name="data", shape=(1, 3, 112, 112), dtype=np.float32)],
    outputs=[ct.TensorType(name="vec", dtype=np.float32)],
    minimum_deployment_target=ct.target.iOS15,
    compute_precision=ct.precision.FLOAT16,
)
m.license = "Apache-2.0 (OpenCV Zoo, face_recognition_sface_2021dec)"
m.save(dst)
if sys.platform == "darwin":
    out = m.predict({"data": x})["vec"].reshape(-1)
    cos = float(out @ want / np.linalg.norm(out) / np.linalg.norm(want))
    print("coreml/onnx cos", cos)
    assert cos > 0.999
