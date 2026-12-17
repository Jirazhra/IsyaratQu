from __future__ import annotations

import csv
import hashlib
import json
import math
import random
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import mediapipe as mp
import numpy as np
from PIL import Image, ImageOps
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    confusion_matrix,
    f1_score,
)


ROOT = Path(__file__).resolve().parents[1] / "RGB ArSL dataset"
OUT = Path(__file__).resolve().parent
MODEL = (
    Path(__file__).resolve().parents[3]
    / "frontend"
    / "assets"
    / "mediapipe"
    / "fbc2a30080c3c557093b5ddfc334698132eb341044ccee322ccf8bcf3607cde1"
)
SEED = 20261217
LABELS = {
    "Alef": ("alif", "Alif"),
    "Beh": ("ba", "Ba"),
    "Teh": ("ta", "Ta"),
    "Theh": ("tsa", "Tsa"),
    "Jeem": ("jim", "Jim"),
    "Hah": ("ha_hah", "Ha (ḥa)"),
    "Khah": ("kha", "Kha"),
    "Dal": ("dal", "Dal"),
    "Thal": ("dzal", "Dzal"),
    "Reh": ("ra", "Ra"),
    "Zain": ("zai", "Zai"),
    "Seen": ("sin", "Sin"),
    "Sheen": ("syin", "Syin"),
    "Sad": ("sad", "Sad"),
    "Dad": ("dad", "Dad"),
    "Tah": ("tha", "Tha"),
    "Zah": ("zha", "Zha"),
    "Ain": ("ain", "Ain"),
    "Ghain": ("ghain", "Ghain"),
    "Feh": ("fa", "Fa"),
    "Qaf": ("qaf", "Qaf"),
    "Kaf": ("kaf", "Kaf"),
    "Lam": ("lam", "Lam"),
    "Meem": ("mim", "Mim"),
    "Noon": ("nun", "Nun"),
    "Waw": ("wau", "Wau"),
    "Heh": ("ha_heh", "Ha (hā)"),
    "Yeh": ("ya", "Ya"),
}
FEATURE_COLUMNS = [f"feature_{index:03d}" for index in range(81)]


@dataclass
class ImageRow:
    path: Path
    relative_path: str
    folder: str
    label: str
    indonesian_label: str
    sha256: str
    width: int | None
    height: int | None
    extension: str
    readable: bool
    error: str
    duplicate_of: str
    split: str


def split_sizes(size: int) -> tuple[int, int, int]:
    fractions = (0.70, 0.15, 0.15)
    raw = [size * fraction for fraction in fractions]
    counts = [math.floor(value) for value in raw]
    remaining = size - sum(counts)
    order = sorted(range(3), key=lambda i: (-(raw[i] - counts[i]), i))
    for index in order[:remaining]:
        counts[index] += 1
    return counts[0], counts[1], counts[2]


def inspect_source() -> list[ImageRow]:
    rows: list[ImageRow] = []
    for folder, (label, indonesian_label) in LABELS.items():
        class_dir = ROOT / folder
        if not class_dir.is_dir():
            raise FileNotFoundError(f"Folder kelas tidak ditemukan: {folder}")
        for path in sorted(class_dir.iterdir(), key=lambda item: item.name.casefold()):
            if not path.is_file() or path.suffix.casefold() not in {".jpg", ".jpeg"}:
                continue
            relative = path.relative_to(ROOT).as_posix()
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            width: int | None = None
            height: int | None = None
            readable = False
            error = ""
            try:
                with Image.open(path) as image:
                    image.verify()
                with Image.open(path) as image:
                    width, height = image.size
                readable = True
            except Exception as exception:  # Record each unreadable source.
                error = f"{type(exception).__name__}: {exception}"
            rows.append(
                ImageRow(
                    path=path,
                    relative_path=relative,
                    folder=folder,
                    label=label,
                    indonesian_label=indonesian_label,
                    sha256=digest,
                    width=width,
                    height=height,
                    extension=path.suffix.lower(),
                    readable=readable,
                    error=error,
                    duplicate_of="",
                    split="",
                )
            )

    by_hash: dict[str, list[ImageRow]] = defaultdict(list)
    for row in rows:
        if row.readable:
            by_hash[row.sha256].append(row)
    unique_rows: list[ImageRow] = []
    for group in by_hash.values():
        canonical = min(group, key=lambda row: row.relative_path.casefold())
        unique_rows.append(canonical)
        for row in group:
            if row is not canonical:
                row.duplicate_of = canonical.relative_path

    split_by_path: dict[str, str] = {}
    for class_index, folder in enumerate(LABELS):
        class_rows = sorted(
            [row for row in unique_rows if row.folder == folder],
            key=lambda row: row.relative_path.casefold(),
        )
        shuffled = list(class_rows)
        random.Random(SEED + class_index * 1009).shuffle(shuffled)
        train_count, validation_count, _ = split_sizes(len(shuffled))
        for index, row in enumerate(shuffled):
            split = (
                "train"
                if index < train_count
                else "validation"
                if index < train_count + validation_count
                else "test"
            )
            row.split = split
            split_by_path[row.relative_path] = split
    for row in rows:
        if row.duplicate_of:
            row.split = split_by_path.get(row.duplicate_of, "")
    return rows


def write_manifests(rows: list[ImageRow]) -> list[ImageRow]:
    with (OUT / "dataset_manifest.csv").open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(
            file,
            fieldnames=[
                "relative_path",
                "class_folder",
                "label",
                "display_label",
                "sha256",
                "width",
                "height",
                "format",
                "readable",
                "duplicate_of",
                "included_in_training",
                "split",
                "read_error",
            ],
        )
        writer.writeheader()
        for row in rows:
            writer.writerow(
                {
                    "relative_path": row.relative_path,
                    "class_folder": row.folder,
                    "label": row.label,
                    "display_label": row.indonesian_label,
                    "sha256": row.sha256,
                    "width": row.width or "",
                    "height": row.height or "",
                    "format": row.extension,
                    "readable": row.readable,
                    "duplicate_of": row.duplicate_of,
                    "included_in_training": row.readable and not row.duplicate_of,
                    "split": row.split,
                    "read_error": row.error,
                }
            )

    unique_rows = [row for row in rows if row.readable and not row.duplicate_of]
    with (OUT / "split_manifest.csv").open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(
            file,
            fieldnames=["relative_path", "label", "split", "sha256", "seed"],
        )
        writer.writeheader()
        for row in sorted(unique_rows, key=lambda item: item.relative_path.casefold()):
            writer.writerow(
                {
                    "relative_path": row.relative_path,
                    "label": row.label,
                    "split": row.split,
                    "sha256": row.sha256,
                    "seed": SEED,
                }
            )
    return unique_rows


def normalized_features(points: list[Any]) -> list[float] | None:
    if len(points) != 21:
        return None
    coordinates = np.asarray([[point.x, point.y, point.z] for point in points], dtype=float)
    if coordinates.shape != (21, 3) or not np.isfinite(coordinates).all():
        return None
    scale = float(np.linalg.norm(coordinates[5] - coordinates[17]))
    if not math.isfinite(scale) or scale < 1e-6:
        return None
    relative = (coordinates - coordinates[0]) / scale
    features = list(relative.reshape(-1))

    chains = (
        (0, 1, 2, 3, 4),
        (0, 5, 6, 7, 8),
        (0, 9, 10, 11, 12),
        (0, 13, 14, 15, 16),
        (0, 17, 18, 19, 20),
    )
    for chain in chains:
        for joint in range(1, len(chain) - 1):
            before = coordinates[chain[joint - 1]] - coordinates[chain[joint]]
            after = coordinates[chain[joint + 1]] - coordinates[chain[joint]]
            before_length = float(np.linalg.norm(before))
            after_length = float(np.linalg.norm(after))
            if before_length < 1e-6 or after_length < 1e-6:
                return None
            cosine = float(np.dot(before, after) / (before_length * after_length))
            features.append(math.acos(max(-1.0, min(1.0, cosine))))

    palm_cross = np.cross(coordinates[5] - coordinates[0], coordinates[17] - coordinates[0])
    normal_length = float(np.linalg.norm(palm_cross))
    if normal_length < 1e-9:
        return None
    features.extend((palm_cross / normal_length).tolist())
    if len(features) != 81 or not np.isfinite(features).all():
        return None
    return [float(value) for value in features]


def extract_landmarks(rows: list[ImageRow]) -> tuple[list[dict[str, Any]], Counter[str]]:
    if not MODEL.is_file():
        raise FileNotFoundError(f"Model Hand Landmarker proyek tidak ditemukan: {MODEL}")
    options = mp.tasks.vision.HandLandmarkerOptions(
        base_options=mp.tasks.BaseOptions(model_asset_path=str(MODEL)),
        running_mode=mp.tasks.vision.RunningMode.IMAGE,
        num_hands=1,
        min_hand_detection_confidence=0.5,
        min_hand_presence_confidence=0.5,
        min_tracking_confidence=0.5,
    )
    extraction_rows: list[dict[str, Any]] = []
    counts: Counter[str] = Counter()
    with mp.tasks.vision.HandLandmarker.create_from_options(options) as landmarker:
        for index, row in enumerate(rows, start=1):
            try:
                with Image.open(row.path) as image:
                    rgb = ImageOps.exif_transpose(image).convert("RGB")
                    if max(rgb.size) > 1280:
                        ratio = 1280 / max(rgb.size)
                        size = (max(1, round(rgb.width * ratio)), max(1, round(rgb.height * ratio)))
                        rgb = rgb.resize(size, Image.Resampling.LANCZOS)
                    image_array = np.ascontiguousarray(np.asarray(rgb, dtype=np.uint8))
                mp_image = mp.Image(image_format=mp.ImageFormat.SRGB, data=image_array)
                result = landmarker.detect(mp_image)
                if not result.hand_landmarks or len(result.hand_landmarks[0]) != 21:
                    counts[f"failed:{row.label}"] += 1
                    extraction_rows.append(
                        {"relative_path": row.relative_path, "label": row.label,
                         "split": row.split, "status": "no_complete_hand", "features": None}
                    )
                    continue
                features = normalized_features(result.hand_landmarks[0])
                if features is None:
                    counts[f"failed:{row.label}"] += 1
                    extraction_rows.append(
                        {"relative_path": row.relative_path, "label": row.label,
                         "split": row.split, "status": "invalid_normalized_features", "features": None}
                    )
                    continue
                counts[f"success:{row.label}"] += 1
                extraction_rows.append(
                    {"relative_path": row.relative_path, "label": row.label,
                     "split": row.split, "status": "ok", "features": features}
                )
            except Exception as exception:
                counts[f"failed:{row.label}"] += 1
                extraction_rows.append(
                    {"relative_path": row.relative_path, "label": row.label,
                     "split": row.split, "status": f"error:{type(exception).__name__}", "features": None}
                )
            if index % 100 == 0 or index == len(rows):
                print(f"Landmark extraction: {index}/{len(rows)}", flush=True)

    fields = ["relative_path", "label", "split", "extraction_status", *FEATURE_COLUMNS]
    with (OUT / "landmark_features.csv").open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=fields)
        writer.writeheader()
        for row in extraction_rows:
            output = {
                "relative_path": row["relative_path"],
                "label": row["label"],
                "split": row["split"],
                "extraction_status": row["status"],
            }
            features = row["features"]
            if features is not None:
                output.update({name: value for name, value in zip(FEATURE_COLUMNS, features)})
            writer.writerow(output)
    return extraction_rows, counts


def load_existing_features(
    rows: list[ImageRow],
) -> tuple[list[dict[str, Any]], Counter[str]] | None:
    feature_path = OUT / "landmark_features.csv"
    if not feature_path.is_file():
        return None
    with feature_path.open(newline="", encoding="utf-8") as file:
        reader = csv.DictReader(file)
        expected = {row.relative_path: row for row in rows}
        loaded: list[dict[str, Any]] = []
        counts: Counter[str] = Counter()
        for record in reader:
            source = expected.get(record.get("relative_path", ""))
            status = record.get("extraction_status", "")
            if (
                source is None
                or record.get("label") != source.label
                or record.get("split") != source.split
                or status not in {"ok", "no_complete_hand", "invalid_normalized_features"}
            ):
                return None
            features: list[float] | None = None
            if status == "ok":
                try:
                    features = [float(record[column]) for column in FEATURE_COLUMNS]
                except (TypeError, ValueError, KeyError):
                    return None
                if len(features) != 81 or not np.isfinite(features).all():
                    return None
                counts[f"success:{source.label}"] += 1
            else:
                counts[f"failed:{source.label}"] += 1
            loaded.append(
                {
                    "relative_path": source.relative_path,
                    "label": source.label,
                    "split": source.split,
                    "status": status,
                    "features": features,
                }
            )
        if len(loaded) != len(rows) or {row["relative_path"] for row in loaded} != set(expected):
            return None
    return loaded, counts


def choose_threshold(y_true: np.ndarray, probabilities: np.ndarray, labels: list[str]) -> tuple[float, float]:
    confidence = probabilities.max(axis=1)
    predicted = probabilities.argmax(axis=1)
    incorrect = predicted != y_true
    threshold = (
        float(np.nextafter(float(confidence[incorrect].max()), math.inf))
        if incorrect.any()
        else 0.0
    )
    selective = np.where(confidence >= threshold, predicted, -1)
    score = f1_score(
        y_true,
        selective,
        labels=np.arange(len(labels)),
        average="macro",
        zero_division=0,
    )
    return threshold, float(score)


def export_model(model: RandomForestClassifier, labels: list[str], threshold: float) -> None:
    trees = []
    for estimator in model.estimators_:
        tree = estimator.tree_
        leaves = []
        for index in range(tree.node_count):
            if tree.children_left[index] == tree.children_right[index]:
                values = tree.value[index][0].astype(float)
                total = float(values.sum())
                leaves.append((values / total).tolist() if total else [0.0] * len(labels))
            else:
                leaves.append(None)
        trees.append(
            {
                "children_left": tree.children_left.tolist(),
                "children_right": tree.children_right.tolist(),
                "feature": tree.feature.tolist(),
                "threshold": tree.threshold.tolist(),
                "leaf_probabilities": leaves,
            }
        )
    payload = {
        "format": "isyaratqu_random_forest_v1",
        "classes": labels,
        "feature_count": len(FEATURE_COLUMNS),
        "feature_order": FEATURE_COLUMNS,
        "probability": "mean of normalized leaf class values across trees",
        "validation_threshold": threshold,
        "threshold_role": "experimental image-set abstention threshold; camera prototype only",
        "random_state": SEED,
        "trees": trees,
    }
    (OUT / "model_random_forest.json").write_text(
        json.dumps(payload, separators=(",", ":")), encoding="utf-8"
    )


def exported_probabilities(payload: dict[str, Any], features: np.ndarray) -> np.ndarray:
    result = np.zeros((len(features), len(payload["classes"])), dtype=np.float64)
    for tree in payload["trees"]:
        for row_index, feature_row in enumerate(features):
            node = 0
            while tree["children_left"][node] != tree["children_right"][node]:
                feature_index = tree["feature"][node]
                node = (
                    tree["children_left"][node]
                    if feature_row[feature_index] <= tree["threshold"][node]
                    else tree["children_right"][node]
                )
            result[row_index] += tree["leaf_probabilities"][node]
    return result / len(payload["trees"])


def main() -> int:
    print(f"Python {sys.version.split()[0]} | MediaPipe {mp.__version__}", flush=True)
    print(f"Dataset: {ROOT}", flush=True)
    rows = inspect_source()
    unique_rows = write_manifests(rows)
    print(f"Images: {len(rows)}; readable unique: {len(unique_rows)}", flush=True)
    if any(not row.readable for row in rows):
        print("Unreadable image exists; inspect dataset_manifest.csv.", flush=True)

    cached_features = load_existing_features(unique_rows)
    if cached_features is None:
        extraction_rows, extraction_counts = extract_landmarks(unique_rows)
    else:
        print("Using validated landmark_features.csv from the completed extraction.", flush=True)
        extraction_rows, extraction_counts = cached_features
    usable = [row for row in extraction_rows if row["features"] is not None]
    labels = [value[0] for value in LABELS.values()]
    split_counts = {
        split: dict(Counter(row.label for row in unique_rows if row.split == split))
        for split in ("train", "validation", "test")
    }
    extraction_summary = {
        label: {
            "success": extraction_counts[f"success:{label}"],
            "failed": extraction_counts[f"failed:{label}"],
        }
        for label in labels
    }
    usable_split_counts = {
        split: dict(Counter(row["label"] for row in usable if row["split"] == split))
        for split in ("train", "validation", "test")
    }
    for split in ("train", "validation", "test"):
        if any(
            not any(row["label"] == label and row["split"] == split and row["features"] is not None for row in usable)
            for label in labels
        ):
            raise RuntimeError(f"Landmark features missing for at least one class in {split}.")

    training = [row for row in usable if row["split"] == "train"]
    validation = [row for row in usable if row["split"] == "validation"]
    test = [row for row in usable if row["split"] == "test"]
    label_to_index = {label: index for index, label in enumerate(labels)}
    x_train = np.asarray([row["features"] for row in training], dtype=np.float32)
    y_train = np.asarray([label_to_index[row["label"]] for row in training])
    x_validation = np.asarray([row["features"] for row in validation], dtype=np.float32)
    y_validation = np.asarray([label_to_index[row["label"]] for row in validation])
    x_test = np.asarray([row["features"] for row in test], dtype=np.float32)
    y_test = np.asarray([label_to_index[row["label"]] for row in test])

    model = RandomForestClassifier(
        n_estimators=300,
        max_depth=12,
        min_samples_leaf=2,
        class_weight="balanced_subsample",
        random_state=SEED,
        n_jobs=-1,
    )
    model.fit(x_train, y_train)
    validation_probabilities = model.predict_proba(x_validation)
    threshold, validation_macro_f1 = choose_threshold(
        y_validation, validation_probabilities, labels
    )
    validation_confidence = validation_probabilities.max(axis=1)
    validation_predictions = validation_probabilities.argmax(axis=1)
    validation_accepted = validation_confidence >= threshold
    validation_errors_accepted = int(
        ((validation_predictions != y_validation) & validation_accepted).sum()
    )

    test_probabilities = model.predict_proba(x_test)
    raw_predictions = test_probabilities.argmax(axis=1)
    test_confidence = test_probabilities.max(axis=1)
    selective_predictions = np.where(test_confidence >= threshold, raw_predictions, -1)
    matrix = confusion_matrix(y_test, raw_predictions, labels=np.arange(len(labels)))
    report = classification_report(
        y_test,
        raw_predictions,
        labels=np.arange(len(labels)),
        target_names=labels,
        output_dict=True,
        zero_division=0,
    )
    per_class = {}
    for index, label in enumerate(labels):
        mask = y_test == index
        accepted_mask = mask & (test_confidence >= threshold)
        per_class[label] = {
            "support": int(mask.sum()),
            "correct": int((raw_predictions[mask] == index).sum()),
            "incorrect": int((raw_predictions[mask] != index).sum()),
            "accepted": int(accepted_mask.sum()),
            "abstained": int((mask & (test_confidence < threshold)).sum()),
            "confidence_mean": float(test_confidence[mask].mean()),
            "confidence_median": float(np.median(test_confidence[mask])),
            "confidence_p90": float(np.quantile(test_confidence[mask], 0.90)),
            "precision": report[label]["precision"],
            "recall": report[label]["recall"],
            "f1_score": report[label]["f1-score"],
        }
    accepted = selective_predictions >= 0
    thresholded_correct = int((selective_predictions[accepted] == y_test[accepted]).sum())
    report_payload = {
        "scope": "image-level random stratified split; not performer-independent",
        "seed": SEED,
        "classes": labels,
        "split_counts_before_landmark_failures": split_counts,
        "usable_landmark_counts_by_split": usable_split_counts,
        "landmark_extraction": extraction_summary,
        "feature_count": 81,
        "model": "RandomForestClassifier(n_estimators=300,max_depth=12,min_samples_leaf=2,class_weight=balanced_subsample)",
        "validation": {
            "threshold": threshold,
            "threshold_method": "Smallest confidence cut immediately above the most confident validation error; zero-error validation uses 0.0. This is a pilot abstention rule, not a production threshold.",
            "raw_accuracy": float(accuracy_score(y_validation, validation_predictions)),
            "accepted": int(validation_accepted.sum()),
            "abstained": int((~validation_accepted).sum()),
            "accepted_errors": validation_errors_accepted,
            "coverage": float(validation_accepted.mean()),
            "selective_accuracy_when_accepted": (
                float(1 - validation_errors_accepted / validation_accepted.sum())
                if validation_accepted.any()
                else None
            ),
            "macro_f1_after_abstention": validation_macro_f1,
            "sample_count": len(validation),
        },
        "test": {
            "sample_count": len(test),
            "accuracy_argmax": float(accuracy_score(y_test, raw_predictions)),
            "macro_precision": report["macro avg"]["precision"],
            "macro_recall": report["macro avg"]["recall"],
            "macro_f1": report["macro avg"]["f1-score"],
            "weighted_f1": report["weighted avg"]["f1-score"],
            "confusion_matrix_argmax_rows_actual_columns_predicted": matrix.tolist(),
            "accepted_at_validation_threshold": int(accepted.sum()),
            "abstained_at_validation_threshold": int((~accepted).sum()),
            "coverage_at_validation_threshold": float(accepted.mean()),
            "selective_accuracy_when_accepted": (
                float(thresholded_correct / accepted.sum()) if accepted.any() else None
            ),
        },
        "per_class": per_class,
        "limitation": "No performer/source IDs are available; result does not establish cross-performer generalization or Kitabah equivalence.",
    }
    (OUT / "classification_report.json").write_text(
        json.dumps(report_payload, indent=2), encoding="utf-8"
    )
    export_model(model, labels, threshold)
    exported_model = json.loads((OUT / "model_random_forest.json").read_text(encoding="utf-8"))
    parity_probabilities = exported_probabilities(exported_model, x_validation)
    parity_error = float(np.max(np.abs(parity_probabilities - validation_probabilities)))
    if parity_error > 1e-6:
        raise RuntimeError(f"JSON inference parity failed: max error {parity_error}")
    report_payload["validation"]["json_inference_max_probability_difference"] = parity_error
    (OUT / "classification_report.json").write_text(
        json.dumps(report_payload, indent=2), encoding="utf-8"
    )
    with (OUT / "confusion_matrix.png").open("wb") as file:
        fig, axis = plt.subplots(figsize=(7, 6), constrained_layout=True)
        image = axis.imshow(matrix, cmap="Blues")
        axis.set(
            xticks=np.arange(len(labels)),
            yticks=np.arange(len(labels)),
            xticklabels=labels,
            yticklabels=labels,
            xlabel="Prediksi",
            ylabel="Label aktual",
            title="Confusion Matrix — test gambar (argmax, tanpa threshold)",
        )
        plt.setp(axis.get_xticklabels(), rotation=30, ha="right", rotation_mode="anchor")
        for row_index in range(matrix.shape[0]):
            for column_index in range(matrix.shape[1]):
                axis.text(column_index, row_index, str(matrix[row_index, column_index]), ha="center", va="center")
        fig.colorbar(image, ax=axis)
        fig.savefig(file, dpi=160)
        plt.close(fig)

    preprocessing = {
        "input_model": str(MODEL.relative_to(Path(__file__).resolve().parents[3])),
        "input_model_sha256": hashlib.sha256(MODEL.read_bytes()).hexdigest(),
        "image_orientation": "EXIF transpose, RGB, longest side resized to at most 1280 pixels",
        "landmarker": "MediaPipe Tasks HandLandmarker IMAGE mode, one hand, min confidences 0.5",
        "landmark_count_required": 21,
        "normalization": "Subtract wrist (point 0); divide XYZ by Euclidean distance between MCP points 5 and 17; append 15 joint angles (radians) and normalized palm normal.",
        "feature_count": 81,
        "feature_order": FEATURE_COLUMNS,
        "split_seed": SEED,
        "split_ratio": {"train": 0.70, "validation": 0.15, "test": 0.15},
        "deduplication": "SHA-256 exact duplicates; retain case-insensitive lexicographically first readable image within each hash group. Source files untouched.",
        "model_random_state": SEED,
    }
    (OUT / "preprocessing_config.json").write_text(
        json.dumps(preprocessing, indent=2), encoding="utf-8"
    )

    counts = {
        folder: {
            "source_images": sum(row.folder == folder for row in rows),
            "unique_readable": sum(row.folder == folder and row.readable and not row.duplicate_of for row in rows),
        }
        for folder in LABELS
    }
    report_text = [
        "# Laporan Training Prototype ArSL 28 Huruf Dasar",
        "",
        "> Prototype riset berbasis gambar ArSL. Tidak diintegrasikan ke learner dan tidak mengubah `not_assessed`.",
        "",
        "## Dataset dan split",
        "",
        f"- Sumber lokal: `{ROOT}`",
        f"- Gambar target: {len(rows)}; valid terbaca: {sum(row.readable for row in rows)}; unik setelah deduplikasi: {len(unique_rows)}.",
        f"- Duplikat persis dikecualikan dari split/training: {len(rows) - len(unique_rows)}. Berkas sumber tidak dihapus.",
        f"- Split seed: `{SEED}`; rasio nominal 70:15:15; pembagian stratified per kelas. Split berbasis gambar, bukan peraga.",
        "- Identitas peraga dan grup sumber tidak tersedia; hasil tidak membuktikan generalisasi lintas peraga.",
        f"- Gambar unik dengan 21 landmark valid: {len(usable)}; gagal/ditolak: {len(unique_rows) - len(usable)}.",
        "",
        "| Folder | Label | Gambar sumber | Unik terbaca | Ekstraksi sukses | Gagal |",
        "|---|---|---:|---:|---:|---:|",
    ]
    for folder, (label, display) in LABELS.items():
        report_text.append(
            f"| {folder} | {display} ({label}) | {counts[folder]['source_images']} | {counts[folder]['unique_readable']} | {extraction_summary[label]['success']} | {extraction_summary[label]['failed']} |"
        )
    report_text += [
        "",
        "## Model dan evaluasi",
        "",
        "- Fitur: 63 koordinat XYZ relatif terhadap wrist dan dinormalisasi dengan jarak MCP 5–17, 15 sudut sendi, serta 3 komponen normal telapak (81 fitur).",
        "- Model: Random Forest ringan; ekspor JSON berisi node pohon dan probabilitas daun agar inferensi dapat direimplementasikan.",
        f"- Threshold abstain dipilih hanya dari validation, tepat di atas confidence kesalahan validation tertinggi; nilai `{threshold:.6f}` (bukan threshold produksi).",
        f"- Validation: accuracy `{report_payload['validation']['raw_accuracy']:.4f}`, accepted `{report_payload['validation']['accepted']}/{len(validation)}`, error yang diterima `{report_payload['validation']['accepted_errors']}`.",
        f"- Test image-level: accuracy `{report_payload['test']['accuracy_argmax']:.4f}`, macro precision `{report_payload['test']['macro_precision']:.4f}`, macro recall `{report_payload['test']['macro_recall']:.4f}`, macro F1 `{report_payload['test']['macro_f1']:.4f}`.",
        f"- Coverage pada threshold validation: `{report_payload['test']['coverage_at_validation_threshold']:.4f}`; selective accuracy saat diterima: `{report_payload['test']['selective_accuracy_when_accepted']}`.",
        "",
        "| Label | Benar / total test | Salah | Precision | Recall | F1 | Mean confidence |",
        "|---|---:|---:|---:|---:|---:|---:|",
    ]
    for label in labels:
        item = per_class[label]
        report_text.append(
            f"| {label} | {item['correct']} / {item['support']} | {item['incorrect']} | {item['precision']:.4f} | {item['recall']:.4f} | {item['f1_score']:.4f} | {item['confidence_mean']:.4f} |"
        )
    report_text += [
        "",
        "Confusion matrix test, baris aktual dan kolom prediksi mengikuti urutan label pada model JSON:",
        "",
        "```text",
        *["[" + ", ".join(str(value) for value in row) + "]" for row in matrix.tolist()],
        "```",
        "",
        "- Metrik ini hanya evaluasi stratified image-level. Tidak membuktikan kesesuaian pedagogis Kitabah atau generalisasi pada peserta baru.",
        "- Keluaran kamera hanya prototipe eksperimental. Tidak membuktikan kesetaraan pedagogis Kitabah atau generalisasi peraga; backend tetap `not_assessed`.",
        "",
        "## Integritas sumber, gerakan, dan lisensi",
        "",
        "- Pemeriksaan visual lokal menunjukkan konfigurasi jari secara umum serupa dengan ilustrasi huruf aplikasi. Namun orientasi telapak dan kesetaraan pedagogis ArSL dengan isyarat Kitabah belum diverifikasi oleh penelaah Kitabah; pemetaan label belum dianggap tersahkan.",
        "- Jumlah folder lokal `Teh` adalah 311, sedangkan tabel distribusi pada publikasi yang ditemukan mencantumkan 226. Meskipun total lokal 31 folder berjumlah 7.856, perbedaan kelas ini menandakan versi/manifest paket perlu dikonfirmasi.",
        "- Folder lokal tidak menyertakan lisensi atau manifest provenance. Kartu mirror AASL mencantumkan CC BY-SA 4.0, sementara salinan naskah yang ditemukan mencatat CC BY-NC-SA 4.0. Lisensi paket lokal perlu dikonfirmasi sebelum model/data turunan didistribusikan.",
        "- Atribusi yang ditemukan: Muhammad Al-Barham, Adham Alsharkawi, Musa Al-Yaman, Mohammad Al-Fetyani, Ashraf Elnagar, Ahmad Abu SaAleek, Mohammad Al-Odat, ‘RGB Arabic Alphabets Sign Language Dataset’ (2023), arXiv:2301.11932; dataset tersedia melalui Kaggle menurut naskah.",
        "- Sumber provenance/lisensi yang dibandingkan: https://arxiv.org/abs/2301.11932, https://huggingface.co/datasets/pain/AASL, dan https://www.researchgate.net/publication/367558339_RGB_Arabic_Alphabets_Sign_Language_Dataset.",
        "",
        "## Berkas keluaran",
        "",
        "- `dataset_manifest.csv`, `split_manifest.csv`, `landmark_features.csv`",
        "- `classification_report.json`, `confusion_matrix.png`, `model_random_forest.json`, `preprocessing_config.json`",
        "- `train_classifier.py` untuk mereproduksi seluruh proses dalam virtual environment `.venv`.",
        "",
    ]
    (OUT / "training_report.md").write_text("\n".join(report_text), encoding="utf-8")
    failure_path = OUT / "training_failure.json"
    if failure_path.exists():
        failure_path.unlink()
    print(json.dumps(report_payload, indent=2), flush=True)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exception:
        error = {
            "training_status": "failed",
            "error_type": type(exception).__name__,
            "error": str(exception),
        }
        (OUT / "training_failure.json").write_text(
            json.dumps(error, indent=2), encoding="utf-8"
        )
        raise
