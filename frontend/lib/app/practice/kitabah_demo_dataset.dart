import 'dart:convert';
import 'dart:math' as math;

import 'hand_landmark_assessor.dart';
import 'kitabah_sample_collector.dart';

enum KitabahDemoState { matchesTarget, matchesOtherClass, notAssessable }

class KitabahDemoAssessment {
  const KitabahDemoAssessment({
    required this.state,
    required this.target,
    this.otherClass,
  });

  final KitabahDemoState state;
  final KitabahLetterLabel target;
  final KitabahLetterLabel? otherClass;

  String get label => 'SIMULASI';

  String get title => switch (state) {
    KitabahDemoState.matchesTarget =>
      'Gerakan cocok dengan contoh ${target.displayName}',
    KitabahDemoState.matchesOtherClass =>
      'Coba perbaiki gerakan untuk ${target.displayName}',
    KitabahDemoState.notAssessable => 'Belum dapat dinilai',
  };

  String get explanation => switch (state) {
    KitabahDemoState.matchesTarget =>
      'Contoh status cocok. Ini skenario demonstrasi, bukan hasil kamera.',
    KitabahDemoState.matchesOtherClass =>
      'Contoh status berbeda${otherClass == null ? '' : ' dari ${otherClass!.displayName}'}. Ini skenario demonstrasi.',
    KitabahDemoState.notAssessable =>
      'Belum ada hasil klasifikasi. Data dan validasi nyata masih diperlukan.',
  };
}

class KitabahDatasetSample {
  const KitabahDatasetSample({
    required this.sampleId,
    required this.materialId,
    required this.label,
    required this.source,
    required this.isSynthetic,
    required this.repetition,
    required this.landmarks,
    this.performerId,
    this.parentSampleId,
    this.reviewed = false,
  });

  final String sampleId;
  final int materialId;
  final KitabahLetterLabel label;
  final String source;
  final bool isSynthetic;
  final int repetition;
  final String? performerId;
  final String? parentSampleId;
  final bool reviewed;
  final List<HandLandmarkPoint> landmarks;

  Map<String, Object?> toJson() => {
    'sample_id': sampleId,
    'material_id': materialId,
    'label': label.value,
    'source': source,
    'is_synthetic': isSynthetic,
    'repetition': repetition,
    'performer_id': performerId,
    'parent_sample_id': parentSampleId,
    'reviewed': reviewed,
    'landmarks': [
      for (final point in landmarks) {'x': point.x, 'y': point.y, 'z': point.z},
    ],
  };
}

class KitabahAugmentationConfig {
  const KitabahAugmentationConfig({
    this.translation = 0.02,
    this.scaleVariation = 0.04,
    this.rotationRadians = 0.06,
    this.coordinateNoise = 0.002,
  });

  final double translation;
  final double scaleVariation;
  final double rotationRadians;
  final double coordinateNoise;
}

class KitabahDatasetFold {
  const KitabahDatasetFold({
    required this.heldOutPerformer,
    required this.training,
    required this.validation,
  });

  final String heldOutPerformer;
  final List<KitabahDatasetSample> training;
  final List<KitabahDatasetSample> validation;
}

class KitabahClassMetrics {
  const KitabahClassMetrics({
    required this.precision,
    required this.recall,
    required this.support,
  });

  final double? precision;
  final double? recall;
  final int support;
}

class KitabahDatasetEvaluation {
  const KitabahDatasetEvaluation({
    required this.confusionMatrix,
    required this.metrics,
    required this.total,
  });

  final Map<KitabahLetterLabel, Map<KitabahLetterLabel, int>> confusionMatrix;
  final Map<KitabahLetterLabel, KitabahClassMetrics> metrics;
  final int total;

  factory KitabahDatasetEvaluation.fromPredictions(
    Iterable<({KitabahLetterLabel actual, KitabahLetterLabel predicted})>
    predictions,
  ) {
    final matrix = {
      for (final actual in KitabahLetterLabel.values)
        actual: {
          for (final predicted in KitabahLetterLabel.values) predicted: 0,
        },
    };
    for (final prediction in predictions) {
      matrix[prediction.actual]![prediction.predicted] =
          matrix[prediction.actual]![prediction.predicted]! + 1;
    }
    final metrics = <KitabahLetterLabel, KitabahClassMetrics>{};
    for (final label in KitabahLetterLabel.values) {
      final truePositive = matrix[label]![label]!;
      final support = matrix[label]!.values.fold<int>(0, (a, b) => a + b);
      final predictedPositive = matrix.values.fold<int>(
        0,
        (sum, row) => sum + row[label]!,
      );
      metrics[label] = KitabahClassMetrics(
        precision: predictedPositive == 0
            ? null
            : truePositive / predictedPositive,
        recall: support == 0 ? null : truePositive / support,
        support: support,
      );
    }
    return KitabahDatasetEvaluation(
      confusionMatrix: matrix,
      metrics: metrics,
      total: matrix.values.fold<int>(
        0,
        (sum, row) => sum + row.values.fold<int>(0, (a, b) => a + b),
      ),
    );
  }
}

class KitabahDemoDataset {
  const KitabahDemoDataset._(this.samples);

  final List<KitabahDatasetSample> samples;

  static KitabahDemoDataset fromCollectorJson(
    String json, {
    required Map<KitabahLetterLabel, Set<int>> verifiedMaterialIds,
    Set<String> reviewedSampleIds = const {},
  }) {
    final decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic> ||
        decoded['schema_version'] != 1 ||
        decoded['data_type'] != 'mediapipe_hand_landmarks' ||
        decoded['samples'] is! List) {
      throw const FormatException('Format ekspor kolektor tidak dikenali.');
    }

    final samples = <KitabahDatasetSample>[];
    final sampleIds = <String>{};
    for (final row in decoded['samples'] as List) {
      if (row is! Map<String, dynamic>) {
        throw const FormatException('Baris sampel tidak valid.');
      }
      final label = _labelFromValue(row['label']);
      final materialId = row['material_id'];
      final repetition = row['repetition'];
      final rawLandmarks = row['landmarks'];
      if (label == null ||
          materialId is! int ||
          !(verifiedMaterialIds[label]?.contains(materialId) ?? false) ||
          repetition is! int ||
          rawLandmarks is! List ||
          rawLandmarks.length != 21) {
        throw const FormatException(
          'Label, ID materi terverifikasi, pengulangan, atau landmark tidak valid.',
        );
      }
      final points = rawLandmarks.map(_pointFromJson).toList(growable: false);
      if (points.any(
        (point) => !point.x.isFinite || !point.y.isFinite || !point.z.isFinite,
      )) {
        throw const FormatException('Koordinat sampel tidak finite.');
      }
      final legacyPerformer = row['performer_code'];
      final performerId = row['performer_id'] is String
          ? row['performer_id'] as String
          : legacyPerformer is String
          ? legacyPerformer
          : null;
      final sampleId = row['sample_id'] is String
          ? row['sample_id'] as String
          : '${performerId ?? 'unknown'}_${label.value}_${repetition.toString().padLeft(2, '0')}';
      if (sampleId.trim().isEmpty || !sampleIds.add(sampleId)) {
        throw const FormatException('ID sampel kosong atau duplikat.');
      }
      final source = row['source'] is String ? row['source'] as String : 'real';
      final isSynthetic = row['is_synthetic'] == true || source == 'augmented';
      if (source != 'real' && source != 'augmented') {
        throw const FormatException('Sumber sampel tidak valid.');
      }
      samples.add(
        KitabahDatasetSample(
          sampleId: sampleId,
          materialId: materialId,
          label: label,
          source: source,
          isSynthetic: isSynthetic,
          repetition: repetition,
          performerId: performerId,
          parentSampleId: row['parent_sample_id'] as String?,
          reviewed:
              (row['reviewed'] == true ||
                  reviewedSampleIds.contains(sampleId)) &&
              !isSynthetic,
          landmarks: points,
        ),
      );
    }
    return KitabahDemoDataset._(List.unmodifiable(samples));
  }

  List<KitabahDatasetSample> augmentRealSamples({
    int variantsPerSample = 4,
    int seed = 1,
    KitabahAugmentationConfig config = const KitabahAugmentationConfig(),
  }) {
    if (variantsPerSample < 0) {
      throw ArgumentError.value(variantsPerSample, 'variantsPerSample');
    }
    final augmented = <KitabahDatasetSample>[];
    for (final sample in samples.where(
      (sample) =>
          sample.source == 'real' && !sample.isSynthetic && sample.reviewed,
    )) {
      final stableSeed = sample.sampleId.codeUnits.fold<int>(
        seed,
        (value, unit) => value * 31 + unit,
      );
      final random = math.Random(stableSeed);
      for (var index = 1; index <= variantsPerSample; index++) {
        final points = _augment(sample.landmarks, random, config);
        if (points == null) continue;
        augmented.add(
          KitabahDatasetSample(
            sampleId: '${sample.sampleId}_aug$index',
            materialId: sample.materialId,
            label: sample.label,
            source: 'augmented',
            isSynthetic: true,
            repetition: sample.repetition,
            performerId: sample.performerId,
            parentSampleId: sample.sampleId,
            landmarks: List.unmodifiable(points),
            reviewed: false,
          ),
        );
      }
    }
    return List.unmodifiable(augmented);
  }

  Map<KitabahLetterLabel, ({int real, int augmented})> get classCounts {
    return {
      for (final label in KitabahLetterLabel.values)
        label: (
          real: samples
              .where(
                (s) => s.label == label && s.source == 'real' && !s.isSynthetic,
              )
              .length,
          augmented: samples
              .where((s) => s.label == label && s.isSynthetic)
              .length,
        ),
    };
  }

  Map<String, int> get performerCounts {
    final counts = <String, int>{};
    for (final sample in samples) {
      final performer = sample.performerId;
      if (performer != null && sample.source == 'real' && !sample.isSynthetic) {
        counts.update(performer, (value) => value + 1, ifAbsent: () => 1);
      }
    }
    return Map.unmodifiable(counts);
  }

  List<String> get missingRealClasses => [
    for (final label in KitabahLetterLabel.values)
      if (!samples.any(
        (sample) =>
            sample.label == label &&
            sample.source == 'real' &&
            !sample.isSynthetic,
      ))
        label.value,
  ];

  List<KitabahDatasetSample> negativeSamplesFor(KitabahLetterLabel target) =>
      List.unmodifiable(
        samples.where(
          (sample) =>
              sample.source == 'real' &&
              !sample.isSynthetic &&
              sample.reviewed &&
              sample.label != target,
        ),
      );

  List<KitabahDatasetFold> splitByPerformer() {
    final performers =
        samples
            .where((sample) => sample.performerId != null)
            .map((sample) => sample.performerId!)
            .toSet()
            .toList()
          ..sort();
    if (performers.length <
        DevelopmentLandmarkSampleCollector.pilotPerformerCount) {
      return const [];
    }
    return [
      for (final heldOut in performers)
        KitabahDatasetFold(
          heldOutPerformer: heldOut,
          training: List.unmodifiable(
            samples.where(
              (sample) =>
                  sample.performerId != null && sample.performerId != heldOut,
            ),
          ),
          validation: List.unmodifiable(
            samples.where((sample) => sample.performerId == heldOut),
          ),
        ),
    ];
  }

  Map<String, Object?> report({
    List<KitabahDatasetSample> augmented = const [],
  }) => {
    'real_sample_count': samples
        .where((sample) => sample.source == 'real' && !sample.isSynthetic)
        .length,
    'augmented_sample_count': augmented.length,
    'class_counts': {
      for (final label in KitabahLetterLabel.values)
        label.value: {
          'real': samples
              .where(
                (sample) =>
                    sample.label == label &&
                    sample.source == 'real' &&
                    !sample.isSynthetic,
              )
              .length,
          'augmented': augmented
              .where((sample) => sample.label == label)
              .length,
        },
    },
    'performer_counts': performerCounts,
    'missing_real_classes': missingRealClasses,
    'validation_folds': splitByPerformer().length,
    'evaluation': null,
  };
}

List<double>? normalizeKitabahLandmarks(List<HandLandmarkPoint> points) {
  if (points.length != 21 ||
      points.any(
        (point) => !point.x.isFinite || !point.y.isFinite || !point.z.isFinite,
      )) {
    return null;
  }
  final scale = _distance(points[5], points[17]);
  if (!scale.isFinite || scale < 1e-6) return null;
  final wrist = points.first;
  final descriptor = <double>[];
  for (final point in points) {
    descriptor
      ..add((point.x - wrist.x) / scale)
      ..add((point.y - wrist.y) / scale)
      ..add((point.z - wrist.z) / scale);
  }

  const chains = [
    [0, 1, 2, 3, 4],
    [0, 5, 6, 7, 8],
    [0, 9, 10, 11, 12],
    [0, 13, 14, 15, 16],
    [0, 17, 18, 19, 20],
  ];
  for (final chain in chains) {
    for (var joint = 1; joint < chain.length - 1; joint++) {
      if (_distance(points[chain[joint - 1]], points[chain[joint]]) < 1e-6 ||
          _distance(points[chain[joint]], points[chain[joint + 1]]) < 1e-6) {
        return null;
      }
      descriptor.add(
        _jointAngle(
          points[chain[joint - 1]],
          points[chain[joint]],
          points[chain[joint + 1]],
        ),
      );
    }
  }

  final firstPalmAxis = _vector(points[0], points[5]);
  final secondPalmAxis = _vector(points[0], points[17]);
  final palmCross = _cross(firstPalmAxis, secondPalmAxis);
  if (math.sqrt(
        palmCross.fold<double>(0, (sum, value) => sum + value * value),
      ) <
      1e-9) {
    return null;
  }
  final normal = _normalize(palmCross);
  descriptor.addAll(normal);
  return List.unmodifiable(descriptor);
}

List<HandLandmarkPoint>? _augment(
  List<HandLandmarkPoint> points,
  math.Random random,
  KitabahAugmentationConfig config,
) {
  if (points.length != 21) return null;
  final origin = points.first;
  final translationX = _signed(random) * config.translation;
  final translationY = _signed(random) * config.translation;
  final scale = 1 + _signed(random) * config.scaleVariation;
  final angle = _signed(random) * config.rotationRadians;
  final cosine = math.cos(angle);
  final sine = math.sin(angle);
  final result = <HandLandmarkPoint>[];
  for (final point in points) {
    final x = (point.x - origin.x) * scale;
    final y = (point.y - origin.y) * scale;
    final transformedX = origin.x + x * cosine - y * sine + translationX;
    final transformedY = origin.y + x * sine + y * cosine + translationY;
    if (transformedX < 0 ||
        transformedX > 1 ||
        transformedY < 0 ||
        transformedY > 1) {
      return null;
    }
    final noisyX = transformedX + _signed(random) * config.coordinateNoise;
    final noisyY = transformedY + _signed(random) * config.coordinateNoise;
    if (noisyX < 0 || noisyX > 1 || noisyY < 0 || noisyY > 1) return null;
    result.add(
      HandLandmarkPoint(
        x: noisyX,
        y: noisyY,
        z: point.z * scale + _signed(random) * config.coordinateNoise,
        visibility: point.visibility,
        presence: point.presence,
      ),
    );
  }
  return result;
}

double _signed(math.Random random) => random.nextDouble() * 2 - 1;

KitabahLetterLabel? _labelFromValue(Object? value) {
  for (final label in KitabahLetterLabel.values) {
    if (label.value == value) return label;
  }
  return null;
}

HandLandmarkPoint _pointFromJson(Object? value) {
  if (value is! Map<String, dynamic> ||
      value['x'] is! num ||
      value['y'] is! num ||
      value['z'] is! num) {
    throw const FormatException('Koordinat landmark tidak valid.');
  }
  return HandLandmarkPoint(
    x: (value['x'] as num).toDouble(),
    y: (value['y'] as num).toDouble(),
    z: (value['z'] as num).toDouble(),
  );
}

double _distance(HandLandmarkPoint a, HandLandmarkPoint b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  final dz = a.z - b.z;
  return math.sqrt(dx * dx + dy * dy + dz * dz);
}

List<double> _vector(HandLandmarkPoint from, HandLandmarkPoint to) => [
  to.x - from.x,
  to.y - from.y,
  to.z - from.z,
];

List<double> _cross(List<double> a, List<double> b) => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];

List<double> _normalize(List<double> vector) {
  final length = math.sqrt(
    vector.fold<double>(0, (sum, value) => sum + value * value),
  );
  if (length < 1e-9) return const [0, 0, 0];
  return vector.map((value) => value / length).toList(growable: false);
}

double _jointAngle(
  HandLandmarkPoint a,
  HandLandmarkPoint b,
  HandLandmarkPoint c,
) {
  final first = _normalize(_vector(b, a));
  final second = _normalize(_vector(b, c));
  final cosine =
      (first[0] * second[0] + first[1] * second[1] + first[2] * second[2])
          .clamp(-1.0, 1.0);
  return math.acos(cosine);
}
