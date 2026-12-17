import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/practice/hand_landmark_assessor.dart';
import 'package:isyaratqu_frontend/app/practice/kitabah_demo_dataset.dart';
import 'package:isyaratqu_frontend/app/practice/kitabah_random_forest.dart';
import 'package:isyaratqu_frontend/app/practice/kitabah_sample_collector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> fixture;
  late KitabahRandomForest classifier;

  setUpAll(() {
    fixture = jsonDecode(
      File('test/fixtures/kitabah_classifier_golden.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    classifier = KitabahRandomForest.fromJson(
      File(KitabahRandomForest.modelAsset).readAsStringSync(),
      File(KitabahRandomForest.preprocessingAsset).readAsStringSync(),
    );
  });

  test(
    'Python and Dart preprocessing agree on real MediaPipe test landmarks',
    () {
      final samples = fixture['preprocessing_samples'] as List;
      expect(samples, hasLength(5));
      for (final rawSample in samples) {
        final sample = rawSample as Map<String, dynamic>;
        final landmarks = (sample['landmarks'] as List)
            .map((point) => _point(point as Map<String, dynamic>))
            .toList(growable: false);
        final expected = (sample['features'] as List).cast<num>();
        final actual = normalizeKitabahLandmarks(landmarks);
        expect(actual, hasLength(81));
        for (var index = 0; index < expected.length; index++) {
          expect(
            actual![index],
            closeTo(expected[index].toDouble(), 1e-10),
            reason: 'Feature $index untuk ${sample['label']}',
          );
        }
      }
    },
  );

  test('Dart traverses the complete forest with Python test-set parity', () {
    final vectors = fixture['test_vectors'] as List;
    final labels = <String>{};
    for (final rawVector in vectors) {
      final vector = rawVector as Map<String, dynamic>;
      final features = (vector['features'] as List)
          .cast<num>()
          .map((value) => value.toDouble())
          .toList(growable: false);
      final actual = classifier.predictFeatures(features)!;
      labels.add(vector['actual'] as String);
      expect(actual.label.value, vector['predicted']);
      expect(actual.confidence, closeTo(vector['confidence'] as num, 1e-12));
      expect(actual.accepted, vector['accepted']);
      final expectedProbabilities = (vector['probabilities'] as List)
          .cast<num>();
      for (var index = 0; index < expectedProbabilities.length; index++) {
        expect(
          actual.probabilities[index],
          closeTo(expectedProbabilities[index].toDouble(), 1e-12),
        );
      }
    }
    expect(
      labels,
      KitabahLetterLabel.values.map((label) => label.value).toSet(),
    );
    expect(vectors, hasLength(KitabahLetterLabel.values.length));
    expect(
      fixture['classes'],
      KitabahLetterLabel.values.map((label) => label.value).toList(),
    );
    expect(classifier.threshold, fixture['validation_threshold']);
  });

  test(
    'loads the registered production model and preprocessing assets',
    () async {
      final loaded = await KitabahRandomForest.load();
      expect(loaded.labels, KitabahLetterLabel.values);
      expect(loaded.threshold, classifier.threshold);
    },
  );

  test(
    'invalid or incomplete landmarks and feature vectors are not assessed',
    () {
      expect(classifier.predictLandmarks(const []), isNull);
      expect(classifier.predictFeatures(List<double>.filled(80, 0)), isNull);
      expect(
        classifier.predictFeatures([...List<double>.filled(80, 0), double.nan]),
        isNull,
      );
    },
  );

  test('prediction acceptance matches the validation threshold', () {
    final vectors = fixture['test_vectors'] as List;
    for (final vector in vectors.cast<Map<String, dynamic>>()) {
      final prediction = classifier.predictFeatures(
        (vector['features'] as List)
            .cast<num>()
            .map((value) => value.toDouble())
            .toList(growable: false),
      )!;
      expect(
        prediction.accepted,
        prediction.confidence >= classifier.threshold,
      );
    }
  });

  test(
    'predictions must remain stable for three frames before a state appears',
    () {
      final stabilizer = KitabahPredictionStabilizer();
      final ba = KitabahForestPrediction(
        label: KitabahLetterLabel.ba,
        confidence: 0.99,
        probabilities: const [0, 1, 0, 0, 0],
        accepted: true,
      );
      expect(
        stabilizer.add(ba, KitabahLetterLabel.ba).state,
        KitabahPrototypeState.notAssessable,
      );
      expect(
        stabilizer.add(ba, KitabahLetterLabel.ba).state,
        KitabahPrototypeState.notAssessable,
      );
      expect(
        stabilizer.add(ba, KitabahLetterLabel.ba).state,
        KitabahPrototypeState.matchesTarget,
      );
    },
  );

  test(
    'target mismatch is yellow prototype state and target change resets it',
    () {
      final stabilizer = KitabahPredictionStabilizer();
      final ba = KitabahForestPrediction(
        label: KitabahLetterLabel.ba,
        confidence: 0.99,
        probabilities: const [0, 1, 0, 0, 0],
        accepted: true,
      );
      stabilizer.add(ba, KitabahLetterLabel.alif);
      stabilizer.add(ba, KitabahLetterLabel.alif);
      expect(
        stabilizer.add(ba, KitabahLetterLabel.alif).state,
        KitabahPrototypeState.matchesOtherClass,
      );
      expect(
        stabilizer.add(ba, KitabahLetterLabel.ba).state,
        KitabahPrototypeState.notAssessable,
      );
    },
  );

  test('low-confidence top-1 is shown after three stable frames', () {
    final stabilizer = KitabahPredictionStabilizer();
    final rejected = KitabahForestPrediction(
      label: KitabahLetterLabel.alif,
      confidence: 0.4,
      probabilities: const [0.4, 0.2, 0.2, 0.1, 0.1],
      accepted: false,
    );
    expect(
      stabilizer.add(rejected, KitabahLetterLabel.alif).state,
      KitabahPrototypeState.notAssessable,
    );
    expect(
      stabilizer.add(rejected, KitabahLetterLabel.alif).state,
      KitabahPrototypeState.notAssessable,
    );
    final stable = stabilizer.add(rejected, KitabahLetterLabel.alif);
    expect(stable.state, KitabahPrototypeState.matchesTarget);
    expect(stable.predicted, KitabahLetterLabel.alif);
    expect(stable.lowConfidence, isTrue);
    final accepted = KitabahForestPrediction(
      label: KitabahLetterLabel.alif,
      confidence: 0.99,
      probabilities: const [0.99, 0.01, 0, 0, 0],
      accepted: true,
    );
    expect(
      stabilizer.add(accepted, null).state,
      KitabahPrototypeState.notAssessable,
    );
  });
}

HandLandmarkPoint _point(Map<String, dynamic> value) => HandLandmarkPoint(
  x: (value['x'] as num).toDouble(),
  y: (value['y'] as num).toDouble(),
  z: (value['z'] as num).toDouble(),
);
