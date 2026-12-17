from __future__ import annotations

import csv
import json
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent
FIXTURE = ROOT / "frontend" / "test" / "fixtures" / "kitabah_classifier_golden.json"


def probabilities(model: dict[str, Any], features: list[float]) -> list[float]:
    result = [0.0] * len(model["classes"])
    for tree in model["trees"]:
        node = 0
        while tree["children_left"][node] != tree["children_right"][node]:
            feature_index = tree["feature"][node]
            node = (
                tree["children_left"][node]
                if features[feature_index] <= tree["threshold"][node]
                else tree["children_right"][node]
            )
        for index, probability in enumerate(tree["leaf_probabilities"][node]):
            result[index] += probability / len(model["trees"])
    return result


def main() -> None:
    old_fixture = json.loads(FIXTURE.read_text(encoding="utf-8"))
    model = json.loads((OUT / "model_random_forest.json").read_text(encoding="utf-8"))
    with (OUT / "landmark_features.csv").open(encoding="utf-8", newline="") as file:
        rows = list(csv.DictReader(file))

    vectors = []
    for label in model["classes"]:
        row = next(
            item
            for item in rows
            if item["label"] == label
            and item["split"] == "test"
            and item["extraction_status"] == "ok"
        )
        features = [float(row[f"feature_{index:03d}"]) for index in range(81)]
        values = probabilities(model, features)
        best_index = max(range(len(values)), key=values.__getitem__)
        confidence = values[best_index]
        vectors.append(
            {
                "source": row["relative_path"],
                "actual": label,
                "features": features,
                "predicted": model["classes"][best_index],
                "confidence": confidence,
                "accepted": confidence >= model["validation_threshold"],
                "probabilities": values,
            }
        )

    payload = {
        "format": "isyaratqu_python_dart_golden_v1",
        "classes": model["classes"],
        "validation_threshold": model["validation_threshold"],
        "preprocessing_samples": old_fixture["preprocessing_samples"],
        "test_vectors": vectors,
    }
    FIXTURE.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")


if __name__ == "__main__":
    main()
