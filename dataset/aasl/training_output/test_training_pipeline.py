from __future__ import annotations

import csv
import importlib.util
import json
import math
import sys
import unittest
from pathlib import Path


SCRIPT = Path(__file__).with_name("train_classifier.py")
SPEC = importlib.util.spec_from_file_location("isyaratqu_training", SCRIPT)
TRAINING = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = TRAINING
SPEC.loader.exec_module(TRAINING)
OUT = Path(__file__).parent


class TrainingPipelineTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.rows = TRAINING.inspect_source()
        cls.unique = [row for row in cls.rows if row.readable and not row.duplicate_of]

    def test_mapping_and_source_counts(self) -> None:
        self.assertEqual(len(TRAINING.LABELS), 28)
        self.assertEqual(len({label for label, _ in TRAINING.LABELS.values()}), 28)
        self.assertEqual({row.folder for row in self.rows}, set(TRAINING.LABELS))
        expected_unique = sum(row.readable and not row.duplicate_of for row in self.rows)
        self.assertEqual(len(self.unique), expected_unique)

    def test_duplicate_sources_are_excluded_and_share_split(self) -> None:
        unique_by_path = {row.relative_path: row for row in self.unique}
        duplicates = [row for row in self.rows if row.duplicate_of]
        self.assertEqual(len(duplicates), len(self.rows) - len(self.unique) - sum(not row.readable for row in self.rows))
        self.assertGreater(len(duplicates), 0)
        for duplicate in duplicates:
            original = unique_by_path[duplicate.duplicate_of]
            self.assertEqual(duplicate.sha256, original.sha256)
            self.assertEqual(duplicate.split, original.split)

    def test_split_manifest_is_stratified_and_complete(self) -> None:
        with (OUT / "split_manifest.csv").open(encoding="utf-8", newline="") as file:
            rows = list(csv.DictReader(file))
        self.assertEqual(len(rows), len(self.unique))
        for split in ("train", "validation", "test"):
            labels = {row["label"] for row in rows if row["split"] == split}
            self.assertEqual(labels, {value[0] for value in TRAINING.LABELS.values()})
        first = {row.relative_path: row.split for row in self.unique}
        second_rows = TRAINING.inspect_source()
        second = {
            row.relative_path: row.split
            for row in second_rows
            if row.readable and not row.duplicate_of
        }
        self.assertEqual(first, second)

    def test_features_contain_only_real_landmarker_outputs(self) -> None:
        with (OUT / "landmark_features.csv").open(encoding="utf-8", newline="") as file:
            rows = list(csv.DictReader(file))
        self.assertEqual(len(rows), len(self.unique))
        report = json.loads((OUT / "classification_report.json").read_text(encoding="utf-8"))
        self.assertEqual(
            sum(row["extraction_status"] == "ok" for row in rows),
            sum(item["success"] for item in report["landmark_extraction"].values()),
        )
        for row in rows:
            values = [row[column] for column in TRAINING.FEATURE_COLUMNS]
            if row["extraction_status"] == "ok":
                self.assertTrue(all(value != "" for value in values))
                self.assertTrue(all(math.isfinite(float(value)) for value in values))
            else:
                self.assertTrue(all(value == "" for value in values))

    def test_exported_model_matches_validation_threshold_and_test_report(self) -> None:
        report = json.loads((OUT / "classification_report.json").read_text(encoding="utf-8"))
        model = json.loads((OUT / "model_random_forest.json").read_text(encoding="utf-8"))
        self.assertEqual(model["feature_count"], 81)
        self.assertEqual(len(model["trees"]), 300)
        self.assertEqual(model["validation_threshold"], report["validation"]["threshold"])
        self.assertLessEqual(report["validation"]["json_inference_max_probability_difference"], 1e-6)
        matrix = report["test"]["confusion_matrix_argmax_rows_actual_columns_predicted"]
        self.assertEqual(sum(sum(row) for row in matrix), report["test"]["sample_count"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
