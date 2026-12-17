import 'dart:convert';

import 'package:flutter/services.dart';

import 'hand_landmark_assessor.dart';
import 'kitabah_demo_dataset.dart';
import 'kitabah_sample_collector.dart';

enum KitabahPrototypeState { matchesTarget, matchesOtherClass, notAssessable }

class KitabahPrototypeAssessment {
  const KitabahPrototypeAssessment({
    required this.state,
    required this.target,
    this.predicted,
    this.confidence,
    this.lowConfidence = false,
  });

  final KitabahPrototypeState state;
  final KitabahLetterLabel target;
  final KitabahLetterLabel? predicted;
  final double? confidence;
  final bool lowConfidence;
}

class KitabahForestPrediction {
  const KitabahForestPrediction({
    required this.label,
    required this.confidence,
    required this.probabilities,
    required this.accepted,
  });

  final KitabahLetterLabel label;
  final double confidence;
  final List<double> probabilities;
  final bool accepted;
}

class KitabahPredictionStabilizer {
  KitabahPredictionStabilizer({this.requiredFrames = 3})
    : assert(requiredFrames > 0);

  final int requiredFrames;
  KitabahLetterLabel? _candidate;
  KitabahLetterLabel? _target;
  int _consecutiveFrames = 0;
  bool _allFramesAccepted = true;

  KitabahPrototypeAssessment add(
    KitabahForestPrediction? prediction,
    KitabahLetterLabel? target,
  ) {
    if (target != _target) {
      reset();
      _target = target;
    }
    if (prediction == null || target == null) {
      _candidate = null;
      _consecutiveFrames = 0;
      _allFramesAccepted = true;
      return KitabahPrototypeAssessment(
        state: KitabahPrototypeState.notAssessable,
        target: target ?? KitabahLetterLabel.alif,
        predicted: prediction?.label,
        confidence: prediction?.confidence,
      );
    }

    if (prediction.label == _candidate) {
      _consecutiveFrames++;
    } else {
      _candidate = prediction.label;
      _consecutiveFrames = 1;
      _allFramesAccepted = true;
    }
    _allFramesAccepted = _allFramesAccepted && prediction.accepted;
    if (_consecutiveFrames < requiredFrames) {
      return KitabahPrototypeAssessment(
        state: KitabahPrototypeState.notAssessable,
        target: target,
        predicted: prediction.label,
        confidence: prediction.confidence,
        lowConfidence: !_allFramesAccepted,
      );
    }
    return KitabahPrototypeAssessment(
      state: prediction.label == target
          ? KitabahPrototypeState.matchesTarget
          : KitabahPrototypeState.matchesOtherClass,
      target: target,
      predicted: prediction.label,
      confidence: prediction.confidence,
      lowConfidence: !_allFramesAccepted,
    );
  }

  void reset() {
    _candidate = null;
    _target = null;
    _consecutiveFrames = 0;
    _allFramesAccepted = true;
  }
}

class KitabahRandomForest {
  KitabahRandomForest._({
    required this.labels,
    required this.threshold,
    required List<_ForestTree> trees,
  }) : _trees = List.unmodifiable(trees);

  static const modelAsset = 'assets/models/kitabah/model_random_forest.json';
  static const preprocessingAsset =
      'assets/models/kitabah/preprocessing_config.json';
  static const _expectedLabels = [
    'alif',
    'ba',
    'ta',
    'tsa',
    'jim',
    'ha_hah',
    'kha',
    'dal',
    'dzal',
    'ra',
    'zai',
    'sin',
    'syin',
    'sad',
    'dad',
    'tha',
    'zha',
    'ain',
    'ghain',
    'fa',
    'qaf',
    'kaf',
    'lam',
    'mim',
    'nun',
    'wau',
    'ha_heh',
    'ya',
  ];
  static final _expectedFeatureOrder = List<String>.generate(
    81,
    (index) => 'feature_${index.toString().padLeft(3, '0')}',
    growable: false,
  );

  final List<KitabahLetterLabel> labels;
  final double threshold;
  final List<_ForestTree> _trees;

  static Future<KitabahRandomForest> load({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    final modelJson = await assets.loadString(modelAsset);
    final preprocessingJson = await assets.loadString(preprocessingAsset);
    return KitabahRandomForest.fromJson(modelJson, preprocessingJson);
  }

  factory KitabahRandomForest.fromJson(
    String modelJson,
    String preprocessingJson,
  ) {
    final model = _decodeMap(modelJson, 'model');
    final preprocessing = _decodeMap(preprocessingJson, 'preprocessing');
    if (model['format'] != 'isyaratqu_random_forest_v1' ||
        model['feature_count'] != 81 ||
        !_sameStrings(model['feature_order'], _expectedFeatureOrder) ||
        !_sameStrings(model['classes'], _expectedLabels) ||
        model['probability'] !=
            'mean of normalized leaf class values across trees' ||
        preprocessing['landmark_count_required'] != 21 ||
        preprocessing['feature_count'] != 81 ||
        !_sameStrings(preprocessing['feature_order'], _expectedFeatureOrder) ||
        preprocessing['normalization'] !=
            'Subtract wrist (point 0); divide XYZ by Euclidean distance between MCP points 5 and 17; append 15 joint angles (radians) and normalized palm normal.') {
      throw const FormatException('Konfigurasi classifier tidak cocok.');
    }
    final thresholdValue = model['validation_threshold'];
    final rawTrees = model['trees'];
    if (thresholdValue is! num ||
        !thresholdValue.isFinite ||
        thresholdValue < 0 ||
        thresholdValue > 1 ||
        rawTrees is! List ||
        rawTrees.isEmpty) {
      throw const FormatException('Metadata model tidak valid.');
    }
    final labels = KitabahLetterLabel.values;
    final trees = rawTrees.map(_ForestTree.fromJson).toList(growable: false);
    return KitabahRandomForest._(
      labels: List.unmodifiable(labels),
      threshold: thresholdValue.toDouble(),
      trees: trees,
    );
  }

  KitabahForestPrediction? predictLandmarks(List<HandLandmarkPoint> points) {
    final features = normalizeKitabahLandmarks(points);
    return features == null ? null : predictFeatures(features);
  }

  KitabahForestPrediction? predictFeatures(List<double> features) {
    if (features.length != 81 || features.any((value) => !value.isFinite)) {
      return null;
    }
    final probabilities = List<double>.filled(labels.length, 0);
    for (final tree in _trees) {
      final leaf = tree.leafFor(features);
      for (
        var classIndex = 0;
        classIndex < probabilities.length;
        classIndex++
      ) {
        probabilities[classIndex] += leaf[classIndex];
      }
    }
    for (var index = 0; index < probabilities.length; index++) {
      probabilities[index] /= _trees.length;
    }
    var bestIndex = 0;
    for (var index = 1; index < probabilities.length; index++) {
      if (probabilities[index] > probabilities[bestIndex]) bestIndex = index;
    }
    final confidence = probabilities[bestIndex];
    return KitabahForestPrediction(
      label: labels[bestIndex],
      confidence: confidence,
      probabilities: List.unmodifiable(probabilities),
      accepted: confidence >= threshold,
    );
  }
}

class _ForestTree {
  _ForestTree({
    required this.left,
    required this.right,
    required this.features,
    required this.thresholds,
    required this.leafProbabilities,
  });

  final List<int> left;
  final List<int> right;
  final List<int> features;
  final List<double> thresholds;
  final List<List<double>?> leafProbabilities;

  factory _ForestTree.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Pohon classifier tidak valid.');
    }
    final left = _integerList(value['children_left']);
    final right = _integerList(value['children_right']);
    final features = _integerList(value['feature']);
    final thresholds = _numberList(value['threshold']);
    final rawLeaves = value['leaf_probabilities'];
    if (left.isEmpty ||
        right.length != left.length ||
        features.length != left.length ||
        thresholds.length != left.length ||
        rawLeaves is! List ||
        rawLeaves.length != left.length) {
      throw const FormatException('Array simpul pohon tidak konsisten.');
    }
    final leaves = <List<double>?>[];
    for (var index = 0; index < left.length; index++) {
      final isLeaf = left[index] == -1 && right[index] == -1;
      if (isLeaf) {
        final values = _numberList(rawLeaves[index]);
        if (values.length != KitabahLetterLabel.values.length ||
            values.any((value) => value < 0 || value > 1) ||
            (values.fold<double>(0, (sum, value) => sum + value) - 1).abs() >
                1e-9) {
          throw const FormatException('Probabilitas daun pohon tidak valid.');
        }
        leaves.add(List.unmodifiable(values));
      } else {
        if (left[index] < 0 ||
            right[index] < 0 ||
            left[index] >= left.length ||
            right[index] >= left.length ||
            features[index] < 0 ||
            features[index] >= 81 ||
            rawLeaves[index] != null) {
          throw const FormatException('Simpul split pohon tidak valid.');
        }
        leaves.add(null);
      }
    }
    return _ForestTree(
      left: List.unmodifiable(left),
      right: List.unmodifiable(right),
      features: List.unmodifiable(features),
      thresholds: List.unmodifiable(thresholds),
      leafProbabilities: List.unmodifiable(leaves),
    );
  }

  List<double> leafFor(List<double> input) {
    var node = 0;
    while (leafProbabilities[node] == null) {
      node = input[features[node]] <= thresholds[node]
          ? left[node]
          : right[node];
    }
    return leafProbabilities[node]!;
  }
}

Map<String, dynamic> _decodeMap(String source, String name) {
  final value = jsonDecode(source);
  if (value is! Map<String, dynamic>) {
    throw FormatException('JSON $name tidak valid.');
  }
  return value;
}

List<int> _integerList(Object? value) {
  if (value is! List || value.any((item) => item is! int)) {
    throw const FormatException('Data simpul pohon bukan bilangan bulat.');
  }
  return value.cast<int>();
}

List<double> _numberList(Object? value) {
  if (value is! List || value.any((item) => item is! num || !item.isFinite)) {
    throw const FormatException('Data numerik classifier tidak valid.');
  }
  return value.cast<num>().map((item) => item.toDouble()).toList();
}

bool _sameStrings(Object? actual, List<String> expected) =>
    actual is List &&
    actual.length == expected.length &&
    List<String>.from(actual)
        .asMap()
        .entries
        .every((entry) => entry.value == expected[entry.key]);
