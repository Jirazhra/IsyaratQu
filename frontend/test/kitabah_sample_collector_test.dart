import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';
import 'package:isyaratqu_frontend/app/practice/hand_landmark_assessor.dart';
import 'package:isyaratqu_frontend/app/practice/kitabah_sample_collector.dart';

void main() {
  group('KitabahMaterialMapping', () {
    test('accepts only exact published API letter mappings', () {
      final mapping = _mapping(31, 'ب');

      expect(mapping.materialId, 31);
      expect(mapping.label, KitabahLetterLabel.ba);
      expect(
        KitabahLetterLabelName.fromArabicText(' ب '),
        KitabahLetterLabel.ba,
      );
      expect(KitabahLetterLabelName.fromArabicText('بَ'), isNull);
      final verifiedCharacters = {
        'ا': KitabahLetterLabel.alif,
        'ب': KitabahLetterLabel.ba,
        'ت': KitabahLetterLabel.ta,
        'ج': KitabahLetterLabel.jim,
        'د': KitabahLetterLabel.dal,
      };
      for (final entry in verifiedCharacters.entries) {
        expect(KitabahLetterLabelName.fromArabicText(entry.key), entry.value);
      }
      expect(
        KitabahMaterialMapping.fromApi(
          category: _category(slug: 'kenali-harakat'),
          material: _material(31, 'ب'),
          detail: _detail(31, 'ب'),
        ),
        isNull,
      );
      expect(
        KitabahMaterialMapping.fromApi(
          category: _category(),
          material: _material(31, 'ب', categoryId: 8),
          detail: _detail(31, 'ب', categoryId: 8),
        ),
        isNull,
      );
      expect(
        KitabahMaterialMapping.fromApi(
          category: _category(),
          material: _material(31, 'ب'),
          detail: _detail(32, 'ب'),
        ),
        isNull,
      );
    });

    test(
      'maps every base hijaiyah character and keeps both Ha classes apart',
      () {
        const characters = <String>[
          'ا',
          'ب',
          'ت',
          'ث',
          'ج',
          'ح',
          'خ',
          'د',
          'ذ',
          'ر',
          'ز',
          'س',
          'ش',
          'ص',
          'ض',
          'ط',
          'ظ',
          'ع',
          'غ',
          'ف',
          'ق',
          'ك',
          'ل',
          'م',
          'ن',
          'و',
          'ه',
          'ي',
        ];
        const materialIds = <int>[
          60,
          61,
          62,
          71,
          63,
          72,
          73,
          64,
          74,
          75,
          76,
          77,
          78,
          79,
          80,
          81,
          82,
          83,
          84,
          85,
          86,
          87,
          88,
          89,
          90,
          91,
          92,
          93,
        ];
        final labels = characters
            .map(KitabahLetterLabelName.fromArabicText)
            .toList(growable: false);

        expect(labels, hasLength(28));
        expect(labels.toSet(), KitabahLetterLabel.values.toSet());
        expect(labels[5], KitabahLetterLabel.haHah);
        expect(labels[26], KitabahLetterLabel.haHeh);
        expect(labels[5], isNot(labels[26]));
        expect(KitabahLetterLabelName.fromArabicText('ى'), isNull);
        expect(KitabahLetterLabelName.fromArabicText('ء'), isNull);

      const category = LearningCategory(
        id: 12,
        name: 'Kenali Huruf',
        slug: 'kenali-huruf',
        displayOrder: 1,
        publishedMaterialCount: 32,
      );
        for (var index = 0; index < characters.length; index++) {
          final materialId = materialIds[index];
          final mapping = KitabahMaterialMapping.fromApi(
          category: category,
          material: _material(materialId, characters[index], categoryId: 12),
          detail: _detail(materialId, characters[index], categoryId: 12),
          );
          expect(mapping?.label, labels[index]);
          expect(mapping?.materialId, materialId);
        }
      },
    );
  });

  group('DevelopmentLandmarkSampleCollector', () {
    test('requires adult confirmation and explicit consent', () {
      final collector = DevelopmentLandmarkSampleCollector();
      final mapping = _mapping(1, 'ا');

      expect(
        () => collector.record(
          performerCode: 'P01',
          repetition: 1,
          material: mapping,
          performerConfirmedAdult: false,
          consentConfirmed: true,
          assessment: _assessment(),
        ),
        throwsArgumentError,
      );
      expect(
        () => collector.record(
          performerCode: 'P01',
          repetition: 1,
          material: mapping,
          performerConfirmedAdult: true,
          consentConfirmed: false,
          assessment: _assessment(),
        ),
        throwsArgumentError,
      );
      expect(collector.sampleCount, 0);
    });

    test('rejects invalid or incomplete landmark sets', () {
      final collector = DevelopmentLandmarkSampleCollector();

      expect(
        () => collector.record(
          performerCode: 'P01',
          repetition: 1,
          material: _mapping(1, 'ب'),
          performerConfirmedAdult: true,
          consentConfirmed: true,
          assessment: const HandLandmarkAssessment(
            handDetected: true,
            landmarks: [],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => collector.record(
          performerCode: 'P01',
          repetition: 1,
          material: _mapping(1, 'ب'),
          performerConfirmedAdult: true,
          consentConfirmed: true,
          assessment: HandLandmarkAssessment(
            handDetected: true,
            landmarks: [
              ..._landmarks().take(20),
              const HandLandmarkPoint(x: double.nan, y: 0, z: 0),
            ],
          ),
        ),
        throwsArgumentError,
      );
      expect(collector.sampleCount, 0);
    });

    test('enforces the repetition limit and prevents duplicate attempts', () {
      final collector = DevelopmentLandmarkSampleCollector();
      final mapping = _mapping(1, 'ت');

      for (var repetition = 1; repetition <= 10; repetition++) {
        _record(collector, mapping, performer: 'P01', repetition: repetition);
      }
      expect(collector.sampleCountFor(KitabahLetterLabel.ta, 'P01'), 10);
      expect(
        () => _record(collector, mapping, performer: 'P01', repetition: 11),
        throwsArgumentError,
      );
      expect(
        () => _record(collector, mapping, performer: 'P01', repetition: 10),
        throwsArgumentError,
      );
      expect(collector.sampleCount, 10);
      expect(
        () => collector.record(
          performerCode: 'P04',
          repetition: 1,
          material: mapping,
          performerConfirmedAdult: true,
          consentConfirmed: true,
          assessment: _assessment(),
        ),
        throwsArgumentError,
      );
    });

    test('keeps label and anonymous performer counts separate', () {
      final collector = DevelopmentLandmarkSampleCollector();
      _record(collector, _mapping(1, 'ا'), performer: 'P01', repetition: 1);
      _record(collector, _mapping(2, 'ا'), performer: 'P02', repetition: 1);
      _record(collector, _mapping(3, 'ب'), performer: 'P01', repetition: 1);

      expect(collector.sampleCountFor(KitabahLetterLabel.alif, 'P01'), 1);
      expect(collector.sampleCountFor(KitabahLetterLabel.alif, 'P02'), 1);
      expect(collector.sampleCountFor(KitabahLetterLabel.ba, 'P01'), 1);
      expect(collector.sampleCountFor(KitabahLetterLabel.ba, 'P02'), 0);
      expect(collector.sampleCountForLabel(KitabahLetterLabel.alif), 2);
    });

    test('exports derived landmarks and the verified material ID only', () {
      final collector = DevelopmentLandmarkSampleCollector();
      _record(collector, _mapping(42, 'ج'), performer: 'P03', repetition: 1);
      final export = jsonDecode(collector.exportDerivedSamples()) as Map;
      final sample = (export['samples'] as List).single as Map;

      expect(collector.sampleCount, 1);
      expect(sample['performer_code'], 'P03');
      expect(sample['performer_id'], 'P03');
      expect(sample['sample_id'], 'P03_jim_01');
      expect(sample['label'], 'jim');
      expect(sample['material_id'], 42);
      expect(sample['repetition'], 1);
      expect(sample['landmarks'], hasLength(21));
      expect(sample['source'], 'real');
      expect(sample['is_synthetic'], isFalse);
      expect(sample['reviewed'], isFalse);
      expect(sample.containsKey('pixels'), isFalse);
    });

    test('exports whether a sample was checked against its reference', () {
      final collector = DevelopmentLandmarkSampleCollector();
      collector.record(
        performerCode: 'P01',
        repetition: 1,
        material: _mapping(42, '\u062c'),
        performerConfirmedAdult: true,
        consentConfirmed: true,
        sampleReviewedAgainstReference: true,
        assessment: _assessment(),
      );
      final sample =
          ((jsonDecode(collector.exportDerivedSamples()) as Map)['samples']
                      as List)
                  .single
              as Map;

      expect(sample['reviewed'], isTrue);
      expect(collector.reviewedSampleCount, 1);
    });

    test('delete clears data held in memory and next export is empty', () {
      final collector = DevelopmentLandmarkSampleCollector();
      _record(collector, _mapping(9, 'د'), performer: 'P01', repetition: 1);
      collector.clear();

      expect(collector.sampleCount, 0);
      expect(
        (jsonDecode(collector.exportDerivedSamples()) as Map)['samples'],
        isEmpty,
      );
    });
  });
}

void _record(
  DevelopmentLandmarkSampleCollector collector,
  KitabahMaterialMapping material, {
  required String performer,
  required int repetition,
}) {
  collector.record(
    performerCode: performer,
    repetition: repetition,
    material: material,
    performerConfirmedAdult: true,
    consentConfirmed: true,
    assessment: _assessment(),
  );
}

HandLandmarkAssessment _assessment() => HandLandmarkAssessment(
  handDetected: true,
  landmarks: _landmarks(),
  handedness: 'Right',
);

List<HandLandmarkPoint> _landmarks() => List.generate(
  21,
  (index) => HandLandmarkPoint(x: index / 21, y: index / 21, z: 0),
  growable: false,
);

KitabahMaterialMapping _mapping(int id, String arabicText) {
  final material = _material(id, arabicText);
  final mapping = KitabahMaterialMapping.fromApi(
    category: _category(),
    material: material,
    detail: _detail(id, arabicText),
  );
  if (mapping == null) throw StateError('Invalid collector test fixture.');
  return mapping;
}

LearningCategory _category({String slug = 'kenali-huruf'}) => LearningCategory(
  id: 7,
  name: 'Kenali Huruf',
  slug: slug,
  displayOrder: 1,
  publishedMaterialCount: 5,
);

LearningMaterial _material(int id, String arabicText, {int categoryId = 7}) =>
    LearningMaterial(
      id: id,
      categoryId: categoryId,
      title: 'Materi uji',
      arabicText: arabicText,
      displayOrder: id,
    );

LearningMaterialDetail _detail(
  int id,
  String arabicText, {
  int categoryId = 7,
}) => LearningMaterialDetail(
  material: _material(id, arabicText, categoryId: categoryId),
  media: const [],
);
