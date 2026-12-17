import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/practice/hand_landmark_assessor.dart';
import 'package:isyaratqu_frontend/app/practice/kitabah_demo_dataset.dart';
import 'package:isyaratqu_frontend/app/practice/kitabah_sample_collector.dart';

void main() {
  group('KitabahDemoDataset', () {
    test('keeps collector samples compatible and validates material IDs', () {
      final dataset = _dataset(['alif_P01_01']);
      final sample = dataset.samples.single;

      expect(sample.label, KitabahLetterLabel.alif);
      expect(sample.materialId, 101);
      expect(sample.source, 'real');
      expect(sample.isSynthetic, isFalse);
      expect(sample.performerId, 'P01');
      expect(sample.reviewed, isTrue);
      expect(
        () => KitabahDemoDataset.fromCollectorJson(
          _collectorJson(),
          verifiedMaterialIds: {
            KitabahLetterLabel.alif: {999},
          },
        ),
        throwsFormatException,
      );
    });

    test(
      'normalizes translation and scale without losing hand orientation',
      () {
        final points = _testOnlyCoordinates();
        final movedAndScaled = points
            .map(
              (point) => HandLandmarkPoint(
                x: point.x * 0.7 + 0.12,
                y: point.y * 0.7 + 0.09,
                z: point.z * 0.7,
              ),
            )
            .toList(growable: false);

        final originalDescriptor = normalizeKitabahLandmarks(points);
        final transformedDescriptor = normalizeKitabahLandmarks(movedAndScaled);

        expect(originalDescriptor, isNotNull);
        expect(transformedDescriptor, hasLength(originalDescriptor!.length));
        for (var index = 0; index < originalDescriptor.length; index++) {
          expect(
            transformedDescriptor![index],
            closeTo(originalDescriptor[index], 1e-7),
          );
        }
      },
    );

    test('augments only reviewed real collector samples deterministically', () {
      final dataset = _dataset(['alif_P01_01']);
      final first = dataset.augmentRealSamples(variantsPerSample: 3, seed: 22);
      final second = dataset.augmentRealSamples(variantsPerSample: 3, seed: 22);

      expect(first, hasLength(3));
      expect(
        first.map((sample) => sample.toJson()).toList(),
        second.map((sample) => sample.toJson()).toList(),
      );
      for (final sample in first) {
        expect(sample.source, 'augmented');
        expect(sample.isSynthetic, isTrue);
        expect(sample.reviewed, isFalse);
        expect(sample.performerId, 'P01');
        expect(sample.parentSampleId, 'alif_P01_01');
        expect(sample.materialId, 101);
        expect(sample.landmarks, hasLength(21));
      }
      expect(dataset.augmentRealSamples(variantsPerSample: 0), isEmpty);
    });

    test(
      'keeps performer and augmented variants in the same validation fold',
      () {
        final dataset = _dataset(['alif_P01_01', 'ba_P02_01', 'ta_P03_01']);
        final augmented = dataset.augmentRealSamples(variantsPerSample: 1);
        final combined = KitabahDemoDataset.fromCollectorJson(
          jsonEncode({
            'schema_version': 1,
            'data_type': 'mediapipe_hand_landmarks',
            'samples': [
              for (final sample in [...dataset.samples, ...augmented])
                sample.toJson(),
            ],
          }),
          verifiedMaterialIds: _verifiedIds,
          reviewedSampleIds: {'alif_P01_01', 'ba_P02_01', 'ta_P03_01'},
        );

        final folds = combined.splitByPerformer();
        expect(folds, hasLength(3));
        for (final fold in folds) {
          expect(
            fold.validation.every(
              (s) => s.performerId == fold.heldOutPerformer,
            ),
            isTrue,
          );
          expect(
            fold.training.every((s) => s.performerId != fold.heldOutPerformer),
            isTrue,
          );
        }
        final p01Fold = folds.singleWhere(
          (fold) => fold.heldOutPerformer == 'P01',
        );
        expect(p01Fold.validation.where((s) => s.isSynthetic), hasLength(1));
        expect(p01Fold.training.any((s) => s.performerId == 'P01'), isFalse);
      },
    );

    test(
      'does not create validation folds below the three-performer pilot',
      () {
        final dataset = _dataset(['alif_P01_01', 'ba_P02_01']);

        expect(dataset.splitByPerformer(), isEmpty);
      },
    );

    test('selects reviewed real samples from other classes as negatives', () {
      final dataset = _dataset(['alif_P01_01', 'ba_P02_01', 'ta_P03_01']);
      final negatives = dataset.negativeSamplesFor(KitabahLetterLabel.alif);

      expect(negatives.map((sample) => sample.label).toSet(), {
        KitabahLetterLabel.ba,
        KitabahLetterLabel.ta,
      });
      expect(negatives.every((sample) => sample.source == 'real'), isTrue);
      expect(negatives.every((sample) => sample.reviewed), isTrue);
    });

    test(
      'does not place samples without performer metadata in validation folds',
      () {
        final decoded = jsonDecode(
          _collectorJson(['alif_P01_01', 'ba_P02_01', 'ta_P03_01']),
        ) as Map<String, dynamic>;
        final samples = decoded['samples'] as List;
        final unattributed = Map<String, dynamic>.from(samples.first as Map)
          ..['sample_id'] = 'unattributed_sample'
          ..remove('performer_code')
          ..remove('performer_id');
        samples.add(unattributed);
        final dataset = KitabahDemoDataset.fromCollectorJson(
          jsonEncode(decoded),
          verifiedMaterialIds: _verifiedIds,
          reviewedSampleIds: {'alif_P01_01', 'ba_P02_01', 'ta_P03_01'},
        );

        expect(dataset.splitByPerformer(), hasLength(3));
        for (final fold in dataset.splitByPerformer()) {
          expect(
            fold.training.every((sample) => sample.performerId != null),
            isTrue,
          );
          expect(
            fold.validation.every((sample) => sample.performerId != null),
            isTrue,
          );
        }
      },
    );

    test('reports absent classes without generating data or accuracy', () {
      final dataset = KitabahDemoDataset.fromCollectorJson(
        jsonEncode({
          'schema_version': 1,
          'data_type': 'mediapipe_hand_landmarks',
          'samples': [],
        }),
        verifiedMaterialIds: _verifiedIds,
      );
      final report = dataset.report(augmented: dataset.augmentRealSamples());

      expect(report['real_sample_count'], 0);
      expect(report['augmented_sample_count'], 0);
      expect(report['validation_folds'], 0);
      expect(report['evaluation'], isNull);
      final labels = KitabahLetterLabel.values
          .map((label) => label.value)
          .toList(growable: false);
      expect(report['missing_real_classes'], labels);
      expect((report['class_counts'] as Map).keys, containsAll(labels));
      expect(dataset.augmentRealSamples(), isEmpty);
    });

    test(
      'computes confusion and per-class metrics only from supplied predictions',
      () {
        final evaluation = KitabahDatasetEvaluation.fromPredictions([
          (actual: KitabahLetterLabel.alif, predicted: KitabahLetterLabel.alif),
          (actual: KitabahLetterLabel.alif, predicted: KitabahLetterLabel.ba),
          (actual: KitabahLetterLabel.ba, predicted: KitabahLetterLabel.ba),
        ]);

        expect(evaluation.total, 3);
        expect(
          evaluation.confusionMatrix[KitabahLetterLabel
              .alif]![KitabahLetterLabel.ba],
          1,
        );
        expect(evaluation.metrics[KitabahLetterLabel.alif]!.precision, 1);
        expect(evaluation.metrics[KitabahLetterLabel.alif]!.recall, 0.5);
        expect(evaluation.metrics[KitabahLetterLabel.jim]!.precision, isNull);
        expect(evaluation.metrics[KitabahLetterLabel.jim]!.recall, isNull);
      },
    );
  });

  group('KitabahDemoAssessment', () {
    test('labels every manually selected scenario as simulation', () {
      final correct = KitabahDemoAssessment(
        state: KitabahDemoState.matchesTarget,
        target: KitabahLetterLabel.alif,
      );
      final different = KitabahDemoAssessment(
        state: KitabahDemoState.matchesOtherClass,
        target: KitabahLetterLabel.alif,
        otherClass: KitabahLetterLabel.ba,
      );
      final unknown = KitabahDemoAssessment(
        state: KitabahDemoState.notAssessable,
        target: KitabahLetterLabel.alif,
      );

      expect(correct.label, 'SIMULASI');
      expect(correct.title, contains('cocok'));
      expect(different.label, 'SIMULASI');
      expect(different.title, contains('perbaiki'));
      expect(unknown.label, 'SIMULASI');
      expect(unknown.title, 'Belum dapat dinilai');
    });
  });
}

final _verifiedIds = {
  for (final label in KitabahLetterLabel.values) label: {101 + label.index},
};

KitabahDemoDataset _dataset(List<String> ids) =>
    KitabahDemoDataset.fromCollectorJson(
      _collectorJson(ids),
      verifiedMaterialIds: _verifiedIds,
      reviewedSampleIds: ids.toSet(),
    );

String _collectorJson([List<String> ids = const ['alif_P01_01']]) {
  final labels = {
    for (final label in KitabahLetterLabel.values) label.value: label,
  };
  return jsonEncode({
    'schema_version': 1,
    'data_type': 'mediapipe_hand_landmarks',
    'samples': [
      for (final id in ids)
        () {
          final parts = id.split('_');
          final label = labels[parts[0]]!;
          return {
            'sample_id': id,
            'performer_code': parts[1],
            'performer_id': parts[1],
            'label': label.value,
            'repetition': int.parse(parts[2]),
            'material_id': 101 + label.index,
            'source': 'real',
            'is_synthetic': false,
            'reviewed': false,
            'landmarks': [
              for (final point in _testOnlyCoordinates())
                {'x': point.x, 'y': point.y, 'z': point.z},
            ],
          };
        }(),
    ],
  });
}

List<HandLandmarkPoint> _testOnlyCoordinates() {
  const coordinates = [
    [0.50, 0.78, 0.00],
    [0.43, 0.70, -0.01],
    [0.40, 0.63, -0.02],
    [0.38, 0.56, -0.03],
    [0.36, 0.50, -0.04],
    [0.45, 0.63, 0.00],
    [0.44, 0.53, -0.01],
    [0.43, 0.43, -0.02],
    [0.42, 0.33, -0.03],
    [0.50, 0.61, 0.00],
    [0.50, 0.50, -0.01],
    [0.50, 0.39, -0.02],
    [0.50, 0.28, -0.03],
    [0.55, 0.63, 0.00],
    [0.56, 0.53, -0.01],
    [0.57, 0.44, -0.02],
    [0.58, 0.35, -0.03],
    [0.60, 0.67, 0.00],
    [0.62, 0.59, -0.01],
    [0.64, 0.51, -0.02],
    [0.66, 0.44, -0.03],
  ];
  return [
    for (final point in coordinates)
      HandLandmarkPoint(x: point[0], y: point[1], z: point[2]),
  ];
}
