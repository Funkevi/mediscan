# Training scripts

Scripts used to train MediScan's small X-ray classifiers on top of the frozen
TorchXRayVision DenseNet-121 features. The datasets themselves are **not** in this
repository: they are large and belong to their authors. Download them from the
links below. Run every script with the backend's virtual environment, for example
`backend/.venv/Scripts/python -I <script> ...`.

## Body-part check (`bodypart/`) — shipped

Produces `backend/app/data/bodypart_head.npz`, the 4-way chest / dental / limb bone /
other classifier that refuses the wrong kind of X-ray.

| Step | Script |
|---|---|
| Fetch labelled images from public Hugging Face datasets (NIH chest X-rays, chest-xray-pneumonia, panoramic dental radiographs, ROCOv2, open-radiograph-findings) | `collect.py`, `collect2.py`, `collect3.py` |
| Make synthetic greyscale documents and screens as "not an X-ray" examples | `make_docs.py` |
| Extract features with the server's own preprocessing (sharded) | `features.py` |
| Train the softmax head and report 5-fold accuracy | `train_gate.py` |
| Leave-one-source-out and threshold checks | `tune.py` |
| Check of the colour-photo test on tinted X-rays | `colour.py` |

Result: 0.93 accuracy in 5-fold cross-validation; 20 of 23 outside Wikimedia Commons X-rays labelled correctly.

## Bone fracture check (`bone/`)

**Shipped:** the open [FracAtlas ConvNeXt-Tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny) classifier (MIT),
fine-tuned end to end on FracAtlas. `eval_convnext.py <backend dir> <model dir> <labels.csv>...` tests it with the
server's preprocessing on X-rays from other hospitals:

| Outside test | AUC | Sensitivity | Specificity |
|---|---|---|---|
| GRAZPEDWRI-DX, 2,000 children's wrists | 0.69 | 0.62 | 0.65 |
| Hemg, 800 de-duplicated images | 0.67 | 0.86 | 0.23 |

**Not shipped:** MediScan's own two attempts, small heads on the frozen chest-model features. Neither generalised to
X-rays from other hospitals. The heads and their metrics are in `results/` for reference.

| | Trained on | Same-source test AUC | Other-source AUC |
|---|---|---|---|
| v1 (`fit_v1.py`) | FracAtlas | 0.79 | 0.62 (GRAZPEDWRI wrists), 0.56 (Hemg) |
| v2 (`fit_v2.py`) | FracAtlas + 2,000 GRAZPEDWRI-DX | — | 0.53–0.55 leave-one-source-out, 0.60 (Hemg) |

Scripts:

- `extract_fracatlas.py <FracAtlas dir> <out.npz> 320` extracts FracAtlas features.
- `feats.py <backend dir> <labels.csv> <out.npz>` extracts features exactly as the server does, from a CSV with `path,fractured,source` columns.
- `fit_v1.py` and `fit_v2.py` train the heads.
- `evalhead.py <head.npz> <features.npz>` scores a head on any feature file.
- `eval_graz_online.py` streams GRAZPEDWRI rows from Hugging Face for a quick outside check.

The frozen chest-model features do not carry a reliable fracture signal; a model trained end to end on
fracture X-rays is needed.

## Datasets

- FracAtlas: Abedeen et al., 2023, CC BY 4.0. https://doi.org/10.6084/m9.figshare.22363012
- GRAZPEDWRI-DX: Nagy et al., 2022, CC BY 4.0. https://doi.org/10.6084/m9.figshare.14825193
- Hemg/bone-fracture-detection on Hugging Face. No licence is stated, so it was used only as an outside test set and is not redistributed.
- Body-part sources: the Hugging Face datasets named in `bodypart/collect*.py`.
