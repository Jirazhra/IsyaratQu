import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../admin_management_api.dart';
import '../admin_media_picker.dart';

const _navy = Color(0xFF17345F);
const _blue = Color(0xFF0869E8);
const _line = Color(0xFFD9E8F8);
const _muted = Color(0xFF5D7391);
const _officialSource = "Pedoman Membaca Mushaf Al-Qur'an Isyarat";

class AdminHijaiyahBatchImportPage extends StatefulWidget {
  const AdminHijaiyahBatchImportPage({
    super.key,
    required this.api,
    required this.onBack,
    required this.onImported,
    this.loadManifest,
    this.loadAsset,
    this.uploadAsset,
  });

  final AdminManagementApiClient api;
  final VoidCallback onBack;
  final VoidCallback onImported;
  final Future<String> Function()? loadManifest;
  final Future<Uint8List> Function(String path)? loadAsset;
  final Future<AdminJson> Function(
    int materialId,
    AdminPickedFile file,
    String caption,
  )?
  uploadAsset;

  @override
  State<AdminHijaiyahBatchImportPage> createState() =>
      _AdminHijaiyahBatchImportPageState();
}

class _AdminHijaiyahBatchImportPageState
    extends State<AdminHijaiyahBatchImportPage> {
  late Future<_BatchInventory> _future;
  final Map<int, TextEditingController> _instructions = {};
  final Map<int, TextEditingController> _printedPages = {};
  final Map<int, int> _workingMaterialIds = {};
  final Map<int, String> _failures = {};
  final Set<int> _succeeded = {};
  final Set<int> _verifiedPages = {};
  bool _importing = false;
  int? _activeIndex;
  int? _editingIndex;

  @override
  void initState() {
    super.initState();
    _future = _loadInventory();
  }

  @override
  void dispose() {
    for (final controller in [
      ..._instructions.values,
      ..._printedPages.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _reload() {
    final future = _loadInventory();
    setState(() {
      _future = future;
    });
  }

  Future<_BatchInventory> _loadInventory() async {
    final raw =
        await (widget.loadManifest ??
            () => rootBundle.loadString(
              'assets/data/hijaiyah_inventory_manifest.csv',
            ))();
    final rows = _parseCsv(raw);
    final entries = _entriesFromRows(rows);
    final results = await Future.wait([
      widget.api.getCategories(),
      widget.api.getMaterials(),
    ]);
    final categories = results[0];
    final materials = results[1];
    final matches = categories.where((category) {
      final name = _normalized(_text(category['name']));
      final slug = _normalized(_text(category['slug']));
      return name == 'kenali huruf' || slug == 'kenali huruf';
    }).toList();
    final categoryId = matches.length == 1
        ? _positiveInt(matches.single['id'])
        : null;
    final checkedEntries = await Future.wait(
      entries.map((entry) async {
        final path = 'assets/images/${entry.assetName}';
        var assetAvailable = false;
        try {
          final bytes = await (widget.loadAsset ?? _loadAsset)(path);
          final extension = entry.assetName.toLowerCase().split('.').last;
          final mimeType = switch (extension) {
            'jpg' || 'jpeg' => 'image/jpeg',
            'png' => 'image/png',
            _ => '',
          };
          if (bytes.isEmpty || mimeType.isEmpty) {
            throw const FormatException(
              'Aset tidak kosong atau format bukan gambar.',
            );
          }
          AdminPickedFile.validate(
            name: entry.assetName,
            mimeType: mimeType,
            sizeBytes: bytes.length,
          );
          assetAvailable = true;
        } on Object {
          assetAvailable = false;
        }
        final sameArabic = materials.where(
          (item) => _text(item['arabic_text']).trim() == entry.arabicText,
        );
        final existingInCategory = categoryId == null
            ? <AdminJson>[]
            : sameArabic
                  .where(
                    (item) => _positiveInt(item['category_id']) == categoryId,
                  )
                  .toList();
        final protected = existingInCategory.where((item) {
          final id = _positiveInt(item['id']);
          return id >= 60 && id <= 64;
        }).toList();
        final conflict =
            sameArabic.length > 1 ||
            (sameArabic.isNotEmpty && existingInCategory.isEmpty) ||
            (protected.isNotEmpty && existingInCategory.length != 1);
        final existing = existingInCategory.length == 1
            ? existingInCategory.single
            : null;
        return entry.copyWith(
          assetAvailable: assetAvailable,
          categoryId: categoryId,
          existing: existing,
          conflict: conflict,
        );
      }),
    );
    return _BatchInventory(
      entries: checkedEntries,
      categoryAvailable: categoryId != null,
    );
  }

  Future<Uint8List> _loadAsset(String path) async {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  TextEditingController _instruction(int index) =>
      _instructions.putIfAbsent(index, TextEditingController.new);

  TextEditingController _page(int index) =>
      _printedPages.putIfAbsent(index, TextEditingController.new);

  bool _ready(_BatchEntry entry, int index) {
    if (!entry.assetAvailable || entry.categoryId == null || entry.conflict) {
      return false;
    }
    final importerDraft = _workingMaterialIds.containsKey(index);
    if ((entry.existing != null && !importerDraft) ||
        _succeeded.contains(index)) {
      return false;
    }
    return _instruction(index).text.trim().isNotEmpty &&
        _page(index).text.trim().isNotEmpty &&
        _verifiedPages.contains(index);
  }

  Future<void> _importReady(List<_BatchEntry> entries) async {
    if (_importing) return;
    final readyIndices = [
      for (var i = 0; i < entries.length; i++)
        if (_ready(entries[i], i)) i,
    ];
    if (readyIndices.isEmpty) return;
    setState(() => _importing = true);
    for (final index in readyIndices) {
      await _importOne(entries[index], index);
    }
    if (mounted) {
      setState(() => _importing = false);
      widget.onImported();
      _reload();
    }
  }

  Future<void> _retryFailed(List<_BatchEntry> entries) async {
    if (_importing) return;
    final failedIndices = _failures.keys.toList()..sort();
    if (failedIndices.isEmpty) return;
    setState(() => _importing = true);
    for (final index in failedIndices) {
      if (_ready(entries[index], index)) {
        await _importOne(entries[index], index);
      }
    }
    if (mounted) {
      setState(() => _importing = false);
      widget.onImported();
      _reload();
    }
  }

  Future<void> _retryOne(_BatchEntry entry, int index) async {
    if (_importing || !_ready(entry, index)) return;
    setState(() {
      _importing = true;
      _activeIndex = index;
    });
    await _importOne(entry, index);
    if (mounted) {
      setState(() {
        _importing = false;
        _activeIndex = null;
      });
      widget.onImported();
      _reload();
    }
  }

  Future<void> _importOne(_BatchEntry entry, int index) async {
    setState(() => _activeIndex = index);
    try {
      var materialId = _workingMaterialIds[index];
      if (materialId == null) {
        final candidates = await widget.api.getMaterials();
        final exact = candidates.where(
          (item) =>
              _text(item['arabic_text']).trim() == entry.arabicText &&
              _positiveInt(item['category_id']) == entry.categoryId,
        );
        if (exact.isNotEmpty) {
          throw const FormatException(
            'Materi dengan teks Arab dan kategori ini sudah ada; tidak dibuat duplikat.',
          );
        }
        final created = await widget.api.createMaterial({
          'category_id': entry.categoryId,
          'title': 'Huruf ${entry.name}',
          'arabic_text': entry.arabicText,
          'description': '',
          'instruction': _instruction(index).text.trim(),
          'display_order': entry.order,
        });
        materialId = _positiveInt(_asMap(created['material'])['id']);
        if (materialId <= 0) {
          throw const FormatException('Server tidak mengembalikan ID materi.');
        }
        _workingMaterialIds[index] = materialId;
      } else {
        final detail = await widget.api.getMaterialDetail(materialId);
        final material = _asMap(detail['material']);
        if (_text(material['publication_status']) == 'published') {
          _succeeded.add(index);
          _failures.remove(index);
          return;
        }
      }

      final caption = 'Batch Hijaiyah: ${entry.name}';
      final media = await widget.api.getMaterialMedia(materialId);
      final taggedMedia = media.where(
        (item) => _text(item['caption']) == caption,
      );
      if (taggedMedia.length > 1) {
        throw const FormatException(
          'Ditemukan lebih dari satu media impor; periksa materi sebelum retry.',
        );
      }
      if (taggedMedia.isEmpty) {
        if (media.isNotEmpty) {
          throw const FormatException(
            'Materi sudah memiliki media tanpa penanda batch; impor dihentikan agar media tidak tertukar.',
          );
        }
        final bytes = await (widget.loadAsset ?? _loadAsset)(
          'assets/images/${entry.assetName}',
        );
        final extension = entry.assetName.toLowerCase().split('.').last;
        final mimeType = switch (extension) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          _ => throw const FormatException('Format aset bukan JPG atau PNG.'),
        };
        final pickedFile = AdminPickedFile(
          name: entry.assetName,
          mimeType: mimeType,
          bytes: bytes,
        );
        final upload = widget.uploadAsset;
        final response = upload == null
            ? await widget.api.uploadMaterialMedia(
                materialId: materialId,
                file: pickedFile,
                caption: caption,
                altText: '${entry.name} (${entry.arabicText})',
                isPrimary: true,
              )
            : await upload(materialId, pickedFile, caption);
        if (_positiveInt(_asMap(response['media'])['id']) <= 0) {
          throw const FormatException(
            'Server belum mengonfirmasi upload gambar.',
          );
        }
      }

      final references = await widget.api.getMaterialReferences(materialId);
      final matchingReferences = references.where(
        (item) => _text(item['source_title']) == _officialSource,
      );
      if (matchingReferences.length > 1) {
        throw const FormatException(
          'Referensi sumber tercatat lebih dari satu kali; perlu pemeriksaan Admin.',
        );
      }
      final page = _page(index).text.trim();
      if (matchingReferences.isEmpty) {
        if (references.isNotEmpty) {
          throw const FormatException(
            'Materi sudah memiliki referensi berbeda; impor dihentikan agar referensi tidak tertimpa.',
          );
        }
        final created = await widget.api.createMaterialReference({
          'material_id': materialId,
          'source_title': _officialSource,
          'institution': 'LPMQ Kementerian Agama RI',
          'publication_year': 2022,
          'page_number': page,
          'notes': 'Nomor halaman cetak diverifikasi Admin terhadap pedoman.',
        });
        if (_positiveInt(_asMap(created['reference'])['id']) <= 0) {
          throw const FormatException(
            'Server belum mengonfirmasi penyimpanan referensi.',
          );
        }
      } else if (_text(matchingReferences.single['page_number']) != page) {
        throw const FormatException(
          'Halaman pada referensi tersimpan berbeda; periksa sebelum melanjutkan.',
        );
      }

      final finalized = await widget.api.finalizeMaterial(materialId);
      if (_text(finalized['publication_status']) != 'published') {
        throw const FormatException(
          'Server belum mengonfirmasi status Tersedia.',
        );
      }
      _succeeded.add(index);
      _failures.remove(index);
    } on Object catch (error) {
      _failures[index] = _friendlyError(error);
    }
    if (mounted) setState(() => _activeIndex = null);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_BatchInventory>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return _errorView(_friendlyError(snapshot.error), _reload);
        }
        final inventory = snapshot.data!;
        final entries = inventory.entries;
        final existing = [
          for (var i = 0; i < entries.length; i++)
            if (entries[i].existing != null && !_succeeded.contains(i)) i,
        ].length;
        final ready = [
          for (var i = 0; i < entries.length; i++)
            if (_ready(entries[i], i)) i,
        ].length;
        final incomplete =
            entries.length - existing - _succeeded.length - ready;
        final failed = _failures.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextButton.icon(
              onPressed: _importing ? null : widget.onBack,
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Kembali ke Kelola Materi'),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            ),
            Text(
              'RUANG ADMIN',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: _muted, letterSpacing: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              'Batch Import Hijaiyah',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: _navy, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Impor berurutan melalui API Admin. Materi existing tidak diubah; halaman rujukan wajib diverifikasi sebelum impor.',
            ),
            const SizedBox(height: 14),
            if (!inventory.categoryAvailable)
              const _Notice(
                'Kategori Kenali Huruf tidak ditemukan secara unik. Tidak ada entri yang dapat diimpor.',
                isError: true,
              ),
            _summary(
              entries.length,
              existing,
              ready,
              incomplete,
              _succeeded.length,
              failed,
            ),
            const SizedBox(height: 10),
            const _Notice(
              'Nomor halaman pada manifest berasal dari ekstraksi teks dan belum diverifikasi secara visual. Kolom halaman dimulai kosong; isi hanya setelah memeriksa halaman cetak pada pedoman.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: !_importing && ready > 0
                      ? () => _importReady(entries)
                      : null,
                  icon: _importing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    _importing ? 'Mengimpor…' : 'Import Materi Siap ($ready)',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: !_importing && failed > 0
                      ? () => _retryFailed(entries)
                      : null,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text('Coba Lagi ($failed)'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...List.generate(
              entries.length,
              (index) => _entryCard(
                entries[index],
                index,
                inventory.categoryAvailable,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _summary(
    int total,
    int existing,
    int ready,
    int incomplete,
    int succeeded,
    int failed,
  ) {
    final values = <(String, int)>[
      ('Total', total),
      ('Existing', existing),
      ('Siap impor', ready),
      ('Belum lengkap', incomplete),
      ('Berhasil', succeeded),
      ('Gagal', failed),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values
          .map(
            (item) => Container(
              constraints: const BoxConstraints(minWidth: 112),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5FF),
                border: Border.all(color: _line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${item.$1}: ${item.$2}',
                style: const TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _entryCard(_BatchEntry entry, int index, bool categoryAvailable) {
    final importerDraft = _workingMaterialIds.containsKey(index);
    final isExisting = entry.existing != null && !importerDraft;
    final ready = _ready(entry, index);
    final failure = _failures[index];
    final isRunning = _activeIndex == index;
    final status = _succeeded.contains(index)
        ? 'Tersedia'
        : isExisting
        ? 'Sudah ada · ID ${_positiveInt(entry.existing!['id'])}'
        : entry.conflict
        ? 'Konflik data'
        : failure != null
        ? 'Gagal'
        : ready
        ? 'Siap impor'
        : 'Belum lengkap';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: _line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${entry.order}. ${entry.name} · ${entry.arabicText}',
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  status,
                  style: TextStyle(
                    color: failure == null ? _blue : Colors.red.shade700,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: entry.assetAvailable
                      ? Image.asset(
                          'assets/images/${entry.assetName}',
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                        )
                      : const Icon(Icons.broken_image_outlined),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Aset: ${entry.assetName}${entry.assetAvailable ? '' : ' · tidak ditemukan'}',
                  ),
                ),
              ],
            ),
            if (isExisting)
              Text(
                'Materi ID ${_positiveInt(entry.existing!['id'])} dipertahankan tanpa perubahan.',
              ),
            if (entry.conflict)
              const Text(
                'Teks Arab ditemukan lebih dari sekali atau pada kategori berbeda. Periksa data Admin sebelum melanjutkan.',
              ),
            if (!isExisting && !entry.conflict && _editingIndex == index) ...[
              const SizedBox(height: 8),
              TextFormField(
                key: ValueKey('instruction-$index'),
                controller: _instruction(index),
                enabled: !_importing,
                decoration: const InputDecoration(
                  labelText: 'Petunjuk belajar dari sumber (wajib)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: ValueKey('page-$index'),
                controller: _page(index),
                enabled: !_importing,
                decoration: const InputDecoration(
                  labelText: 'Halaman cetak terverifikasi (wajib)',
                  helperText: 'Periksa nomor halaman cetak pada PDF; jangan gunakan indeks halaman PDF.',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              CheckboxListTile(
                key: ValueKey('verify-page-$index'),
                contentPadding: EdgeInsets.zero,
                value: _verifiedPages.contains(index),
                onChanged: _importing
                    ? null
                    : (checked) => setState(() {
                        if (checked == true) {
                          _verifiedPages.add(index);
                        } else {
                          _verifiedPages.remove(index);
                        }
                      }),
                title: const Text(
                  'Saya sudah mencocokkan halaman cetak dengan pedoman.',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
            if (!isExisting && !entry.conflict && _editingIndex != index)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _importing
                      ? null
                      : () => setState(() => _editingIndex = index),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Lengkapi data materi'),
                ),
              ),
            if (failure != null) ...[
              _Notice(failure, isError: true),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: !ready || _importing
                      ? null
                      : () => _retryOne(entry, index),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry materi ini'),
                ),
              ),
            ],
            if (isRunning) const LinearProgressIndicator(),
            if (!categoryAvailable && !isExisting)
              const Text(
                'Kategori belum dapat dipetakan melalui API; impor dinonaktifkan.',
              ),
          ],
        ),
      ),
    );
  }

  Widget _errorView(String message, VoidCallback onRetry) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        FilledButton(onPressed: onRetry, child: const Text('Coba Lagi')),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, {this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: isError ? const Color(0xFFFFEEEE) : const Color(0xFFEAF5FF),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: isError ? const Color(0xFFF1B7B7) : _line),
    ),
    child: Text(
      message,
      style: TextStyle(color: isError ? Colors.red.shade800 : _navy),
    ),
  );
}

class _BatchInventory {
  const _BatchInventory({
    required this.entries,
    required this.categoryAvailable,
  });

  final List<_BatchEntry> entries;
  final bool categoryAvailable;
}

class _BatchEntry {
  const _BatchEntry({
    required this.order,
    required this.name,
    required this.arabicText,
    required this.assetName,
    this.categoryId,
    this.assetAvailable = false,
    this.existing,
    this.conflict = false,
  });

  final int order;
  final String name;
  final String arabicText;
  final String assetName;
  final int? categoryId;
  final bool assetAvailable;
  final AdminJson? existing;
  final bool conflict;

  _BatchEntry copyWith({
    int? categoryId,
    bool? assetAvailable,
    AdminJson? existing,
    bool? conflict,
  }) => _BatchEntry(
    order: order,
    name: name,
    arabicText: arabicText,
    assetName: assetName,
    categoryId: categoryId ?? this.categoryId,
    assetAvailable: assetAvailable ?? this.assetAvailable,
    existing: existing ?? this.existing,
    conflict: conflict ?? this.conflict,
  );
}

List<List<String>> _parseCsv(String csv) {
  final rows = <List<String>>[];
  final row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < csv.length; i++) {
    final char = csv[i];
    if (char == '"') {
      if (quoted && i + 1 < csv.length && csv[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (char == ',' && !quoted) {
      row.add(field.toString());
      field.clear();
    } else if ((char == '\n' || char == '\r') && !quoted) {
      if (char == '\r' && i + 1 < csv.length && csv[i + 1] == '\n') i++;
      row.add(field.toString());
      field.clear();
      if (row.any((value) => value.isNotEmpty)) {
        rows.add(List.of(row));
      }
      row.clear();
    } else {
      field.write(char);
    }
  }
  if (field.length > 0 || row.isNotEmpty) {
    row.add(field.toString());
    rows.add(row);
  }
  if (quoted) {
    throw const FormatException(
      'CSV manifest memiliki kutip yang belum ditutup.',
    );
  }
  return rows;
}

List<_BatchEntry> _entriesFromRows(List<List<String>> rows) {
  if (rows.length < 2) {
    throw const FormatException('Manifest tidak memiliki baris materi.');
  }
  final headers = rows.first
      .map((value) => value.replaceFirst('\uFEFF', '').trim())
      .toList();
  final nameIndex = headers.indexOf('nama_huruf');
  final arabicIndex = headers.indexOf('teks_arab');
  final assetIndex = headers.indexOf('file_asset_persis');
  if ([nameIndex, arabicIndex, assetIndex].contains(-1)) {
    throw const FormatException('Kolom wajib manifest tidak ditemukan.');
  }
  final entries = <_BatchEntry>[];
  final arabicLabels = <String>{};
  final assetNames = <String>{};
  for (final values in rows.skip(1)) {
    if (values.length <=
        [nameIndex, arabicIndex, assetIndex].reduce((a, b) => a > b ? a : b)) {
      continue;
    }
    final name = values[nameIndex].trim();
    final arabic = values[arabicIndex].trim();
    final asset = values[assetIndex].trim();
    if (name.isEmpty ||
        arabic.isEmpty ||
        asset.isEmpty ||
        asset.contains('..') ||
        asset.contains('/') ||
        asset.contains('\\') ||
        !arabicLabels.add(arabic) ||
        !assetNames.add(asset.toLowerCase())) {
      throw const FormatException(
        'Ada entri manifest dengan nama, Arab, aset, atau urutan tidak valid.',
      );
    }
    entries.add(
      _BatchEntry(
        order: entries.length + 1,
        name: name,
        arabicText: arabic,
        assetName: asset,
      ),
    );
  }
  if (entries.length != 32) {
    throw FormatException(
      'Manifest harus berisi 32 entri; ditemukan ${entries.length}.',
    );
  }
  return entries;
}

AdminJson _asMap(Object? value) {
  if (value is Map<String, dynamic>) return Map<String, Object?>.from(value);
  return const {};
}

String _text(Object? value) =>
    value is String ? value : value?.toString() ?? '';

int _positiveInt(Object? value) {
  final parsed = value is int ? value : int.tryParse(_text(value));
  return parsed != null && parsed > 0 ? parsed : 0;
}

String _normalized(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

String _friendlyError(Object? error) {
  if (error is AdminManagementApiException) return error.message;
  if (error is FormatException) return error.message;
  return 'Operasi belum berhasil. Periksa respons server lalu coba lagi.';
}
