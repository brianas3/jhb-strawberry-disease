"""Single-image DINOv2 inference using the published linear probe."""

from functools import lru_cache
from pathlib import Path
from threading import Lock

from .treatments import MODEL_LABELS

PROBE_PATH = Path(__file__).resolve().parents[1] / "models" / "probe_best.joblib"
_load_lock = Lock()


@lru_cache(maxsize=1)
def _load_model():
    import joblib
    import numpy as np
    import torch
    from torchvision import transforms as T
    from transformers import AutoModel

    probe = joblib.load(PROBE_PATH)
    classes = tuple(int(code) for code in probe["clf"].classes_)
    if classes != tuple(probe["classes"]) or set(classes) != MODEL_LABELS.keys():
        raise RuntimeError("Probe classes do not match the treatment label mapping.")
    if not np.isfinite(probe["T"]) or probe["T"] <= 0:
        raise RuntimeError("Invalid probe temperature.")
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    backbone = AutoModel.from_pretrained("facebook/dinov2-small").eval().to(device)
    if backbone.config.hidden_size * 2 != probe["clf"].n_features_in_:
        raise RuntimeError("DINOv2 feature width does not match the probe.")
    transform = T.Compose([
        T.Resize(256, interpolation=T.InterpolationMode.BICUBIC),
        T.CenterCrop(224),
        T.ToTensor(),
        T.Normalize([0.485, 0.456, 0.406], [0.229, 0.224, 0.225]),
    ])
    return backbone, device, transform, probe, classes


def predict_top_three(image):
    import numpy as np
    import torch
    from scipy.special import softmax

    with _load_lock:
        backbone, device, transform, probe, classes = _load_model()

    original = transform(image)
    views = torch.stack([
        original, original.flip(-1), original.flip(-2),
        torch.rot90(original, 1, [-2, -1]),
    ])
    with torch.inference_mode():
        hidden = backbone(pixel_values=views.to(device)).last_hidden_state.float().cpu()
        features = torch.cat([hidden[:, 0], hidden[:, 1:].mean(1)], dim=1).numpy()
    # Match the feature cache consumed by train_probe.py.
    features = features.astype(np.float16).astype(np.float32)
    logits = probe["clf"].decision_function(probe["scaler"].transform(features))
    scores = softmax(logits / probe["T"], axis=1).mean(axis=0)
    if not np.isfinite(scores).all() or np.any((scores < 0) | (scores > 1)):
        raise RuntimeError("Model returned invalid probabilities.")
    indices = np.argsort(-scores, kind="stable")[:3]
    return [
        {"model_label": MODEL_LABELS[classes[i]], "probability": float(scores[i])}
        for i in indices
    ]
