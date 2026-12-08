# Bundled model weights

These files let the MediScan server run its X-ray checks **offline, with no download on
first use**. The server checks each file against a pinned SHA-256 before using it. If a
file is missing or altered, the server downloads the original from its publisher
instead (chest, dental and bone models), or reports the check as unavailable.

| File | Size | Used for | Source | Licence |
|---|---|---|---|---|
| `nih-pc-chex-mimic_ch-google-openi-kaggle-densenet121-d121-tw-lr001-rot45-tr15-sc15-seed0-best.pt` | 28 MB | Chest X-ray findings and the body-part check | [TorchXRayVision](https://github.com/mlmed/torchxrayvision) `densenet121-res224-all`, unchanged | Apache-2.0 (the TorchXRayVision project's licence) |
| `dental-panoramic-yolo11n.onnx` | 11 MB | Dental panoramic X-ray check | [liodon-ai/dental-panoramic-detector](https://huggingface.co/liodon-ai/dental-panoramic-detector) `best.onnx`, unchanged | **CC BY-NC 4.0 (non-commercial)**, derived from Ultralytics YOLO11 (AGPL-3.0) |
| `fracatlas-convnext-tiny-fp16.onnx` | 56 MB | Bone fracture check | [MHkhan50/fracatlas-convnext-tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny) by Muzammal Hussain, converted to half precision by MediScan | MIT |

The MIT licence of the MediScan code does **not** cover these files; each keeps its own
licence above. In particular, the dental model may only be used for non-commercial
purposes. Check that your use is allowed before deploying.

## How the bone model was compressed

The original fracture model is 111 MB, above GitHub's 100 MB file limit. It was converted
to 16-bit floats (FP16) with `onnxconverter-common`, keeping 32-bit inputs and outputs:

```python
import onnx
from onnxconverter_common import float16

model = onnx.load("convnext_tiny_fracatlas.onnx")
onnx.save(float16.convert_float_to_float16(model, keep_io_types=True),
          "fracatlas-convnext-tiny-fp16.onnx")
```

On 800 X-rays from other hospitals (400 GRAZPEDWRI-DX wrists, 400 Hemg images) the
FP16 copy gave the same fracture / no-fracture decision as the original on 99.9 % of
images, the largest change in any score was 0.004, and the AUC was identical.
8-bit quantisation (28 MB) was also tried and rejected: it changed 2–3 % of
decisions and ran about twice as slowly.

## Datasets the models were trained on

- Chest: NIH ChestX-ray14, PadChest, CheXpert, MIMIC-CXR, Google, OpenI and Kaggle RSNA
  (see the [TorchXRayVision paper](https://arxiv.org/abs/2111.00595)).
- Dental: DENTEX and OralXrays-9.
- Bone: [FracAtlas](https://doi.org/10.6084/m9.figshare.22363012) (Abedeen et al., 2023, CC BY 4.0).
