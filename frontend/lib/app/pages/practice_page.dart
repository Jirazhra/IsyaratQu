import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_button.dart';
import '../authenticated_video_preview.dart';
import '../learning/learning_api.dart';
import '../practice/hand_landmark_assessor.dart';
import '../practice/kitabah_demo_dataset.dart';
import '../practice/kitabah_dataset_export.dart';
import '../practice/kitabah_random_forest.dart';
import '../practice/kitabah_sample_collector.dart';
import '../practice/practice_camera.dart';

class PracticePageHeader extends StatelessWidget {
  const PracticePageHeader({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
          label: const Text('Kembali ke Materi'),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Yuk, Latihan Isyarat!',
          style: textTheme.headlineLarge?.copyWith(
            fontSize: 42,
            color: AppColors.secondaryHeading,
          ),
        ),
        Text(
          'Lihat contohnya, lalu tirukan dengan tanganmu.',
          style: textTheme.titleMedium?.copyWith(color: AppColors.bodyText),
        ),
      ],
    );
  }
}

class PracticePage extends StatefulWidget {
  const PracticePage({
    super.key,
    required this.api,
    required this.onBack,
    this.materialId,
    PracticeCamera Function()? cameraFactory,
  }) : cameraFactory = cameraFactory ?? createPracticeCamera;

  final LearningApi api;
  final VoidCallback onBack;
  final int? materialId;
  final PracticeCamera Function() cameraFactory;

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  late Future<LearningMaterialDetail?> _detailFuture;
  late final PracticeCamera _camera;
  PracticeSession? _session;
  bool _starting = false;
  bool _ending = false;
  bool _cameraActive = false;
  PracticeCameraFailure? _cameraFailure;
  String? _actionError;
  // Landmark hanya menunjukkan posisi tangan, bukan kecocokan huruf.
  Timer? _landmarkTimer;
  HandLandmarkAssessor? _landmarkAssessor;
  HandLandmarkAssessment? _landmarkResult;
  bool _landmarkLoading = false;
  bool _landmarkBusy = false;
  int _landmarkRevision = 0;
  String? _landmarkError;
  KitabahRandomForest? _kitabahClassifier;
  bool _classifierLoading = false;
  String? _classifierError;
  KitabahLetterLabel? _classifierTarget;
  KitabahPrototypeAssessment? _prototypeAssessment;
  final KitabahPredictionStabilizer _predictionStabilizer =
      KitabahPredictionStabilizer();
  bool _demoModeEnabled = false;
  KitabahDemoState _demoState = KitabahDemoState.notAssessable;
  KitabahLetterLabel _demoTarget = KitabahLetterLabel.alif;
  KitabahLetterLabel _demoOtherClass = KitabahLetterLabel.ba;

  final DevelopmentLandmarkSampleCollector _sampleCollector =
      DevelopmentLandmarkSampleCollector();
  Future<_VerifiedKitabahMaterials>? _debugMaterialsFuture;
  KitabahMaterialMapping? _selectedDebugMaterial;
  String _debugPerformerCode = 'P01';
  bool _debugAdultConfirmed = false;
  bool _debugConsentConfirmed = false;
  bool _sampleReviewedAgainstReference = false;
  bool _collectionCameraOnly = false;
  bool _collectingSample = false;
  bool _sampleResetRequired = false;
  bool _sampleResetSeen = false;
  int _missingHandFrames = 0;
  String? _collectionMessage;
  bool _collectionMessageIsError = false;

  int _materialRevision = 0;
  int _mediaRetryAttempt = 0;

  @override
  void initState() {
    super.initState();
    _camera = widget.cameraFactory();
    _detailFuture = _loadMaterial();
    if (widget.materialId != null) {
      _debugMaterialsFuture = _loadVerifiedKitabahMaterials();
    }
  }

  @override
  void didUpdateWidget(covariant PracticePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.materialId == widget.materialId) return;

    _materialRevision++;
    final session = _session;
    final shouldEndSession = session != null && !_ending;
    _session = null;
    _cameraActive = false;
    _collectionCameraOnly = false;
    _starting = false;
    _ending = false;
    _cameraFailure = null;
    _actionError = null;
    _mediaRetryAttempt = 0;
    _demoModeEnabled = false;
    _demoState = KitabahDemoState.notAssessable;
    _demoTarget = KitabahLetterLabel.alif;
    _demoOtherClass = KitabahLetterLabel.ba;
    _kitabahClassifier = null;
    _classifierLoading = false;
    _classifierError = null;
    _classifierTarget = null;
    _prototypeAssessment = null;
    _predictionStabilizer.reset();
    _detailFuture = _loadMaterial();
    _debugMaterialsFuture = widget.materialId != null
        ? _loadVerifiedKitabahMaterials()
        : null;
    unawaited(_stopHandLandmarkAssessment());
    unawaited(_camera.stop());
    if (session != null && shouldEndSession) {
      unawaited(oldWidget.api.endPracticeSession(session.id));
    }
  }

  Future<LearningMaterialDetail?> _loadMaterial() async {
    final materialId = widget.materialId;
    if (materialId == null) return null;
    return widget.api.getMaterialDetail(materialId);
  }

  void _retryMaterial() {
    setState(() {
      _detailFuture = _loadMaterial();
    });
  }

  Future<void> _startPractice(LearningMaterialDetail detail) async {
    if (_starting || _cameraActive || _supportedMedia(detail.media).isEmpty) {
      return;
    }
    final materialRevision = _materialRevision;
    setState(() {
      _starting = true;
      _cameraFailure = null;
      _actionError = null;
    });
    try {
      await _camera.start();
      final session =
          _session ?? await widget.api.startPracticeSession(detail.material.id);
      if (!mounted || materialRevision != _materialRevision) {
        unawaited(_camera.stop());
        unawaited(widget.api.endPracticeSession(session.id));
        return;
      }
      setState(() {
        _session = session;
        _cameraActive = true;
      });
      if (_isStaticImageMaterial(detail)) {
        unawaited(_startHandLandmarkAssessment());
      }
    } on PracticeCameraException catch (error) {
      await _camera.stop();
      if (mounted && materialRevision == _materialRevision) {
        setState(() => _cameraFailure = error.failure);
      }
    } on Object catch (error) {
      await _camera.stop();
      if (mounted && materialRevision == _materialRevision) {
        setState(() => _actionError = _messageFor(error));
      }
    } finally {
      if (mounted && materialRevision == _materialRevision) {
        setState(() => _starting = false);
      }
    }
  }

  Future<void> _startCollectorCamera() async {
    if (!kDebugMode || _starting || _cameraActive) return;
    if (_session != null) {
      _setCollectionMessage(
        'Selesaikan sesi latihan yang sedang aktif sebelum mengumpulkan data.',
        isError: true,
      );
      return;
    }
    if (!_camera.supportsFrameCapture) {
      setState(() {
        _landmarkError = 'Pengambilan frame tidak didukung pada perangkat ini.';
        _collectionMessage = _landmarkError;
        _collectionMessageIsError = true;
      });
      return;
    }

    setState(() {
      _starting = true;
      _cameraFailure = null;
      _actionError = null;
      _collectionMessage = null;
    });
    try {
      await _camera.start();
      if (!mounted) {
        await _camera.stop();
        return;
      }
      setState(() {
        _cameraActive = true;
        _collectionCameraOnly = true;
      });
      await _startHandLandmarkAssessment();
    } on PracticeCameraException catch (error) {
      await _camera.stop();
      if (mounted) {
        setState(() {
          _cameraFailure = error.failure;
          _collectionMessage = _cameraFailureMessage(error.failure);
          _collectionMessageIsError = true;
        });
      }
    } on Object catch (error) {
      await _camera.stop();
      if (mounted) {
        setState(() {
          _collectionMessage = _collectionErrorFor(error);
          _collectionMessageIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<_VerifiedKitabahMaterials> _loadVerifiedKitabahMaterials() async {
    try {
      final categories = await widget.api.getCategories();
      final matches = categories
          .where((category) => category.slug == 'kenali-huruf')
          .toList(growable: false);
      if (matches.length != 1) {
        throw const LearningApiException(
          'Kategori Kenali Huruf tidak tersedia atau tidak unik di API.',
        );
      }

      final category = matches.single;
      final materials = await widget.api.getMaterials(category.id);
      final candidates = materials
          .where(
            (material) =>
                material.categoryId == category.id &&
                KitabahLetterLabelName.fromArabicText(material.arabicText) !=
                    null,
          )
          .toList(growable: false);
      final details = await Future.wait(
        candidates.map((material) => widget.api.getMaterialDetail(material.id)),
      );
      final mappings = <KitabahMaterialMapping>[];
      for (var index = 0; index < candidates.length; index++) {
        final mapping = KitabahMaterialMapping.fromApi(
          category: category,
          material: candidates[index],
          detail: details[index],
        );
        if (mapping != null) mappings.add(mapping);
      }

      final mappingsByLabel =
          <KitabahLetterLabel, List<KitabahMaterialMapping>>{
            for (final label in KitabahLetterLabel.values)
              label: mappings
                  .where((mapping) => mapping.label == label)
                  .toList(),
          };
      final uniqueMappings = <KitabahMaterialMapping>[];
      final ambiguousIds = <KitabahLetterLabel, List<int>>{};
      for (final entry in mappingsByLabel.entries) {
        if (entry.value.length == 1) {
          uniqueMappings.add(entry.value.single);
        } else if (entry.value.length > 1) {
          ambiguousIds[entry.key] = entry.value
              .map((mapping) => mapping.materialId)
              .toList(growable: false);
        }
      }

      return _VerifiedKitabahMaterials(
        mappings: uniqueMappings,
        ambiguousMaterialIds: ambiguousIds,
      );
    } on Object catch (error) {
      return _VerifiedKitabahMaterials(
        mappings: const [],
        ambiguousMaterialIds: const {},
        errorMessage: error is LearningApiException
            ? error.message
            : 'Pemetaan materi dari API gagal dimuat.',
      );
    }
  }

  void _retryDebugMaterials() {
    setState(() {
      _selectedDebugMaterial = null;
      _debugMaterialsFuture = _loadVerifiedKitabahMaterials();
    });
  }

  Future<void> _captureDebugSample() async {
    final material = _selectedDebugMaterial;
    if (!kDebugMode || _collectingSample) return;
    if (!_debugAdultConfirmed || !_debugConsentConfirmed) {
      _setCollectionMessage(
        'Konfirmasi usia dewasa dan persetujuan peraga diperlukan.',
        isError: true,
      );
      return;
    }
    if (!_collectionCameraOnly || !_cameraActive) {
      _setCollectionMessage(
        'Aktifkan kamera melalui Kolektor Landmark terlebih dahulu.',
        isError: true,
      );
      return;
    }
    if (material == null) {
      _setCollectionMessage(
        'Pilih pemetaan materi yang terverifikasi.',
        isError: true,
      );
      return;
    }
    if (_sampleResetRequired && !_sampleResetSeen) {
      _setCollectionMessage(
        'Turunkan tangan hingga tidak terdeteksi, lalu mulai peragaan baru.',
        isError: true,
      );
      return;
    }
    final repetition =
        _sampleCollector.sampleCountFor(material.label, _debugPerformerCode) +
        1;
    if (repetition > DevelopmentLandmarkSampleCollector.repetitionsPerLetter) {
      _setCollectionMessage(
        'Target 10 sampel untuk peraga dan huruf ini tercapai.',
      );
      return;
    }

    final assessor = _landmarkAssessor;
    if (assessor == null || _landmarkBusy) {
      _setCollectionMessage(
        _landmarkError ?? 'Penyiapan deteksi tangan belum selesai.',
        isError: true,
      );
      return;
    }

    setState(() {
      _collectingSample = true;
      _collectionMessage = null;
    });
    _landmarkBusy = true;
    try {
      final frame = await _camera.captureFrame();
      if (!mounted) return;
      if (frame == null) {
        _setCollectionMessage(
          'Frame kamera belum dapat diambil.',
          isError: true,
        );
        return;
      }
      final assessment = await assessor.detect(frame);
      if (!assessment.hasCompleteLandmarks) {
        _setCollectionMessage(
          'Sampel ditolak: 21 landmark belum lengkap.',
          isError: true,
        );
        return;
      }

      _sampleCollector.record(
        performerCode: _debugPerformerCode,
        repetition: repetition,
        material: material,
        performerConfirmedAdult: _debugAdultConfirmed,
        consentConfirmed: _debugConsentConfirmed,
        sampleReviewedAgainstReference: _sampleReviewedAgainstReference,
        assessment: assessment,
      );
      setState(() {
        _landmarkResult = assessment;
        _sampleResetRequired = true;
        _sampleResetSeen = false;
        _missingHandFrames = 0;
        _sampleReviewedAgainstReference = false;
        _collectionMessage =
            'Sampel ${material.label.displayName} ke-$repetition untuk $_debugPerformerCode tersimpan sementara.';
        _collectionMessageIsError = false;
      });
    } on Object catch (error) {
      _setCollectionMessage(_collectionErrorFor(error), isError: true);
    } finally {
      _landmarkBusy = false;
      if (mounted) setState(() => _collectingSample = false);
    }
  }

  void _applyLandmarkResult(HandLandmarkAssessment result) {
    _landmarkResult = result;
    if (!result.hasCompleteLandmarks) {
      _prototypeAssessment = _predictionStabilizer.add(null, _classifierTarget);
    } else {
      final prediction = _kitabahClassifier?.predictLandmarks(result.landmarks);
      _prototypeAssessment = _predictionStabilizer.add(
        prediction,
        _classifierTarget,
      );
    }
    if (_sampleResetRequired && !_sampleResetSeen) {
      if (result.handDetected) {
        _missingHandFrames = 0;
      } else {
        _missingHandFrames++;
        if (_missingHandFrames >= 3) _sampleResetSeen = true;
      }
    }
  }

  void _setCollectionMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _collectionMessage = message;
      _collectionMessageIsError = isError;
    });
  }

  Future<void> _deleteDebugDataset() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus dataset sementara?'),
        content: Text(
          '${_sampleCollector.sampleCount} sampel landmark di memori akan dihapus. Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus Dataset'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() {
      _sampleCollector.clear();
      _sampleResetRequired = false;
      _sampleResetSeen = false;
      _missingHandFrames = 0;
      _collectionMessage = 'Dataset sementara telah dihapus.';
      _collectionMessageIsError = false;
    });
  }

  Future<void> _exportDebugDataset() async {
    if (_sampleCollector.sampleCount == 0) return;
    try {
      final mappingFuture = _debugMaterialsFuture;
      if (mappingFuture == null) {
        throw StateError('Pemetaan materi terverifikasi belum dimuat.');
      }
      final mappingData = await mappingFuture;
      if (mappingData.errorMessage != null) {
        throw StateError(mappingData.errorMessage!);
      }
      final verifiedIds = <KitabahLetterLabel, Set<int>>{
        for (final label in KitabahLetterLabel.values)
          label: mappingData.mappings
              .where((mapping) => mapping.label == label)
              .map((mapping) => mapping.materialId)
              .toSet(),
      };
      final rawJson = _sampleCollector.exportDerivedSamples();
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      final dataset = KitabahDemoDataset.fromCollectorJson(
        rawJson,
        verifiedMaterialIds: verifiedIds,
      );
      final augmented = dataset.augmentRealSamples();
      downloadKitabahDatasetJson(
        jsonEncode({
          ...decoded,
          'samples': [
            ...decoded['samples'] as List,
            for (final sample in augmented) sample.toJson(),
          ],
          'dataset_report': dataset.report(augmented: augmented),
        }),
      );
      _setCollectionMessage(
        'Ekspor dimulai. ${dataset.samples.length} sampel nyata dan ${augmented.length} augmentasi. Simpan berkas secara manual.',
      );
    } on Object catch (error) {
      _setCollectionMessage(_collectionErrorFor(error), isError: true);
    }
  }

  String _collectionErrorFor(Object error) => error is ArgumentError
      ? error.message?.toString() ?? 'Data sampel tidak valid.'
      : 'Operasi kolektor gagal. Periksa kamera atau coba lagi.';

  Future<void> _stopCamera() async {
    await _stopHandLandmarkAssessment();
    await _camera.stop();
    if (mounted) {
      setState(() {
        _cameraActive = false;
        _collectionCameraOnly = false;
        _landmarkResult = null;
        _prototypeAssessment = null;
        _predictionStabilizer.reset();
        _demoState = KitabahDemoState.notAssessable;
        _sampleResetRequired = false;
        _sampleResetSeen = false;
        _missingHandFrames = 0;
      });
    }
  }

  String _cameraFailureMessage(PracticeCameraFailure failure) =>
      switch (failure) {
        PracticeCameraFailure.denied =>
          'Kamera belum diizinkan. Berikan izin kamera di browser.',
        PracticeCameraFailure.unavailable =>
          'Kamera tidak tersedia pada perangkat ini.',
        PracticeCameraFailure.busy => 'Kamera sedang digunakan aplikasi lain.',
        PracticeCameraFailure.unknown => 'Kamera tidak dapat diaktifkan.',
      };

  bool _isStaticImageMaterial(LearningMaterialDetail detail) {
    final hasImage = detail.media.any((item) => item.mediaType == 'image');
    return hasImage;
  }

  Future<void> _startHandLandmarkAssessment() async {
    if (!_camera.supportsFrameCapture) {
      if (mounted) {
        setState(() {
          _landmarkError = 'Deteksi tangan belum didukung pada perangkat ini.';
        });
      }
      return;
    }

    if (_landmarkAssessor != null || _landmarkLoading) return;

    final revision = ++_landmarkRevision;

    setState(() {
      _landmarkLoading = true;
      _landmarkResult = null;
      _landmarkError = null;
      _kitabahClassifier = null;
      _classifierTarget = null;
      _prototypeAssessment = null;
      _classifierError = null;
      _predictionStabilizer.reset();
    });

    try {
      final assessor = await HandLandmarkAssessor.create();

      // Jangan memasang model jika kamera/halaman sudah dihentikan
      // ketika model sedang disiapkan.
      if (!mounted || !_cameraActive || revision != _landmarkRevision) {
        await assessor.dispose();
        return;
      }

      _landmarkAssessor = assessor;
      _landmarkTimer?.cancel();
      _landmarkTimer = Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => unawaited(_assessHandLandmarkFrame(revision)),
      );
      unawaited(_loadPrototypeClassifier(revision));
    } catch (_) {
      if (mounted && revision == _landmarkRevision) {
        setState(() {
          _landmarkError = 'Pengenalan tangan belum dapat dijalankan.';
        });
      }
    } finally {
      if (mounted && revision == _landmarkRevision) {
        setState(() => _landmarkLoading = false);
      }
    }
  }

  Future<void> _loadPrototypeClassifier(int revision) async {
    if (!mounted || !_cameraActive || revision != _landmarkRevision) return;
    setState(() {
      _classifierLoading = true;
      _classifierError = null;
    });
    try {
      final classifier = await KitabahRandomForest.load();
      final mappingsFuture = _debugMaterialsFuture;
      final mappingData = await mappingsFuture;
      if (!mounted || !_cameraActive || revision != _landmarkRevision) return;
      if (mappingData == null || mappingData.errorMessage != null) {
        throw StateError(
          mappingData?.errorMessage ?? 'Pemetaan materi belum tersedia.',
        );
      }
      final matches = mappingData.mappings
          .where((mapping) => mapping.materialId == widget.materialId)
          .toList(growable: false);
      if (matches.length != 1) {
        throw StateError(
          'Pengenalan prototipe belum tersedia untuk materi ini karena kelasnya belum didukung atau pemetaannya tidak unik.',
        );
      }
      setState(() {
        _kitabahClassifier = classifier;
        _classifierTarget = matches.single.label;
        _classifierError = null;
      });
    } on Object catch (error) {
      if (mounted && _cameraActive && revision == _landmarkRevision) {
        setState(() {
          _kitabahClassifier = null;
          _classifierTarget = null;
          _classifierError = error is StateError
              ? error.message.toString()
              : 'Prototype classifier belum dapat dimuat.';
          _prototypeAssessment = null;
          _predictionStabilizer.reset();
        });
      }
    } finally {
      if (mounted && _cameraActive && revision == _landmarkRevision) {
        setState(() => _classifierLoading = false);
      }
    }
  }

  Future<void> _assessHandLandmarkFrame(int revision) async {
    final assessor = _landmarkAssessor;

    if (!_cameraActive ||
        assessor == null ||
        _landmarkBusy ||
        revision != _landmarkRevision) {
      return;
    }

    _landmarkBusy = true;

    try {
      final frame = await _camera.captureFrame();

      if (!mounted || !_cameraActive || revision != _landmarkRevision) {
        return;
      }

      if (frame == null) {
        setState(() {
          _applyLandmarkResult(
            const HandLandmarkAssessment(handDetected: false, landmarks: []),
          );
        });
        return;
      }

      final result = await assessor.detect(frame);

      if (!mounted || !_cameraActive || revision != _landmarkRevision) {
        return;
      }

      setState(() {
        _applyLandmarkResult(result);
        _landmarkError = null;
      });
    } catch (_) {
      if (mounted && _cameraActive && revision == _landmarkRevision) {
        setState(() {
          _landmarkError = 'Terjadi kendala saat membaca posisi tangan.';
          _prototypeAssessment = _predictionStabilizer.add(
            null,
            _classifierTarget,
          );
        });
      }
    } finally {
      _landmarkBusy = false;
    }
  }

  Future<void> _stopHandLandmarkAssessment({bool updateUi = true}) async {
    _landmarkRevision++;
    _landmarkTimer?.cancel();
    _landmarkTimer = null;

    // Tunggu pembacaan frame selesai sebelum model dilepas.
    while (_landmarkBusy) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    final assessor = _landmarkAssessor;
    _landmarkAssessor = null;

    if (assessor != null) {
      await assessor.dispose();
    }

    if (updateUi && mounted) {
      setState(() {
        _landmarkLoading = false;
        _landmarkResult = null;
        _landmarkError = null;
        _classifierLoading = false;
        _kitabahClassifier = null;
        _classifierTarget = null;
        _prototypeAssessment = null;
        _predictionStabilizer.reset();
      });
    }
  }

  Widget _handLandmarkFeedback({
    required bool cameraActive,
    required bool detectorEnabled,
  }) {
    final result = _landmarkResult;
    final detectionStatus = !cameraActive
        ? 'Kamera belum diaktifkan'
        : !detectorEnabled
        ? 'Deteksi tangan belum tersedia untuk materi ini'
        : _landmarkLoading
        ? 'Menyiapkan deteksi tangan'
        : _landmarkError != null
        ? 'Deteksi belum tersedia'
        : result == null
        ? 'Menunggu pembacaan kamera'
        : !result.handDetected
        ? 'Tangan belum terdeteksi'
        : 'Tangan berhasil terdeteksi';
    final detectionDescription = !cameraActive
        ? 'Aktifkan kamera untuk memeriksa keberadaan tangan.'
        : !detectorEnabled
        ? 'Deteksi landmark belum digunakan untuk jenis media materi ini.'
        : _landmarkLoading
        ? 'Kamera sedang disiapkan.'
        : _landmarkError ??
              (result == null
                  ? 'Menunggu hasil pembacaan dari kamera.'
                  : result.handDetected
                  ? 'Posisi tangan terbaca. Ini bukan penilaian bentuk huruf.'
                  : 'Arahkan tangan ke kamera dengan pencahayaan yang cukup.');
    final detectionIcon = !cameraActive
        ? Icons.videocam_outlined
        : _landmarkLoading
        ? Icons.hourglass_top_rounded
        : _landmarkError != null
        ? Icons.warning_amber_rounded
        : result?.handDetected == true
        ? Icons.back_hand_outlined
        : Icons.info_outline_rounded;
    final hasCurrentResult =
        cameraActive &&
        detectorEnabled &&
        result != null &&
        _landmarkError == null;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      key: const ValueKey('hand-landmark-feedback'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PracticeStatusCard(
          key: const ValueKey('practice-hand-detection'),
          icon: detectionIcon,
          title: detectionStatus,
          description: detectionDescription,
          child: hasCurrentResult
              ? Wrap(
                  spacing: AppSpacing.medium,
                  runSpacing: AppSpacing.extraSmall,
                  children: [
                    Text('Landmark terbaca: ${result.landmarks.length}/21'),
                    if (result.handDetected && result.handedness != null)
                      Text('Jenis tangan: ${result.handedness}'),
                  ],
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        _prototypeStatusCard(textTheme),
      ],
    );
  }

  Widget _prototypeStatusCard(TextTheme textTheme) {
    final assessment = _prototypeAssessment;
    final state = assessment?.state ?? KitabahPrototypeState.notAssessable;
    final prototypeUnavailable =
        _classifierError?.startsWith('Pengenalan prototipe belum tersedia') ??
        false;
    final color = switch (state) {
      KitabahPrototypeState.matchesTarget => AppColors.successBackground,
      KitabahPrototypeState.matchesOtherClass => AppColors.warningBackground,
      KitabahPrototypeState.notAssessable => AppColors.lightCyan,
    };
    final border = switch (state) {
      KitabahPrototypeState.matchesTarget => AppColors.leafGreen,
      KitabahPrototypeState.matchesOtherClass => AppColors.warmOrange,
      KitabahPrototypeState.notAssessable => AppColors.softBorder,
    };
    final title = switch (state) {
      KitabahPrototypeState.matchesTarget =>
        'Terbaca: ${assessment!.target.displayName} (${assessment.target.arabicCharacter})',
      KitabahPrototypeState.matchesOtherClass =>
        assessment?.predicted == null
            ? 'Prediksi belum stabil'
            : 'Terbaca: ${assessment!.predicted!.displayName} (${assessment.predicted!.arabicCharacter})',
      KitabahPrototypeState.notAssessable =>
        prototypeUnavailable
            ? 'Pengenalan prototipe belum tersedia'
            : 'Penilaian prototipe: Belum dapat dinilai',
    };
    final description = _classifierLoading
        ? 'Menyiapkan prototype eksperimental.'
        : _classifierError != null
        ? _classifierError!
        : state == KitabahPrototypeState.matchesTarget
        ? assessment!.lowConfidence
              ? 'Prediksi sementara sesuai target (prototipe eksperimental). Keyakinannya di bawah ambang model; bukan penilaian resmi atau bukti penguasaan.'
              : 'Prediksi sesuai target (prototipe eksperimental). Stabil selama minimal 3 frame; bukan penilaian resmi atau bukti penguasaan.'
        : state == KitabahPrototypeState.matchesOtherClass
        ? assessment?.predicted == null
              ? 'Pola prediksi belum stabil selama 3 frame. Tangan terdeteksi, tetapi hasil belum ditampilkan.'
              : assessment!.lowConfidence
              ? 'Prediksi sementara. Target latihan: ${assessment.target.displayName} (${assessment.target.arabicCharacter}). Keyakinannya di bawah ambang model; prototipe eksperimental.'
              : 'Target latihan: ${assessment.target.displayName} (${assessment.target.arabicCharacter}). Prediksi ini bersifat eksperimental, bukan penilaian resmi.'
        : 'Prototype eksperimental belum menghasilkan prediksi stabil. Bukan penilaian Kitabah tervalidasi.';
    return _PracticeStatusCard(
      key: const ValueKey('practice-gesture-assessment'),
      icon: state == KitabahPrototypeState.matchesTarget
          ? Icons.check_circle_outline
          : state == KitabahPrototypeState.matchesOtherClass
          ? Icons.lightbulb_outline
          : Icons.info_outline_rounded,
      title: title,
      description: description,
      titleStyle: textTheme.titleSmall,
      backgroundColor: color,
      borderColor: border,
    );
  }

  Widget _demoAssessmentPanel() {
    final assessment = KitabahDemoAssessment(
      state: _demoState,
      target: _demoTarget,
      otherClass: _demoState == KitabahDemoState.matchesOtherClass
          ? _demoOtherClass
          : null,
    );
    final background = switch (_demoState) {
      KitabahDemoState.matchesTarget => AppColors.successBackground,
      KitabahDemoState.matchesOtherClass => AppColors.warningBackground,
      KitabahDemoState.notAssessable => AppColors.lightCyan,
    };
    final outline = switch (_demoState) {
      KitabahDemoState.matchesTarget => AppColors.leafGreen,
      KitabahDemoState.matchesOtherClass => AppColors.warmOrange,
      KitabahDemoState.notAssessable => AppColors.softBorder,
    };
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.small),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile.adaptive(
              key: const ValueKey('kitabah-demo-mode-toggle'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Mode demo Kitabah'),
              subtitle: const Text(
                'Simulasi manual. Tidak membaca kamera atau mengirim hasil ke server.',
              ),
              value: _demoModeEnabled,
              onChanged: (value) => setState(() {
                _demoModeEnabled = value;
                if (!value) _demoState = KitabahDemoState.notAssessable;
              }),
            ),
            if (_demoModeEnabled) ...[
              DropdownButtonFormField<KitabahLetterLabel>(
                key: const ValueKey('kitabah-demo-target'),
                initialValue: _demoTarget,
                decoration: const InputDecoration(
                  labelText: 'Huruf target simulasi',
                ),
                items: [
                  for (final label in KitabahLetterLabel.values)
                    DropdownMenuItem(
                      value: label,
                      child: Text(label.displayName),
                    ),
                ],
                onChanged: (label) {
                  if (label == null) return;
                  setState(() {
                    _demoTarget = label;
                    if (_demoOtherClass == label) {
                      _demoOtherClass = KitabahLetterLabel.values.firstWhere(
                        (candidate) => candidate != label,
                      );
                    }
                  });
                },
              ),
              const SizedBox(height: AppSpacing.small),
              Wrap(
                spacing: AppSpacing.extraSmall,
                runSpacing: AppSpacing.extraSmall,
                children: [
                  for (final state in KitabahDemoState.values)
                    ChoiceChip(
                      key: ValueKey('kitabah-demo-${state.name}'),
                      label: Text(switch (state) {
                        KitabahDemoState.matchesTarget => 'Cocok',
                        KitabahDemoState.matchesOtherClass => 'Berbeda',
                        KitabahDemoState.notAssessable => 'Belum dinilai',
                      }),
                      selected: _demoState == state,
                      onSelected: (_) => setState(() => _demoState = state),
                    ),
                ],
              ),
              if (_demoState == KitabahDemoState.matchesOtherClass)
                DropdownButtonFormField<KitabahLetterLabel>(
                  key: const ValueKey('kitabah-demo-other-class'),
                  initialValue: _demoOtherClass,
                  decoration: const InputDecoration(
                    labelText: 'Kelas lain dalam skenario',
                  ),
                  items: [
                    for (final label in KitabahLetterLabel.values)
                      if (label != _demoTarget)
                        DropdownMenuItem(
                          value: label,
                          child: Text(label.displayName),
                        ),
                  ],
                  onChanged: (label) {
                    if (label != null) setState(() => _demoOtherClass = label);
                  },
                ),
              const SizedBox(height: AppSpacing.small),
              Semantics(
                liveRegion: true,
                child: Text(
                  '${assessment.title} · ${assessment.label}',
                  key: const ValueKey('kitabah-demo-result'),
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.darkNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(assessment.explanation, style: textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _endPractice(LearningMaterialDetail detail) async {
    final session = _session;
    if (session == null || _ending) return;
    final materialRevision = _materialRevision;
    setState(() {
      _ending = true;
      _actionError = null;
    });
    try {
      await widget.api.endPracticeSession(session.id);
      await _stopHandLandmarkAssessment();
      await _camera.stop();
      if (!mounted) return;
      setState(() {
        _cameraActive = false;
        _session = null;
        _demoState = KitabahDemoState.notAssessable;
      });
      if (materialRevision == _materialRevision) {
        await _showFinishedDialog(detail);
      }
    } on Object catch (error) {
      if (mounted && materialRevision == _materialRevision) {
        setState(() => _actionError = _messageFor(error));
      }
    } finally {
      if (mounted && materialRevision == _materialRevision) {
        setState(() => _ending = false);
      }
    }
  }

  Future<void> _showFinishedDialog(LearningMaterialDetail detail) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PracticeFinishedDialog(
        materialTitle: detail.material.title,
        onClose: () => Navigator.of(dialogContext).pop(),
        onAgain: () {
          Navigator.of(dialogContext).pop();
          unawaited(_startPractice(detail));
        },
        onBack: () {
          Navigator.of(dialogContext).pop();
          widget.onBack();
        },
      ),
    );
  }

  String _messageFor(Object error) => error is LearningApiException
      ? error.message
      : 'Sesi latihan belum dapat disimpan. Coba lagi.';

  @override
  void dispose() {
    // Saat widget dihancurkan, hentikan proses tanpa memperbarui UI.
    unawaited(_stopHandLandmarkAssessment(updateUi: false));
    unawaited(_camera.stop());

    final session = _session;
    if (session != null && !_ending) {
      unawaited(widget.api.endPracticeSession(session.id));
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LearningMaterialDetail?>(
      future: _detailFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.extraLarge),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _PracticeEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Materi latihan belum dapat dimuat.',
            message: 'Periksa koneksi lalu coba lagi.',
            actionLabel: 'Coba Lagi',
            onAction: _retryMaterial,
            onBack: widget.onBack,
          );
        }
        final detail = snapshot.data;
        if (detail == null) {
          return _PracticeEmptyState(
            icon: Icons.menu_book_outlined,
            title: 'Pilih materi sebelum mulai latihan.',
            message: 'Buka Belajar, pilih materi, lalu mulai latihan dari materi tersebut.',
            actionLabel: 'Kembali ke Belajar',
            onAction: widget.onBack,
            onBack: null,
          );
        }
        return _buildPractice(context, detail);
      },
    );
  }

  Widget _buildPractice(BuildContext context, LearningMaterialDetail detail) {
    final textTheme = Theme.of(context).textTheme;
    final material = detail.material;
    final media = _supportedMedia(detail.media);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: _MaterialBadge(material: material),
        ),
        const SizedBox(height: AppSpacing.large),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 860) {
              return Column(
                children: [
                  _examplePanel(detail, media),
                  const SizedBox(height: AppSpacing.medium),
                  _cameraPanel(detail),
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _examplePanel(detail, media)),
                  const SizedBox(width: AppSpacing.medium),
                  Expanded(child: _cameraPanel(detail)),
                ],
              ),
            );
          },
        ),
        if (kDebugMode) ...[
          const SizedBox(height: AppSpacing.medium),
          _demoAssessmentPanel(),
        ],
        const SizedBox(height: AppSpacing.medium),
        _practiceTips(),
        const SizedBox(height: AppSpacing.small),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.iceBlue,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: AppColors.sketchBlue),
                const SizedBox(width: AppSpacing.small),
                Expanded(
                  child: Text(
                    'Mode meniru: latihan ini belum menilai benar atau salahnya isyarat.',
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.secondaryHeading,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _practiceTips() {
    const tips = [
      _PracticeTip(
        icon: Icons.wb_sunny_outlined,
        label: 'Cari tempat yang terang',
        color: AppColors.sunnyGold,
      ),
      _PracticeTip(
        icon: Icons.center_focus_strong,
        label: 'Pastikan tangan terlihat',
        color: AppColors.iceBlue,
      ),
      _PracticeTip(
        icon: Icons.turn_slight_right,
        label: 'Ikuti contoh perlahan',
        color: AppColors.mintGreen,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return const Wrap(
            spacing: AppSpacing.small,
            runSpacing: AppSpacing.small,
            children: tips,
          );
        }
        return Row(
          children: [
            Expanded(child: tips[0]),
            SizedBox(width: AppSpacing.small),
            Expanded(child: tips[1]),
            SizedBox(width: AppSpacing.small),
            Expanded(child: tips[2]),
          ],
        );
      },
    );
  }

  Widget _examplePanel(
    LearningMaterialDetail detail,
    List<LearningMedia> media,
  ) {
    final material = detail.material;
    final textTheme = Theme.of(context).textTheme;
    return _PracticePanel(
      title: '1.  Lihat Contoh',
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 112),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (media.isEmpty)
                  AspectRatio(
                    aspectRatio: 1.68,
                    child: _NoExample(
                      message:
                          'Contoh isyarat untuk ${material.title} belum tersedia.',
                    ),
                  )
                else
                  for (var index = 0; index < media.length; index++) ...[
                    if (index > 0) const SizedBox(height: AppSpacing.small),
                    _practiceMediaItem(material, media[index]),
                  ],
                const SizedBox(height: AppSpacing.small),
                Text(
                  material.instruction ??
                      'Perhatikan posisi tangan pada contoh.',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.bodyText,
                  ),
                ),
                const SizedBox(height: AppSpacing.small),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton(
                    variant: AppButtonVariant.secondary,
                    label: 'Lihat Materi',
                    onPressed: widget.onBack,
                    trailingIcon: Icons.arrow_forward,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: ExcludeSemantics(child: const _PracticeMascots(height: 132)),
          ),
        ],
      ),
    );
  }

  Widget _practiceMediaItem(LearningMaterial material, LearningMedia media) {
    final content = media.mediaType == 'video'
        ? AuthenticatedVideoPreview(
            key: ValueKey('practice-video-${material.id}-${media.id}'),
            uri: widget.api.mediaUri(media),
            headers: widget.api.mediaHeaders,
            resolveStreamUri: () =>
                widget.api.getAuthorizedMediaStreamUri(media),
          )
        : Image.network(
            key: ValueKey(
              'practice-image-${material.id}-${media.id}-$_mediaRetryAttempt',
            ),
            widget.api.mediaUri(media).toString(),
            headers: widget.api.mediaHeaders,
            semanticLabel:
                media.altText ??
                media.caption ??
                'Contoh isyarat untuk ${material.title}',
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _NoExample(
              message: 'Contoh isyarat untuk ${material.title} gagal dimuat.',
              onRetry: () => setState(() => _mediaRetryAttempt++),
            ),
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(child: CircularProgressIndicator()),
          );

    return AspectRatio(
      key: ValueKey('practice-media-${material.id}-${media.id}'),
      aspectRatio: media.mediaType == 'video' ? 16 / 9 : 1.68,
      child: CustomPaint(
        foregroundPainter: _DashedBorderPainter(color: AppColors.mintGreen),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: ColoredBox(color: AppColors.lightCyan, child: content),
        ),
      ),
    );
  }

  Widget _debugDatasetCollector() {
    if (!kDebugMode) return const SizedBox.shrink();

    final mappingsFuture = _debugMaterialsFuture;
    final textTheme = Theme.of(context).textTheme;
    final selectedMaterial = _selectedDebugMaterial;
    final selectedCount = selectedMaterial == null
        ? 0
        : _sampleCollector.sampleCountFor(
            selectedMaterial.label,
            _debugPerformerCode,
          );
    final canCapture =
        _cameraActive &&
        _collectionCameraOnly &&
        _landmarkAssessor != null &&
        !_collectingSample &&
        _debugAdultConfirmed &&
        _debugConsentConfirmed &&
        selectedMaterial != null &&
        (!_sampleResetRequired || _sampleResetSeen) &&
        selectedCount < DevelopmentLandmarkSampleCollector.repetitionsPerLetter;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.large),
      child: Material(
        color: AppColors.lightCyan,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.mintGreen),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Kolektor landmark pengembang',
                style: textTheme.titleLarge?.copyWith(
                  color: AppColors.secondaryHeading,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.extraSmall),
              Text(
                'Hanya aktif pada build debug. Gunakan P01-P03 untuk peraga berbeda dan jangan masukkan nama. Data mencakup kode anonim, label, ID materi, pengulangan, jenis tangan, dan koordinat landmark. Kolektor tidak menilai ketepatan isyarat. Frame kamera tidak disimpan atau diunggah; dataset berada di memori sampai diekspor manual.',
                style: textTheme.bodySmall?.copyWith(color: AppColors.bodyText),
              ),
              const SizedBox(height: AppSpacing.small),
              if (mappingsFuture == null)
                const Text('Pemetaan materi belum dimuat.')
              else
                FutureBuilder<_VerifiedKitabahMaterials>(
                  future: mappingsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(AppSpacing.medium),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snapshot.hasError) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            snapshot.error is LearningApiException
                                ? (snapshot.error! as LearningApiException)
                                      .message
                                : 'Pemetaan materi dari API gagal dimuat.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                          TextButton.icon(
                            key: const ValueKey('debug-materials-retry'),
                            onPressed: _retryDebugMaterials,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba lagi'),
                          ),
                        ],
                      );
                    }

                    final data = snapshot.data!;
                    if (data.errorMessage != null) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data.errorMessage!,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                          TextButton.icon(
                            key: const ValueKey('debug-materials-retry'),
                            onPressed: _retryDebugMaterials,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba lagi'),
                          ),
                        ],
                      );
                    }
                    final menuItems = data.mappings
                        .map(
                          (mapping) => DropdownMenuItem<KitabahMaterialMapping>(
                            value: mapping,
                            child: Text(
                              '${mapping.label.displayName} · ${mapping.title} · ID ${mapping.materialId}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (menuItems.isEmpty)
                          Text(
                            'Belum ada materi published dengan pemetaan huruf yang dapat diverifikasi dari API.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.bodyText,
                            ),
                          )
                        else
                          DropdownButtonFormField<KitabahMaterialMapping>(
                            initialValue: _selectedDebugMaterial,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Materi dan ID terverifikasi',
                              border: OutlineInputBorder(),
                            ),
                            items: menuItems,
                            onChanged: (value) => setState(() {
                              _selectedDebugMaterial = value;
                              _collectionMessage = null;
                            }),
                          ),
                        if (data.ambiguousMaterialIds.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.extraSmall),
                          for (final entry in data.ambiguousMaterialIds.entries)
                            Text(
                              'Pemetaan ${entry.key.value} ambigu; ID ${entry.value.join(', ')} tidak dapat dipilih.',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                        ],
                        for (final label in KitabahLetterLabel.values)
                          if (data.mappingFor(label) == null &&
                              !data.ambiguousMaterialIds.containsKey(label))
                            Text(
                              'Materi published untuk ${label.displayName} (${label.arabicCharacter}) belum tersedia dari API.',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.bodyText,
                              ),
                            ),
                        const SizedBox(height: AppSpacing.small),
                        DropdownButtonFormField<String>(
                          initialValue: _debugPerformerCode,
                          decoration: const InputDecoration(
                            labelText: 'Kode peraga anonim',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final code
                                in DevelopmentLandmarkSampleCollector
                                    .performerCodes)
                              DropdownMenuItem(value: code, child: Text(code)),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              _debugPerformerCode = value;
                              _debugAdultConfirmed = false;
                              _debugConsentConfirmed = false;
                              _sampleReviewedAgainstReference = false;
                            });
                          },
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _debugAdultConfirmed,
                          onChanged: (value) => setState(
                            () => _debugAdultConfirmed = value ?? false,
                          ),
                          title: const Text(
                            'Peraga telah dikonfirmasi sebagai orang dewasa.',
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _sampleReviewedAgainstReference,
                          onChanged: (value) => setState(
                            () => _sampleReviewedAgainstReference =
                                value ?? false,
                          ),
                          title: const Text(
                            'Pengamat memeriksa peragaan sesuai contoh materi.',
                          ),
                          subtitle: const Text(
                            'Hanya sampel yang diperiksa dapat diaugmentasi untuk dataset demo.',
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _debugConsentConfirmed,
                          onChanged: (value) => setState(
                            () => _debugConsentConfirmed = value ?? false,
                          ),
                          title: const Text(
                            'Peraga telah menyetujui pengumpulan landmark.',
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                        if (!_cameraActive)
                          AppButton(
                            label: 'Aktifkan Kamera Kolektor',
                            onPressed: _starting ? null : _startCollectorCamera,
                            isLoading: _starting,
                            trailingIcon: Icons.videocam_outlined,
                          )
                        else if (!_collectionCameraOnly)
                          Text(
                            'Matikan sesi latihan learner sebelum memakai kamera kolektor.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.bodyText,
                            ),
                          )
                        else ...[
                          if (_landmarkLoading)
                            const LinearProgressIndicator()
                          else if (_landmarkError != null)
                            Text(
                              _landmarkError!,
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.error,
                              ),
                            )
                          else
                            Text(
                              _sampleResetRequired && !_sampleResetSeen
                                  ? 'Peragaan tersimpan. Angkat tangan dari kamera sampai tidak terdeteksi pada 3 pemeriksaan.'
                                  : selectedMaterial == null
                                  ? 'Pilih pemetaan materi untuk mengaktifkan pengambilan sampel.'
                                  : 'Siapkan satu peragaan baru untuk ${selectedMaterial.label.displayName}.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.bodyText,
                              ),
                            ),
                        ],
                      ],
                    );
                  },
                ),
              const SizedBox(height: AppSpacing.small),
              AppButton(
                label: _collectingSample
                    ? 'Memeriksa landmark'
                    : 'Ambil Sampel',
                onPressed: canCapture ? _captureDebugSample : null,
                isLoading: _collectingSample,
                trailingIcon: Icons.center_focus_strong,
              ),
              const SizedBox(height: AppSpacing.small),
              Text(
                'Jumlah sampel aktual per huruf (target pilot 30: 3 peraga × 10):',
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.secondaryHeading,
                  fontWeight: FontWeight.w700,
                ),
              ),
              for (final label in KitabahLetterLabel.values)
                _debugSampleCountRow(label),
              if (_collectionMessage != null) ...[
                const SizedBox(height: AppSpacing.small),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _collectionMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: _collectionMessageIsError
                          ? AppColors.error
                          : AppColors.secondaryHeading,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.small),
              Wrap(
                spacing: AppSpacing.small,
                runSpacing: AppSpacing.small,
                children: [
                  OutlinedButton.icon(
                    onPressed: _sampleCollector.sampleCount == 0
                        ? null
                        : () => unawaited(_exportDebugDataset()),
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Ekspor Dataset JSON'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _sampleCollector.sampleCount == 0
                        ? null
                        : _deleteDebugDataset,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Hapus Dataset'),
                  ),
                ],
              ),
              Text(
                'Total sampel nyata: ${_sampleCollector.sampleCount}/150 target pilot. Diperiksa: ${_sampleCollector.reviewedSampleCount}.',
                style: textTheme.bodySmall?.copyWith(color: AppColors.bodyText),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _debugSampleCountRow(KitabahLetterLabel label) {
    final textTheme = Theme.of(context).textTheme;
    final total = _sampleCollector.sampleCountForLabel(label);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.extraSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${label.displayName} (${label.arabicCharacter}): $total/30',
            style: textTheme.bodySmall?.copyWith(color: AppColors.bodyText),
          ),
          Wrap(
            spacing: AppSpacing.small,
            children: [
              for (final code
                  in DevelopmentLandmarkSampleCollector.performerCodes)
                Text(
                  '$code ${_sampleCollector.sampleCountFor(label, code)}/10',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryHeading,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cameraPanel(LearningMaterialDetail detail) {
    final textTheme = Theme.of(context).textTheme;
    final mediaAvailable = _supportedMedia(detail.media).isNotEmpty;
    final failure = _cameraFailure;
    final title = switch (failure) {
      PracticeCameraFailure.denied => 'Kamera belum diizinkan.',
      PracticeCameraFailure.unavailable => 'Kamera belum tersedia.',
      PracticeCameraFailure.busy => 'Kamera sedang digunakan.',
      PracticeCameraFailure.unknown => 'Kamera tidak dapat diaktifkan.',
      null => null,
    };
    final message = switch (failure) {
      PracticeCameraFailure.denied =>
        'Izinkan kamera melalui pengaturan browser, lalu coba lagi.',
      PracticeCameraFailure.unavailable =>
        'Kamu tetap bisa melihat contoh dan berlatih bersama pendamping.',
      PracticeCameraFailure.busy =>
        'Tutup aplikasi lain yang sedang menggunakan kamera, lalu coba lagi.',
      PracticeCameraFailure.unknown =>
        'Periksa izin dan koneksi kamera pada perangkatmu.',
      null => null,
    };

    return _PracticePanel(
      title: '2.  Coba Tirukan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.68,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: _cameraActive
                  ? Semantics(
                      label: 'Pratinjau kamera lokal. Gambar tidak direkam.',
                      child: ColoredBox(
                        color: AppColors.darkNavy,
                        child: _camera.preview,
                      ),
                    )
                  : _CameraState(
                      title: title,
                      message: message,
                      isDenied: failure == PracticeCameraFailure.denied,
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.small),
          _handLandmarkFeedback(
            cameraActive: _cameraActive,
            detectorEnabled: _isStaticImageMaterial(detail),
          ),
          const SizedBox(height: AppSpacing.small),
          if (_actionError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.small),
              child: Text(
                _actionError!,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.error),
              ),
            ),
          Wrap(
            spacing: AppSpacing.small,
            runSpacing: AppSpacing.small,
            children: [
              if (_cameraActive) ...[
                AppButton(
                  variant: AppButtonVariant.secondary,
                  label: 'Matikan Kamera',
                  onPressed: _stopCamera,
                  trailingIcon: Icons.videocam_off_outlined,
                ),
                if (!_collectionCameraOnly)
                  AppButton(
                    label: 'Selesai Latihan',
                    onPressed: _ending ? null : () => _endPractice(detail),
                    isLoading: _ending,
                  ),
              ] else if (_session != null) ...[
                AppButton(
                  label: 'Aktifkan Kamera',
                  onPressed: _starting ? null : () => _startPractice(detail),
                  isLoading: _starting,
                  trailingIcon: Icons.videocam_outlined,
                ),
                AppButton(
                  label: 'Selesai Latihan',
                  onPressed: _ending ? null : () => _endPractice(detail),
                  isLoading: _ending,
                ),
              ] else if (mediaAvailable) ...[
                AppButton(
                  label: failure == null ? 'Aktifkan Kamera' : 'Coba Lagi',
                  onPressed: _starting ? null : () => _startPractice(detail),
                  isLoading: _starting,
                  trailingIcon: Icons.videocam_outlined,
                ),
                if (failure != null)
                  AppButton(
                    variant: AppButtonVariant.secondary,
                    label: 'Kembali ke Materi',
                    onPressed: widget.onBack,
                    trailingIcon: Icons.arrow_back,
                  ),
              ] else
                Text('Kamera dapat digunakan setelah contoh isyarat tersedia.'),
            ],
          ),
          const SizedBox(height: AppSpacing.small),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: AppColors.bodyText,
              ),
              const SizedBox(width: AppSpacing.extraSmall),
              Expanded(
                child: Text(
                  'Gambar kamera tidak direkam atau disimpan.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.bodyText,
                  ),
                ),
              ),
            ],
          ),
          if (kDebugMode) _debugDatasetCollector(),
        ],
      ),
    );
  }
}

class _VerifiedKitabahMaterials {
  const _VerifiedKitabahMaterials({
    required this.mappings,
    required this.ambiguousMaterialIds,
    this.errorMessage,
  });

  final List<KitabahMaterialMapping> mappings;
  final Map<KitabahLetterLabel, List<int>> ambiguousMaterialIds;
  final String? errorMessage;

  KitabahMaterialMapping? mappingFor(KitabahLetterLabel label) {
    for (final mapping in mappings) {
      if (mapping.label == label) return mapping;
    }
    return null;
  }
}

class _MaterialBadge extends StatelessWidget {
  const _MaterialBadge({required this.material});

  final LearningMaterial material;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const ValueKey('practice-material-badge'),
      decoration: BoxDecoration(
        color: AppColors.sunnyGold,
        borderRadius: BorderRadius.circular(AppRadius.capsule),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.medium,
          vertical: AppSpacing.small,
        ),
        child: Text(
          '${material.title}${material.arabicText == null ? '' : ' · ${material.arabicText}'}',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: AppColors.darkNavy),
        ),
      ),
    );
  }
}

class _PracticePanel extends StatelessWidget {
  const _PracticePanel({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppGradients.authFormSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.mintGreen, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: AppColors.secondaryHeading),
            ),
            const SizedBox(height: AppSpacing.small),
            child,
          ],
        ),
      ),
    );
  }
}

class _PracticeStatusCard extends StatelessWidget {
  const _PracticeStatusCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.child,
    this.titleStyle,
    this.backgroundColor = AppColors.lightCyan,
    this.borderColor = AppColors.border,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? child;
  final TextStyle? titleStyle;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.small),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.secondaryHeading, size: 21),
              const SizedBox(width: AppSpacing.small),
              Expanded(
                child: Text(
                  title,
                  style: (titleStyle ?? textTheme.titleSmall)?.copyWith(
                    color: AppColors.secondaryHeading,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.extraSmall),
          Text(
            description,
            style: textTheme.bodySmall?.copyWith(color: AppColors.bodyText),
          ),
          if (child != null) ...[
            const SizedBox(height: AppSpacing.extraSmall),
            child!,
          ],
        ],
      ),
    );
  }
}

class _NoExample extends StatelessWidget {
  const _NoExample({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: AppSpacing.small),
            TextButton.icon(
              key: const ValueKey('practice-media-retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final rect = Offset.zero & size;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(1),
          const Radius.circular(AppRadius.card),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + 9).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + 6;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      color != oldDelegate.color;
}

class _CameraState extends StatelessWidget {
  const _CameraState({
    required this.title,
    required this.message,
    required this.isDenied,
  });

  final String? title;
  final String? message;
  final bool isDenied;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDenied ? AppColors.warmIvory : AppColors.iceBlue,
        border: Border.all(
          color: isDenied ? AppColors.sunnyGold : AppColors.border,
        ),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isDenied
                  ? Icons.no_photography_outlined
                  : Icons.videocam_outlined,
              size: 42,
              color: AppColors.sketchBlue,
            ),
            const SizedBox(height: AppSpacing.medium),
            Text(
              title ?? 'Siap mencoba? Aktifkan kameramu dulu.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: AppColors.secondaryHeading),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.small),
              Text(message!, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}

class _PracticeTip extends StatelessWidget {
  const _PracticeTip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.medium,
          vertical: AppSpacing.small,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.secondaryHeading),
            const SizedBox(width: AppSpacing.small),
            Flexible(child: Text(label, softWrap: true)),
          ],
        ),
      ),
    );
  }
}

class _PracticeEmptyState extends StatelessWidget {
  const _PracticeEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.onBack,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: AppColors.sketchBlue),
              const SizedBox(height: AppSpacing.medium),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.small),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.medium),
              AppButton(label: actionLabel, onPressed: onAction),
              if (onBack != null)
                TextButton.icon(
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali ke Belajar'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PracticeFinishedDialog extends StatelessWidget {
  const _PracticeFinishedDialog({
    required this.materialTitle,
    required this.onClose,
    required this.onAgain,
    required this.onBack,
  });

  final String materialTitle;
  final VoidCallback onClose;
  final VoidCallback onAgain;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.large),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Terima Kasih Sudah Berlatih!',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.small),
                  Text(
                    'Kamu sudah mencoba isyarat $materialTitle. Ulangi kapan saja bersama pendamping, ya.',
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  Wrap(
                    spacing: AppSpacing.small,
                    runSpacing: AppSpacing.small,
                    children: [
                      AppButton(
                        label: 'Latihan Lagi',
                        onPressed: onAgain,
                        trailingIcon: Icons.refresh,
                      ),
                      AppButton(
                        variant: AppButtonVariant.secondary,
                        label: 'Kembali ke Materi',
                        onPressed: onBack,
                        trailingIcon: Icons.arrow_back,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.small),
                  Align(
                    alignment: Alignment.centerRight,
                    child: const _PracticeMascots(height: 220),
                  ),
                ],
              ),
            ),
            Positioned(
              top: AppSpacing.small,
              right: AppSpacing.small,
              child: IconButton(
                tooltip: 'Tutup',
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PracticeMascots extends StatelessWidget {
  const _PracticeMascots({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: height * 1.2,
      height: height,
      child: ClipRect(
        child: Align(
          alignment: Alignment.bottomRight,
          widthFactor: 0.5,
          heightFactor: 0.25,
          child: SizedBox(
            width: height * 2.4,
            height: height * 4,
            child: Image.asset(
              'assets/character/maskot/Mimi and Lumi’s Eight Sticker Adventures.png',
              fit: BoxFit.fill,
            ),
          ),
        ),
      ),
    );
  }
}

List<LearningMedia> _supportedMedia(List<LearningMedia> media) => media
    .where((item) => item.mediaType == 'image' || item.mediaType == 'video')
    .toList(growable: false);
