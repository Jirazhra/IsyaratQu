import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;

import '../learning/learning_api.dart';
import 'hand_landmark_assessor.dart';

enum KitabahLetterLabel {
  alif,
  ba,
  ta,
  tsa,
  jim,
  haHah,
  kha,
  dal,
  dzal,
  ra,
  zai,
  sin,
  syin,
  sad,
  dad,
  tha,
  zha,
  ain,
  ghain,
  fa,
  qaf,
  kaf,
  lam,
  mim,
  nun,
  wau,
  haHeh,
  ya,
}

extension KitabahLetterLabelName on KitabahLetterLabel {
  String get value => switch (this) {
    KitabahLetterLabel.haHah => 'ha_hah',
    KitabahLetterLabel.haHeh => 'ha_heh',
    _ => name,
  };

  String get arabicCharacter => switch (this) {
    KitabahLetterLabel.alif => 'ا',
    KitabahLetterLabel.ba => 'ب',
    KitabahLetterLabel.ta => 'ت',
    KitabahLetterLabel.tsa => 'ث',
    KitabahLetterLabel.jim => 'ج',
    KitabahLetterLabel.haHah => 'ح',
    KitabahLetterLabel.kha => 'خ',
    KitabahLetterLabel.dal => 'د',
    KitabahLetterLabel.dzal => 'ذ',
    KitabahLetterLabel.ra => 'ر',
    KitabahLetterLabel.zai => 'ز',
    KitabahLetterLabel.sin => 'س',
    KitabahLetterLabel.syin => 'ش',
    KitabahLetterLabel.sad => 'ص',
    KitabahLetterLabel.dad => 'ض',
    KitabahLetterLabel.tha => 'ط',
    KitabahLetterLabel.zha => 'ظ',
    KitabahLetterLabel.ain => 'ع',
    KitabahLetterLabel.ghain => 'غ',
    KitabahLetterLabel.fa => 'ف',
    KitabahLetterLabel.qaf => 'ق',
    KitabahLetterLabel.kaf => 'ك',
    KitabahLetterLabel.lam => 'ل',
    KitabahLetterLabel.mim => 'م',
    KitabahLetterLabel.nun => 'ن',
    KitabahLetterLabel.wau => 'و',
    KitabahLetterLabel.haHeh => 'ه',
    KitabahLetterLabel.ya => 'ي',
  };

  String get displayName => switch (this) {
    KitabahLetterLabel.alif => 'Alif',
    KitabahLetterLabel.ba => 'Ba',
    KitabahLetterLabel.ta => 'Ta',
    KitabahLetterLabel.tsa => 'Tsa',
    KitabahLetterLabel.jim => 'Jim',
    KitabahLetterLabel.haHah => 'Ha (ḥa)',
    KitabahLetterLabel.kha => 'Kha',
    KitabahLetterLabel.dal => 'Dal',
    KitabahLetterLabel.dzal => 'Dzal',
    KitabahLetterLabel.ra => 'Ra',
    KitabahLetterLabel.zai => 'Zai',
    KitabahLetterLabel.sin => 'Sin',
    KitabahLetterLabel.syin => 'Syin',
    KitabahLetterLabel.sad => 'Sad',
    KitabahLetterLabel.dad => 'Dad',
    KitabahLetterLabel.tha => 'Tha',
    KitabahLetterLabel.zha => 'Zha',
    KitabahLetterLabel.ain => 'Ain',
    KitabahLetterLabel.ghain => 'Ghain',
    KitabahLetterLabel.fa => 'Fa',
    KitabahLetterLabel.qaf => 'Qaf',
    KitabahLetterLabel.kaf => 'Kaf',
    KitabahLetterLabel.lam => 'Lam',
    KitabahLetterLabel.mim => 'Mim',
    KitabahLetterLabel.nun => 'Nun',
    KitabahLetterLabel.wau => 'Wau',
    KitabahLetterLabel.haHeh => 'Ha (hā)',
    KitabahLetterLabel.ya => 'Ya',
  };

  static KitabahLetterLabel? fromArabicText(String? value) {
    return switch (value?.trim()) {
      'ا' => KitabahLetterLabel.alif,
      'ب' => KitabahLetterLabel.ba,
      'ت' => KitabahLetterLabel.ta,
      'ث' => KitabahLetterLabel.tsa,
      'ج' => KitabahLetterLabel.jim,
      'ح' => KitabahLetterLabel.haHah,
      'خ' => KitabahLetterLabel.kha,
      'د' => KitabahLetterLabel.dal,
      'ذ' => KitabahLetterLabel.dzal,
      'ر' => KitabahLetterLabel.ra,
      'ز' => KitabahLetterLabel.zai,
      'س' => KitabahLetterLabel.sin,
      'ش' => KitabahLetterLabel.syin,
      'ص' => KitabahLetterLabel.sad,
      'ض' => KitabahLetterLabel.dad,
      'ط' => KitabahLetterLabel.tha,
      'ظ' => KitabahLetterLabel.zha,
      'ع' => KitabahLetterLabel.ain,
      'غ' => KitabahLetterLabel.ghain,
      'ف' => KitabahLetterLabel.fa,
      'ق' => KitabahLetterLabel.qaf,
      'ك' => KitabahLetterLabel.kaf,
      'ل' => KitabahLetterLabel.lam,
      'م' => KitabahLetterLabel.mim,
      'ن' => KitabahLetterLabel.nun,
      'و' => KitabahLetterLabel.wau,
      'ه' => KitabahLetterLabel.haHeh,
      'ي' => KitabahLetterLabel.ya,
      _ => null,
    };
  }
}

class KitabahMaterialMapping {
  const KitabahMaterialMapping._({
    required this.materialId,
    required this.label,
    required this.title,
  });

  final int materialId;
  final KitabahLetterLabel label;
  final String title;

  static KitabahMaterialMapping? fromApi({
    required LearningCategory category,
    required LearningMaterial material,
    required LearningMaterialDetail detail,
  }) {
    final label = KitabahLetterLabelName.fromArabicText(material.arabicText);
    if (category.id <= 0 ||
        category.slug != 'kenali-huruf' ||
        material.id <= 0 ||
        material.categoryId != category.id ||
        detail.material.id != material.id ||
        detail.material.categoryId != category.id ||
        KitabahLetterLabelName.fromArabicText(detail.material.arabicText) !=
            label ||
        label == null) {
      return null;
    }

    return KitabahMaterialMapping._(
      materialId: material.id,
      label: label,
      title: material.title,
    );
  }
}

class DevelopmentLandmarkSampleCollector {
  static const pilotPerformerCount = 3;
  static const repetitionsPerLetter = 10;
  static const performerCodes = ['P01', 'P02', 'P03'];

  final List<_DevelopmentLandmarkSample> _samples = [];

  int get sampleCount => _samples.length;
  int get reviewedSampleCount =>
      _samples.where((sample) => sample.reviewed).length;

  int sampleCountFor(KitabahLetterLabel label, String performerCode) => _samples
      .where(
        (sample) =>
            sample.label == label && sample.performerCode == performerCode,
      )
      .length;

  int sampleCountForLabel(KitabahLetterLabel label) =>
      _samples.where((sample) => sample.label == label).length;

  void record({
    required String performerCode,
    required int repetition,
    required KitabahMaterialMapping material,
    required bool performerConfirmedAdult,
    required bool consentConfirmed,
    bool sampleReviewedAgainstReference = false,
    required HandLandmarkAssessment assessment,
  }) {
    if (!kDebugMode) {
      throw StateError('Pengumpulan sampel hanya tersedia pada mode debug.');
    }
    if (!performerConfirmedAdult || !consentConfirmed) {
      throw ArgumentError(
        'Sampel hanya boleh dicatat dengan persetujuan peraga dewasa.',
      );
    }
    if (!performerCodes.contains(performerCode)) {
      throw ArgumentError('Gunakan kode peraga anonim P01, P02, atau P03.');
    }
    if (repetition < 1 || repetition > repetitionsPerLetter) {
      throw ArgumentError('Target pengulangan per huruf adalah 10.');
    }
    if (!assessment.hasCompleteLandmarks ||
        assessment.landmarks.any(
          (point) =>
              !point.x.isFinite || !point.y.isFinite || !point.z.isFinite,
        )) {
      throw ArgumentError('Sampel harus memuat 21 landmark valid.');
    }
    if (_samples.any(
      (sample) =>
          sample.performerCode == performerCode &&
          sample.label == material.label &&
          sample.repetition == repetition,
    )) {
      throw ArgumentError('Pengulangan sampel tersebut sudah dicatat.');
    }

    _samples.add(
      _DevelopmentLandmarkSample(
        sampleId:
            '${performerCode}_${material.label.value}_${repetition.toString().padLeft(2, '0')}',
        performerCode: performerCode,
        label: material.label,
        repetition: repetition,
        materialId: material.materialId,
        handedness: assessment.handedness,
        landmarks: List.unmodifiable(assessment.landmarks),
        reviewed: sampleReviewedAgainstReference,
      ),
    );
  }

  List<String> get missingPilotCoverage {
    return [
      for (final label in KitabahLetterLabel.values)
        if (_samples
                    .where((sample) => sample.label == label)
                    .map((sample) => sample.performerCode)
                    .toSet()
                    .length <
                pilotPerformerCount ||
            _hasPerformerBelowTarget(label))
          label.value,
    ];
  }

  bool _hasPerformerBelowTarget(KitabahLetterLabel label) {
    final completedPerformers = performerCodes.where(
      (code) => sampleCountFor(label, code) >= repetitionsPerLetter,
    );
    return completedPerformers.length < pilotPerformerCount;
  }

  String exportDerivedSamples() => jsonEncode({
    'schema_version': 1,
    'data_type': 'mediapipe_hand_landmarks',
    'samples': _samples.map((sample) => sample.toJson()).toList(),
  });

  void clear() => _samples.clear();
}

class _DevelopmentLandmarkSample {
  const _DevelopmentLandmarkSample({
    required this.sampleId,
    required this.performerCode,
    required this.label,
    required this.repetition,
    required this.materialId,
    required this.handedness,
    required this.landmarks,
    required this.reviewed,
  });

  final String sampleId;
  final String performerCode;
  final KitabahLetterLabel label;
  final int repetition;
  final int materialId;
  final String? handedness;
  final List<HandLandmarkPoint> landmarks;
  final bool reviewed;

  Map<String, Object?> toJson() => {
    'sample_id': sampleId,
    'performer_code': performerCode,
    'performer_id': performerCode,
    'label': label.value,
    'repetition': repetition,
    'material_id': materialId,
    'handedness': handedness,
    'source': 'real',
    'is_synthetic': false,
    'reviewed': reviewed,
    'landmarks': [
      for (final point in landmarks) {'x': point.x, 'y': point.y, 'z': point.z},
    ],
  };
}
