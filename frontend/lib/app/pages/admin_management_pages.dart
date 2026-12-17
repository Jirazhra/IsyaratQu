import 'package:flutter/material.dart';

import '../admin_management_api.dart';
import '../authenticated_video_preview.dart';
import '../admin_media_picker.dart';
import 'admin_hijaiyah_batch_import_page.dart';

const _navy = Color(0xFF17345F);
const _blue = Color(0xFF0869E8);
const _sky = Color(0xFFE0F2FF);
const _cream = Color(0xFFFFFDF7);
const _line = Color(0xFFD9E8F8);
const _muted = Color(0xFF5D7391);
const _gold = Color(0xFFFFE58A);

class AdminMaterialsPage extends StatefulWidget {
  const AdminMaterialsPage({super.key, required this.api});

  final AdminManagementApiClient api;

  @override
  State<AdminMaterialsPage> createState() => _AdminMaterialsPageState();
}

class _AdminMaterialsPageState extends State<AdminMaterialsPage> {
  late Future<_MaterialBundle> _future;
  String _search = '';
  String _status = 'all';
  int? _categoryId;
  int? _editingId;
  bool _showBatchImport = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future =
        Future.wait<List<AdminJson>>([
          widget.api.getCategories(),
          widget.api.getMaterials(),
        ]).then(
          (values) =>
              _MaterialBundle(categories: values[0], materials: values[1]),
        );
  }

  void _refresh() => setState(_reload);

  Future<void> _setAvailability(
    BuildContext context,
    int id,
    bool available,
  ) async {
    try {
      await widget.api.setMaterialAvailability(id, available);
      if (context.mounted) {
        _showMessage(
          context,
          available ? 'Materi sekarang tersedia.' : 'Materi dinonaktifkan.',
        );
        _refresh();
      }
    } catch (error) {
      if (context.mounted)
        _showMessage(context, _message(error), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showBatchImport) {
      return AdminHijaiyahBatchImportPage(
        api: widget.api,
        onBack: () => setState(() => _showBatchImport = false),
        onImported: _refresh,
      );
    }

    if (_editingId != null) {
      return FutureBuilder<_MaterialBundle>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const _LoadingPanel();
          return _MaterialEditor(
            api: widget.api,
            categories: snapshot.data!.categories,
            materialId: _editingId,
            onCancel: () => setState(() => _editingId = null),
            onSaved: () {
              setState(() {
                _editingId = null;
                _reload();
              });
            },
          );
        },
      );
    }

    return FutureBuilder<_MaterialBundle>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _LoadingPanel();
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return _ErrorPanel(
            message: _message(snapshot.error),
            onRetry: _refresh,
          );
        }
        final data = snapshot.data!;
        final rows = data.materials.where((item) {
          final matchesSearch =
              _search.isEmpty ||
              _string(item['title'])
                  .toLowerCase()
                  .contains(_search.toLowerCase());
          final isAvailable = item['publication_status'] == 'published';
          final matchesStatus =
              _status == 'all' ||
              (_status == 'available' ? isAvailable : !isAvailable);
          final matchesCategory =
              _categoryId == null || _int(item['category_id']) == _categoryId;
          return matchesSearch && matchesStatus && matchesCategory;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PageTitle(
              eyebrow: 'RUANG ADMIN',
              title: 'Kelola Materi',
              subtitle: 'Atur materi dan ketersediaannya bagi pelajar.',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _showBatchImport = true),
                    icon: const Icon(Icons.library_add_check_rounded),
                    label: const Text('Batch Import Hijaiyah'),
                  ),
                  FilledButton.icon(
                    onPressed: () => setState(() => _editingId = 0),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Tambah Materi'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final search = _SearchBox(
                  hint: 'Cari judul materi',
                  onChanged: (value) => setState(() => _search = value),
                );
                final categoryFilter = DropdownButtonFormField<int?>(
                  value: _categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Semua Tahap'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua Tahap'),
                    ),
                    ...data.categories.map(
                      (category) => DropdownMenuItem<int?>(
                        value: _int(category['id']),
                        child: Text(
                          _string(category['name']),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                );
                final statusFilter = DropdownButtonFormField<String>(
                  value: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Semua Status'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Semua Status')),
                    DropdownMenuItem(
                      value: 'available',
                      child: Text('Tersedia'),
                    ),
                    DropdownMenuItem(
                      value: 'unavailable',
                      child: Text('Tidak Tersedia'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _status = value ?? 'all'),
                );

                if (constraints.maxWidth < 720) {
                  final filters = constraints.maxWidth < 380
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            categoryFilter,
                            const SizedBox(height: 10),
                            statusFilter,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: categoryFilter),
                            const SizedBox(width: 10),
                            Expanded(child: statusFilter),
                          ],
                        );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [search, const SizedBox(height: 10), filters],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: search),
                    const SizedBox(width: 10),
                    SizedBox(width: 170, child: categoryFilter),
                    const SizedBox(width: 10),
                    SizedBox(width: 160, child: statusFilter),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 16),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Daftar Materi',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                      ),
                      _CountPill('${rows.length} materi'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty)
                    const _EmptyPanel(
                      text: 'Belum ada materi yang sesuai dengan pencarian atau filter.',
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: const WidgetStatePropertyAll(_sky),
                        columns: const [
                          DataColumn(label: Text('No.')),
                          DataColumn(label: Text('Judul Materi')),
                          DataColumn(label: Text('Kategori')),
                          DataColumn(label: Text('Media')),
                          DataColumn(label: Text('Ketersediaan')),
                          DataColumn(label: Text('Aksi')),
                        ],
                        rows: rows.asMap().entries.map((entry) {
                          final item = entry.value;
                          final id = _int(item['id']);
                          final status = _string(item['publication_status']);
                          final available = status == 'published';
                          final media = _maps(item['media']);
                          final mediaLabel = media.isEmpty
                              ? 'Tanpa Media'
                              : media.any(
                                  (m) => _string(m['media_type']) == 'video',
                                )
                              ? 'Gambar / Video'
                              : 'Gambar';
                          return DataRow(
                            cells: [
                              DataCell(Text('${entry.key + 1}')),
                              DataCell(
                                SizedBox(
                                  width: 170,
                                  child: Text(
                                    _string(item['title']),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(Text(_string(item['category_name']))),
                              DataCell(
                                SizedBox(
                                  width: 112,
                                  child: Row(
                                    children: [
                                      if (media.any(
                                        (m) =>
                                            _string(m['media_type']) == 'image',
                                      ))
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: Image.network(
                                            widget.api
                                                .materialMediaUri(
                                                  _int(
                                                    media.firstWhere(
                                                      (m) =>
                                                          _string(
                                                            m['media_type'],
                                                          ) ==
                                                          'image',
                                                    )['id'],
                                                  ),
                                                )
                                                .toString(),
                                            headers: {
                                              'Authorization':
                                                  'Bearer ${widget.api.accessToken ?? ''}',
                                            },
                                            width: 34,
                                            height: 34,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                                  Icons.broken_image_outlined,
                                                  size: 22,
                                                ),
                                          ),
                                        ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          mediaLabel,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              DataCell(
                                _StatusPill(
                                  available ? 'Tersedia' : 'Tidak Tersedia',
                                  tone: available ? _Tone.blue : _Tone.gray,
                                ),
                              ),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed: () =>
                                          _showMaterialDetail(context, id),
                                      child: const Text('Detail'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          setState(() => _editingId = id),
                                      child: const Text('Edit'),
                                    ),
                                    TextButton(
                                      onPressed: () => _setAvailability(
                                        context,
                                        id,
                                        !available,
                                      ),
                                      child: Text(
                                        available ? 'Nonaktifkan' : 'Aktifkan',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showMaterialDetail(BuildContext context, int id) async {
    try {
      final detail = await widget.api.getMaterialDetail(id);
      if (!context.mounted) return;
      final material = _map(detail['material']);
      final media = _maps(detail['media']);
      final references = _maps(detail['references']);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(_string(material['title'])),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DetailLine(
                    'Huruf / teks Arab',
                    _string(material['arabic_text'], fallback: 'Belum diisi'),
                  ),
                  _DetailLine(
                    'Petunjuk',
                    _string(material['instruction'], fallback: 'Belum diisi'),
                  ),
                  _DetailLine(
                    'Deskripsi',
                    _string(material['description'], fallback: 'Belum diisi'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Media',
                    style: TextStyle(fontWeight: FontWeight.w800, color: _navy),
                  ),
                  if (media.isEmpty) const Text('Belum ada media.'),
                  ...media.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _string(
                              m['caption'],
                              fallback: _string(m['media_type']),
                            ),
                          ),
                          if (_string(m['media_type']) == 'image')
                            Image.network(
                              widget.api
                                  .materialMediaUri(_int(m['id']))
                                  .toString(),
                              headers: {
                                'Authorization':
                                    'Bearer ${widget.api.accessToken ?? ''}',
                              },
                              height: 150,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const Text('Gambar tidak dapat dimuat.'),
                            )
                          else
                            AuthenticatedVideoPreview(
                              uri: widget.api.materialMediaUri(_int(m['id'])),
                              resolveStreamUri: () => widget.api
                                  .materialMediaStreamUri(_int(m['id'])),
                              headers: {
                                'Authorization':
                                    'Bearer ${widget.api.accessToken ?? ''}',
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Rujukan',
                    style: TextStyle(fontWeight: FontWeight.w800, color: _navy),
                  ),
                  if (references.isEmpty) const Text('Belum ada rujukan.'),
                  ...references.map(
                    (reference) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${_string(reference['source_title'])}\n'
                        'Institusi: ${_string(reference['institution'], fallback: 'Tidak dicantumkan')}\n'
                        'Tahun: ${_string(reference['publication_year'], fallback: 'Tidak dicantumkan')}\n'
                        'Halaman cetak: ${_string(reference['page_number'], fallback: 'Tidak dicantumkan')}\n'
                        'Catatan: ${_string(reference['notes'], fallback: 'Tidak ada')}',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (context.mounted)
        _showMessage(context, _message(error), isError: true);
    }
  }
}

class _MaterialBundle {
  const _MaterialBundle({required this.categories, required this.materials});
  final List<AdminJson> categories;
  final List<AdminJson> materials;
}

class _MaterialEditor extends StatefulWidget {
  const _MaterialEditor({
    required this.api,
    required this.categories,
    required this.materialId,
    required this.onCancel,
    required this.onSaved,
  });

  final AdminManagementApiClient api;
  final List<AdminJson> categories;
  final int? materialId;
  final VoidCallback onCancel;
  final VoidCallback onSaved;

  @override
  State<_MaterialEditor> createState() => _MaterialEditorState();
}

class _MaterialEditorState extends State<_MaterialEditor> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _arabic = TextEditingController();
  final _description = TextEditingController();
  final _instruction = TextEditingController();
  final _order = TextEditingController(text: '1');
  final _source = TextEditingController();
  final _institution = TextEditingController();
  final _page = TextEditingController();
  final _year = TextEditingController();
  final _notes = TextEditingController();
  int? _categoryId;
  int? _referenceId;
  int? _workingMaterialId;
  List<AdminJson> _existingMedia = [];
  final List<AdminPickedFile> _files = [];
  final List<TextEditingController> _fileCaptions = [];
  bool _loading = false;
  bool _saving = false;
  bool _readingFile = false;
  String? _error;
  String? _uploadingFileName;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.categories.isEmpty
        ? null
        : _int(widget.categories.first['id']);
    if (widget.materialId != null && widget.materialId! > 0) {
      _workingMaterialId = widget.materialId;
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    setState(() => _loading = true);
    try {
      final detail = await widget.api.getMaterialDetail(widget.materialId!);
      final material = _map(detail['material']);
      final refs = _maps(detail['references']);
      if (!mounted) return;
      _title.text = _string(material['title']);
      _arabic.text = _string(material['arabic_text']);
      _description.text = _string(material['description']);
      _instruction.text = _string(material['instruction']);
      _order.text = _int(material['display_order']).toString();
      _categoryId = _int(material['category_id']);
      _existingMedia = _maps(detail['media']);
      if (refs.isNotEmpty) {
        final ref = refs.first;
        _referenceId = _int(ref['id']);
        _source.text = _string(ref['source_title']);
        _institution.text = _string(ref['institution']);
        _page.text = _string(ref['page_number']);
        _year.text = _string(ref['publication_year']);
        _notes.text = _string(ref['notes']);
      }
    } catch (error) {
      _error = _message(error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _arabic,
      _description,
      _instruction,
      _order,
      _source,
      _institution,
      _page,
      _year,
      _notes,
      ..._fileCaptions,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _chooseFile({int? replaceIndex}) async {
    if (_saving || _readingFile) return;
    setState(() {
      _readingFile = true;
      _error = null;
    });
    try {
      final file = await widget.api.pickMediaFile();
      if (file != null && mounted) {
        final mimeType = AdminPickedFile.validate(
          name: file.name,
          mimeType: file.mimeType,
          sizeBytes: file.sizeBytes,
        );
        setState(() {
          if (replaceIndex != null && replaceIndex < _files.length) {
            _files[replaceIndex] = AdminPickedFile(
              name: file.name,
              mimeType: mimeType,
              bytes: file.bytes,
            );
            _fileCaptions[replaceIndex].dispose();
            _fileCaptions[replaceIndex] = TextEditingController(
              text: file.name,
            );
          } else {
            _files.add(
              AdminPickedFile(
                name: file.name,
                mimeType: mimeType,
                bytes: file.bytes,
              ),
            );
            _fileCaptions.add(TextEditingController(text: file.name));
          }
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _readingFile = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null) {
      setState(() => _error = 'Pilih tahap belajar terlebih dahulu.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _uploadingFileName = null;
    });
    try {
      final payload = <String, Object?>{
        'category_id': _categoryId,
        'title': _title.text.trim(),
        'arabic_text': _arabic.text.trim(),
        'description': _description.text.trim(),
        'instruction': _instruction.text.trim(),
        'display_order': int.parse(_order.text.trim()),
      };
      if (_workingMaterialId != null) {
        await widget.api.updateMaterial({
          'material_id': _workingMaterialId,
          ...payload,
        });
      } else {
        final result = await widget.api.createMaterial(payload);
        _workingMaterialId = _int(_map(result['material'])['id']);
        if (_workingMaterialId! <= 0) {
          throw const FormatException(
            'Server tidak mengembalikan ID materi untuk menyimpan media.',
          );
        }
      }
      final materialId = _workingMaterialId!;

      while (_files.isNotEmpty) {
        final file = _files.first;
        final caption = _fileCaptions.first.text.trim();
        if (mounted) setState(() => _uploadingFileName = file.name);
        final uploadResult = await widget.api.uploadMaterialMedia(
          materialId: materialId,
          file: file,
          caption: caption,
          altText: _title.text.trim(),
          displayOrder: _existingMedia.length + 1,
          isPrimary:
              _existingMedia.isEmpty && file.mimeType.startsWith('image/'),
        );
        final savedMedia = _map(uploadResult['media']);
        if (_int(savedMedia['id']) <= 0) {
          throw const FormatException(
            'Server belum mengonfirmasi penyimpanan file media.',
          );
        }
        if (mounted) {
          setState(() {
            _existingMedia.add(savedMedia);
            _files.removeAt(0);
            _fileCaptions.removeAt(0).dispose();
            _uploadingFileName = null;
          });
        }
      }

      if (_source.text.trim().isNotEmpty) {
        final referencePayload = <String, Object?>{
          'material_id': materialId,
          'source_title': _source.text.trim(),
          'institution': _institution.text.trim().isEmpty
              ? null
              : _institution.text.trim(),
          'page_number': _page.text.trim().isEmpty ? null : _page.text.trim(),
          'publication_year': _year.text.trim().isEmpty
              ? null
              : int.tryParse(_year.text.trim()),
          'notes': _notes.text.trim(),
        };
        if (_referenceId == null) {
          final result = await widget.api.createMaterialReference(
            referencePayload,
          );
          _referenceId = _int(_map(result['reference'])['id']);
          if (_referenceId! <= 0) {
            throw const FormatException(
              'Server belum mengonfirmasi penyimpanan referensi.',
            );
          }
        } else {
          await widget.api.updateMaterialReference({
            'reference_id': _referenceId,
            ...referencePayload,
          });
        }
      }

      final finalized = await widget.api.finalizeMaterial(materialId);
      if (finalized['publication_status'] != 'published') {
        throw const FormatException(
          'Server belum mengonfirmasi materi tersedia bagi pelajar.',
        );
      }
      if (!mounted) return;
      _showMessage(
        context,
        'Materi berhasil disimpan dan sekarang tersedia di halaman pelajar.',
      );
      widget.onSaved();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _uploadingFileName = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _LoadingPanel();
    final isEdit = widget.materialId != null && widget.materialId! > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton.icon(
          onPressed: widget.onCancel,
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Kembali ke Materi'),
          style: TextButton.styleFrom(alignment: Alignment.centerLeft),
        ),
        _PageTitle(
          eyebrow: 'RUANG ADMIN',
          title: isEdit ? 'Edit Materi' : 'Tambah Materi',
          subtitle: 'Susun materi berdasarkan rujukan Metode Kitabah.',
        ),
        const SizedBox(height: 16),
        if (_error != null) _InlineError(_error!),
        Form(
          key: _formKey,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final left = _Panel(
                title: 'INFORMASI MATERI',
                subtitle: 'Isi informasi dasar materi pembelajaran.',
                child: Column(
                  children: [
                    _formField(
                      _title,
                      'Judul Materi',
                      'Masukkan judul materi',
                      required: true,
                    ),
                    DropdownButtonFormField<int>(
                      value: _categoryId,
                      decoration: const InputDecoration(
                        labelText: 'Tahap Belajar',
                      ),
                      items: widget.categories
                          .map(
                            (category) => DropdownMenuItem(
                              value: _int(category['id']),
                              child: Text(_string(category['name'])),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setState(() => _categoryId = value),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      children: const [
                        _SmallTag('Kenali Huruf'),
                        _SmallTag('Kenali Harakat'),
                        _SmallTag('Gabungkan'),
                        _SmallTag('Baca Bertahap'),
                      ],
                    ),
                    _formField(
                      _order,
                      'Urutan Materi',
                      'Masukkan nomor urutan',
                      required: true,
                      number: true,
                    ),
                    _formField(
                      _arabic,
                      'Huruf atau Teks Arab',
                      'Masukkan huruf atau teks Arab',
                      maxLines: 2,
                    ),
                    _formField(
                      _description,
                      'Deskripsi',
                      'Tuliskan deskripsi singkat',
                      maxLines: 2,
                    ),
                    _formField(
                      _instruction,
                      'Petunjuk Belajar',
                      'Tuliskan petunjuk belajar',
                      maxLines: 4,
                    ),
                  ],
                ),
              );
              final right = _Panel(
                title: 'MEDIA DAN RUJUKAN',
                subtitle: 'Lengkapi media dan sumber yang telah diperiksa.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Unggah Gambar Isyarat / Video',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _saving || _readingFile ? null : _chooseFile,
                      icon: _readingFile
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                        _readingFile
                            ? 'Membaca file...'
                            : 'Pilih gambar atau video',
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'JPG/PNG maksimal 5 MB atau MP4 maksimal 50 MB.',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                    if (_readingFile) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Sedang membaca file dari perangkat...',
                        style: TextStyle(color: _blue, fontSize: 12),
                      ),
                    ],
                    if (_saving && _uploadingFileName != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Mengunggah $_uploadingFileName...',
                        style: const TextStyle(
                          color: _blue,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (_files.isEmpty && !_readingFile)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'Belum ada file yang dipilih.',
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                      ),
                    if (_files.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ..._files.asMap().entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _SelectedMediaCard(
                            file: entry.value,
                            captionController: _fileCaptions[entry.key],
                            uploading:
                                _saving &&
                                _uploadingFileName == entry.value.name,
                            disabled: _saving || _readingFile,
                            onReplace: () =>
                                _chooseFile(replaceIndex: entry.key),
                            onRemove: () => setState(() {
                              _files.removeAt(entry.key);
                              _fileCaptions.removeAt(entry.key).dispose();
                            }),
                          ),
                        ),
                      ),
                    ],
                    if (_existingMedia.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Media yang sudah tersimpan',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _navy,
                        ),
                      ),
                      ..._existingMedia.map(
                        (item) => Text(
                          'â€¢ ${_string(item['caption'], fallback: _string(item['media_type']))}',
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _formField(
                      _source,
                      'Nama Sumber Rujukan',
                      'Masukkan nama sumber',
                      required: true,
                    ),
                    _formField(
                      _institution,
                      'Institusi Penerbit',
                      'Contoh: LPMQ Kementerian Agama RI',
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _formField(
                            _page,
                            'Halaman cetak',
                            'Nomor yang tercetak pada buku',
                            required: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _formField(
                            _year,
                            'Tahun',
                            'Opsional',
                            number: true,
                          ),
                        ),
                      ],
                    ),
                    _formField(
                      _notes,
                      'Catatan Rujukan',
                      'Nomor halaman PDF dapat dicatat terpisah di sini',
                      maxLines: 3,
                    ),
                  ],
                ),
              );
              return Column(
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: left),
                        const SizedBox(width: 16),
                        Expanded(child: right),
                      ],
                    )
                  else ...[
                    left,
                    const SizedBox(height: 14),
                    right,
                  ],
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: _saving ? null : widget.onCancel,
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(_saving ? 'Menyimpan...' : 'Simpan Materi'),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _formField(
    TextEditingController controller,
    String label,
    String hint, {
    bool required = false,
    bool number = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: label, hintText: hint),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (required && text.isEmpty) return '$label wajib diisi.';
          if (number && text.isNotEmpty && int.tryParse(text) == null) {
            return '$label harus berupa angka.';
          }
          if (number && text.isNotEmpty && (int.tryParse(text) ?? 0) < 0) {
            return '$label tidak boleh negatif.';
          }
          if (label == 'Tahun' && text.isNotEmpty) {
            final year = int.tryParse(text) ?? 0;
            if (year < 1901 || year > 2155) {
              return 'Tahun harus antara 1901 dan 2155.';
            }
          }
          return null;
        },
      ),
    );
  }
}

class _SelectedMediaCard extends StatelessWidget {
  const _SelectedMediaCard({
    required this.file,
    required this.captionController,
    required this.uploading,
    required this.disabled,
    required this.onReplace,
    required this.onRemove,
  });

  final AdminPickedFile file;
  final TextEditingController captionController;
  final bool uploading;
  final bool disabled;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isImage = file.mimeType.startsWith('image/');
    final typeLabel = switch (file.mimeType) {
      'image/jpeg' => 'JPG',
      'image/png' => 'PNG',
      'video/mp4' => 'MP4',
      _ => 'File',
    };
    final preview = SizedBox(
      width: 76,
      height: 76,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: isImage
            ? Image.memory(
                file.bytes,
                fit: BoxFit.cover,
                semanticLabel: 'Pratinjau gambar ${file.name}',
                errorBuilder: (context, error, stackTrace) => const ColoredBox(
                  color: _sky,
                  child: Icon(Icons.broken_image_outlined, color: _blue),
                ),
              )
            : const ColoredBox(
                color: _sky,
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  color: _blue,
                  size: 36,
                ),
              ),
      ),
    );
    final fileDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          file.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w700),
        ),
        Text(
          '$typeLabel Â· ${_formatFileSize(file.sizeBytes)}',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        Text(
          uploading ? 'Sedang mengunggah...' : 'File berhasil dipilih',
          style: TextStyle(
            color: uploading ? _blue : const Color(0xFF16825D),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
    final captionField = TextField(
      controller: captionController,
      decoration: const InputDecoration(
        labelText: 'Keterangan langkah',
        isDense: true,
      ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Ganti file',
          onPressed: disabled ? null : onReplace,
          icon: const Icon(Icons.swap_horiz_rounded),
        ),
        IconButton(
          tooltip: 'Hapus pilihan',
          onPressed: disabled ? null : onRemove,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 420) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    preview,
                    const SizedBox(width: 10),
                    Expanded(child: fileDetails),
                  ],
                ),
                captionField,
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }

          return Row(
            children: [
              preview,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [fileDetails, captionField],
                ),
              ),
              actions,
            ],
          );
        },
      ),
    );
  }
}

class AdminQuizzesPage extends StatefulWidget {
  const AdminQuizzesPage({super.key, required this.api});

  final AdminManagementApiClient api;

  @override
  State<AdminQuizzesPage> createState() => _AdminQuizzesPageState();
}

class _AdminQuizzesPageState extends State<AdminQuizzesPage> {
  late Future<_QuizBundle> _future;
  String _search = '';
  int? _categoryId;
  String _status = 'all';
  int? _selectedQuizId;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = Future.wait<List<AdminJson>>([
      widget.api.getCategories(),
      widget.api.getQuizzes(),
    ]).then((values) => _QuizBundle(categories: values[0], quizzes: values[1]));
  }

  void _refresh() => setState(_reload);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_QuizBundle>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const _LoadingPanel();
        if (snapshot.hasError || !snapshot.hasData) {
          return _ErrorPanel(
            message: _message(snapshot.error),
            onRetry: _refresh,
          );
        }
        final data = snapshot.data!;
        if (_selectedQuizId != null) {
          return _QuizQuestionManager(
            api: widget.api,
            quizId: _selectedQuizId!,
            onBack: () => setState(() => _selectedQuizId = null),
          );
        }
        final rows = data.quizzes.where((quiz) {
          final available = quiz['availability'] == 'available';
          return (_search.isEmpty ||
                  _string(quiz['title'])
                      .toLowerCase()
                      .contains(_search.toLowerCase())) &&
              (_categoryId == null ||
                  _int(quiz['category_id']) == _categoryId) &&
              (_status == 'all' ||
                  (_status == 'available' ? available : !available));
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PageTitle(
              eyebrow: 'RUANG ADMIN',
              title: 'Kelola Kuis',
              subtitle: 'Susun kuis visual sesuai materi pembelajaran.',
              action: FilledButton.icon(
                onPressed: () => _showQuizForm(context, data.categories),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah Kuis'),
              ),
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final search = _SearchBox(
                  hint: 'Cari judul kuis',
                  onChanged: (v) => setState(() => _search = v),
                );
                final categoryFilter = DropdownButtonFormField<int?>(
                  value: _categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Semua Tahap'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua Tahap'),
                    ),
                    ...data.categories.map(
                      (c) => DropdownMenuItem<int?>(
                        value: _int(c['id']),
                        child: Text(
                          _string(c['name']),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                );
                final statusFilter = DropdownButtonFormField<String>(
                  value: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Semua Status'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Semua Status')),
                    DropdownMenuItem(
                      value: 'available',
                      child: Text('Tersedia'),
                    ),
                    DropdownMenuItem(
                      value: 'unavailable',
                      child: Text('Tidak Tersedia'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? 'all'),
                );

                if (constraints.maxWidth < 720) {
                  final filters = constraints.maxWidth < 380
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            categoryFilter,
                            const SizedBox(height: 10),
                            statusFilter,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: categoryFilter),
                            const SizedBox(width: 10),
                            Expanded(child: statusFilter),
                          ],
                        );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [search, const SizedBox(height: 10), filters],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: search),
                    const SizedBox(width: 10),
                    SizedBox(width: 170, child: categoryFilter),
                    const SizedBox(width: 10),
                    SizedBox(width: 150, child: statusFilter),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Daftar Kuis',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                      ),
                      _CountPill('${rows.length} kuis'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty)
                    const _EmptyPanel(
                      text: 'Belum ada kuis yang sesuai dengan pencarian atau filter.',
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: const WidgetStatePropertyAll(_sky),
                        columns: const [
                          DataColumn(label: Text('Judul Kuis')),
                          DataColumn(label: Text('Tahap')),
                          DataColumn(label: Text('Jumlah Soal')),
                          DataColumn(label: Text('Ketersediaan')),
                          DataColumn(label: Text('Aksi')),
                        ],
                        rows: rows.map((quiz) {
                          final latest = _map(quiz['latest_version']);
                          final available = quiz['availability'] == 'available';
                          return DataRow(
                            cells: [
                              DataCell(
                                SizedBox(
                                  width: 190,
                                  child: Text(
                                    _string(quiz['title']),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(Text(_string(quiz['category_name']))),
                              DataCell(
                                Text('${_int(latest['question_count'])} soal'),
                              ),
                              DataCell(
                                _StatusPill(
                                  available ? 'Tersedia' : 'Tidak Tersedia',
                                  tone: available ? _Tone.blue : _Tone.gray,
                                ),
                              ),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed: () => setState(
                                        () => _selectedQuizId = _int(
                                          quiz['quiz_id'],
                                        ),
                                      ),
                                      child: const Text('Kelola Soal'),
                                    ),
                                    TextButton(
                                      onPressed: () => _showQuizForm(
                                        context,
                                        data.categories,
                                        quiz: quiz,
                                      ),
                                      child: const Text('Edit'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const _Notice(
              icon: Icons.warning_amber_rounded,
              tone: _Tone.gold,
              text: 'Saat disimpan, sistem memeriksa kelengkapan pertanyaan, pilihan, dan kunci jawaban.',
            ),
          ],
        );
      },
    );
  }

  Future<void> _showQuizForm(
    BuildContext context,
    List<AdminJson> categories, {
    AdminJson? quiz,
  }) async {
    final title = TextEditingController(text: _string(quiz?['title']));
    final description = TextEditingController(
      text: _string(quiz?['description']),
    );
    var categoryId = quiz == null
        ? (categories.isEmpty ? null : _int(categories.first['id']))
        : _int(quiz['category_id']);
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(quiz == null ? 'Tambah Kuis' : 'Edit Kuis'),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Judul Kuis'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Judul kuis wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: categoryId,
                    decoration: const InputDecoration(
                      labelText: 'Tahap Belajar',
                    ),
                    items: categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: _int(c['id']),
                            child: Text(_string(c['name'])),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setDialogState(() => categoryId = v),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Deskripsi'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate() && categoryId != null) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && categoryId != null) {
      try {
        if (quiz == null) {
          final created = await widget.api.createQuiz({
            'category_id': categoryId,
            'title': title.text.trim(),
            'description': description.text.trim(),
          });
          if (context.mounted) {
            _showMessage(
              context,
              'Kuis dibuat. Lengkapi pertanyaan lalu simpan kuis.',
            );
            setState(() => _selectedQuizId = _int(created['quiz_id']));
            _reload();
          }
        } else {
          await widget.api.updateQuiz({
            'quiz_id': _int(quiz['quiz_id']),
            'category_id': categoryId,
            'title': title.text.trim(),
            'description': description.text.trim(),
          });
          if (context.mounted) {
            _showMessage(context, 'Informasi kuis diperbarui.');
            _refresh();
          }
        }
      } catch (error) {
        if (context.mounted)
          _showMessage(context, _message(error), isError: true);
      }
    }
    title.dispose();
    description.dispose();
  }
}

class _QuizBundle {
  const _QuizBundle({required this.categories, required this.quizzes});
  final List<AdminJson> categories;
  final List<AdminJson> quizzes;
}

class _QuizQuestionManager extends StatefulWidget {
  const _QuizQuestionManager({
    required this.api,
    required this.quizId,
    required this.onBack,
  });

  final AdminManagementApiClient api;
  final int quizId;
  final VoidCallback onBack;

  @override
  State<_QuizQuestionManager> createState() => _QuizQuestionManagerState();
}

class _QuizQuestionManagerState extends State<_QuizQuestionManager> {
  late Future<AdminJson> _future;
  int? _draftVersionId;
  bool _creatingVersion = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.api.getQuizDetail(widget.quizId);
  }

  void _refresh() => setState(_load);

  Future<void> _ensureDraft(AdminJson detail) async {
    final versions = _maps(detail['versions']);
    if (versions.isEmpty) return;
    final draft = versions.cast<AdminJson?>().firstWhere(
      (v) => _string(v?['publication_status']) == 'draft',
      orElse: () => null,
    );
    if (draft != null) {
      _draftVersionId = _int(draft['id']);
      return;
    }
    if (_creatingVersion) return;
    setState(() => _creatingVersion = true);
    try {
      final latest = versions.first;
      final result = await widget.api.createQuizVersion({
        'quiz_id': widget.quizId,
        'copy_from_version_id': _int(latest['id']),
      });
      _draftVersionId = _int(result['quiz_version_id']);
      _load();
    } catch (error) {
      if (mounted) _showMessage(context, _message(error), isError: true);
    } finally {
      if (mounted) setState(() => _creatingVersion = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminJson>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const _LoadingPanel();
        if (snapshot.hasError || !snapshot.hasData) {
          return _ErrorPanel(
            message: _message(snapshot.error),
            onRetry: _refresh,
          );
        }
        final detail = snapshot.data!;
        final quiz = _map(detail['quiz']);
        final versions = _maps(detail['versions']);
        if (_draftVersionId == null && versions.isNotEmpty) {
          final draft = versions.where(
            (v) => _string(v['publication_status']) == 'draft',
          );
          if (draft.isNotEmpty) {
            _draftVersionId = _int(draft.first['id']);
          }
        }
        final matchingVersions = versions
            .where((v) => _int(v['id']) == _draftVersionId)
            .toList();
        final currentVersion = matchingVersions.isNotEmpty
            ? matchingVersions.first
            : (versions.isNotEmpty ? versions.first : <String, Object?>{});
        final questions = _maps(currentVersion['questions']);
        final isDraft =
            _string(currentVersion['publication_status']) == 'draft';
        final hasPublishedVersion = versions.any(
          (version) => _string(version['publication_status']) == 'published',
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextButton.icon(
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Kembali ke Kelola Kuis'),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            ),
            _PageTitle(
              eyebrow: 'RUANG ADMIN',
              title: 'Kelola Soal',
              subtitle: _string(quiz['title']),
              action: FilledButton.icon(
                onPressed: isDraft
                    ? () => _showQuestionForm(
                        context,
                        _int(currentVersion['id']),
                        null,
                      )
                    : null,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah Soal'),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _StatusPill(
                  'Versi ${_int(currentVersion['version_number'])}',
                  tone: _Tone.blue,
                ),
                const SizedBox(width: 8),
                _StatusPill(
                  hasPublishedVersion ? 'Tersedia' : 'Tidak Tersedia',
                  tone: hasPublishedVersion ? _Tone.blue : _Tone.gray,
                ),
                const Spacer(),
                if (!isDraft)
                  OutlinedButton.icon(
                    onPressed: _creatingVersion
                        ? null
                        : () => _ensureDraft(detail),
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Buat Versi Baru'),
                  ),
                if (isDraft)
                  FilledButton(
                    onPressed: () =>
                        _finalizeVersion(_int(currentVersion['id'])),
                    child: const Text('Simpan Kuis'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _Panel(
              title: 'Daftar Pertanyaan',
              child: questions.isEmpty
                  ? const _EmptyPanel(
                      text: 'Belum ada pertanyaan pada versi ini. Tambahkan soal pertama.',
                    )
                  : Column(
                      children: questions.map((question) {
                        final options = _maps(question['options']);
                        final correct = options
                            .where((o) => o['is_correct'] == true)
                            .map((o) => _string(o['option_text']))
                            .join(', ');
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            border: Border.all(color: _line),
                            borderRadius: BorderRadius.circular(14),
                            color: Colors.white,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${_int(question['display_order'])}. ${_string(question['question_text'])}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: _navy,
                                      ),
                                    ),
                                  ),
                                  if (isDraft) ...[
                                    IconButton(
                                      tooltip: 'Edit soal',
                                      onPressed: () => _showQuestionForm(
                                        context,
                                        _int(currentVersion['id']),
                                        question,
                                      ),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: 'Hapus soal',
                                      onPressed: () =>
                                          _deleteQuestion(_int(question['id'])),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.redAccent,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Pilihan: ${options.map((o) => _string(o['option_text'])).join('  â€¢  ')}',
                                style: const TextStyle(color: _muted),
                              ),
                              Text(
                                'Kunci jawaban: ${correct.isEmpty ? 'Belum ditentukan' : correct}',
                                style: const TextStyle(
                                  color: Color(0xFF16785D),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 12),
            const _Notice(
              icon: Icons.info_outline_rounded,
              text: 'Kunci jawaban hanya digunakan untuk pemeriksaan backend. Hasil kuis Learner baru ditampilkan setelah percobaan dikirim.',
            ),
          ],
        );
      },
    );
  }

  Future<void> _showQuestionForm(
    BuildContext context,
    int versionId,
    AdminJson? question,
  ) async {
    final order = TextEditingController(
      text: question == null ? '1' : '${_int(question['display_order'])}',
    );
    final text = TextEditingController(
      text: _string(question?['question_text']),
    );
    final explanation = TextEditingController(
      text: _string(question?['explanation']),
    );
    final optionRows = _maps(question?['options']);
    final optionControllers = List.generate(
      3,
      (i) => TextEditingController(
        text: i < optionRows.length
            ? _string(optionRows[i]['option_text'])
            : '',
      ),
    );
    var correctIndex = optionRows.indexWhere((o) => o['is_correct'] == true);
    if (correctIndex < 0) correctIndex = 0;
    List<AdminJson> materials;
    try {
      materials = await widget.api.getMaterials(status: 'published');
    } catch (error) {
      if (context.mounted)
        _showMessage(context, _message(error), isError: true);
      order.dispose();
      text.dispose();
      explanation.dispose();
      for (final controller in optionControllers) {
        controller.dispose();
      }
      return;
    }
    if (!context.mounted) return;
    var materialId = question == null
        ? (materials.isEmpty ? null : _int(materials.first['id']))
        : (question['material_id'] == null
              ? null
              : _int(question['material_id']));
    var mediaId = _map(question?['media'])['id'] == null
        ? null
        : _int(_map(question?['media'])['id']);
    List<AdminJson> mediaRows = [];
    if (materialId != null) {
      try {
        final detail = await widget.api.getMaterialDetail(materialId);
        mediaRows = _maps(detail['media'])
            .where((m) => _string(m['media_type']) == 'image')
            .toList();
      } catch (error) {
        if (context.mounted)
          _showMessage(context, _message(error), isError: true);
        order.dispose();
        text.dispose();
        explanation.dispose();
        for (final controller in optionControllers) {
          controller.dispose();
        }
        return;
      }
    }
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(question == null ? 'Tambah Soal' : 'Edit Soal'),
          content: SizedBox(
            width: 720,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: order,
                      decoration: const InputDecoration(
                        labelText: 'Urutan Soal',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => int.tryParse(v ?? '') == null
                          ? 'Masukkan urutan angka.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int?>(
                      value: materialId,
                      decoration: const InputDecoration(
                        labelText: 'Materi Terkait',
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tidak terkait materi'),
                        ),
                        ...materials.map(
                          (m) => DropdownMenuItem<int?>(
                            value: _int(m['id']),
                            child: Text(
                              _string(m['title']),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) async {
                        setDialogState(() {
                          materialId = value;
                          mediaRows = [];
                          mediaId = null;
                        });
                        if (value != null) {
                          final detail = await widget.api.getMaterialDetail(
                            value,
                          );
                          if (dialogContext.mounted) {
                            setDialogState(
                              () => mediaRows = _maps(detail['media'])
                                  .where(
                                    (m) => _string(m['media_type']) == 'image',
                                  )
                                  .toList(),
                            );
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: text,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Pertanyaan',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Pertanyaan wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int?>(
                      value: mediaId,
                      decoration: const InputDecoration(
                        labelText: 'Gambar Isyarat (opsional)',
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tanpa gambar'),
                        ),
                        ...mediaRows.map(
                          (m) => DropdownMenuItem<int?>(
                            value: _int(m['id']),
                            child: Text(
                              _string(
                                m['caption'],
                                fallback: 'Gambar ${m['id']}',
                              ),
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => setDialogState(() => mediaId = v),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Pilihan dan kunci jawaban',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...List.generate(
                      3,
                      (i) => Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: optionControllers[i],
                              decoration: InputDecoration(
                                labelText:
                                    'Pilihan ${String.fromCharCode(65 + i)}',
                              ),
                            ),
                          ),
                          Radio<int>(
                            value: i,
                            groupValue: correctIndex,
                            onChanged: (v) =>
                                setDialogState(() => correctIndex = v ?? 0),
                          ),
                          const Text('Benar'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: explanation,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Penjelasan Jawaban',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate())
                  Navigator.pop(dialogContext, true);
              },
              child: const Text('Simpan Soal'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final filledOptionIndexes = List.generate(
        3,
        (i) => i,
      ).where((i) => optionControllers[i].text.trim().isNotEmpty).toList();
      if (filledOptionIndexes.length < 2 ||
          !filledOptionIndexes.contains(correctIndex)) {
        if (context.mounted) {
          _showMessage(
            context,
            'Isi minimal dua pilihan dan pilih satu jawaban benar.',
            isError: true,
          );
        }
        order.dispose();
        text.dispose();
        explanation.dispose();
        for (final controller in optionControllers) {
          controller.dispose();
        }
        return;
      }
      final payload = <String, Object?>{
        'quiz_version_id': versionId,
        'material_id': materialId,
        'media_id': mediaId,
        'question_text': text.text.trim(),
        'explanation': explanation.text.trim(),
        'display_order': int.parse(order.text.trim()),
        'options': filledOptionIndexes
            .map(
              (i) => {
                'option_text': optionControllers[i].text.trim(),
                'media_id': null,
                'is_correct': i == correctIndex,
                'display_order': i + 1,
              },
            )
            .toList(),
      };
      try {
        if (question == null) {
          await widget.api.createQuestion(payload);
        } else {
          await widget.api.updateQuestion({
            'question_id': _int(question['id']),
            ...payload,
          });
        }
        if (context.mounted) {
          _showMessage(context, 'Pertanyaan berhasil disimpan.');
          _refresh();
        }
      } catch (error) {
        if (context.mounted)
          _showMessage(context, _message(error), isError: true);
      }
    }
    order.dispose();
    text.dispose();
    explanation.dispose();
    for (final controller in optionControllers) {
      controller.dispose();
    }
  }

  Future<void> _deleteQuestion(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Pertanyaan'),
        content: const Text(
          'Pertanyaan hanya dapat dihapus dari versi kerja yang belum tersedia dan belum memiliki riwayat jawaban.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.deleteQuestion(id);
      if (mounted) {
        _showMessage(context, 'Pertanyaan berhasil dihapus.');
        _refresh();
      }
    } catch (error) {
      if (mounted) _showMessage(context, _message(error), isError: true);
    }
  }

  Future<void> _finalizeVersion(int versionId) async {
    try {
      await widget.api.finalizeQuizVersion(versionId);
      if (mounted) {
        _showMessage(
          context,
          'Kuis berhasil disimpan dan tersedia bagi pelajar.',
        );
        _refresh();
      }
    } catch (error) {
      if (mounted) _showMessage(context, _message(error), isError: true);
    }
  }
}

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key, required this.api});

  final AdminManagementApiClient api;

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  late Future<List<AdminJson>> _future;
  String _search = '';
  String _status = 'all';

  @override
  void initState() {
    super.initState();
    _future = widget.api.getUsers();
  }

  void _refresh() => setState(() => _future = widget.api.getUsers());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AdminJson>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const _LoadingPanel();
        if (snapshot.hasError || !snapshot.hasData)
          return _ErrorPanel(
            message: _message(snapshot.error),
            onRetry: _refresh,
          );
        final all = snapshot.data!;
        final rows = all.where((user) {
          final roles =
              (user['roles'] as List?)?.whereType<String>().toList() ?? [];
          final isLearner = roles.contains('learner');
          final status = _string(user['account_status']);
          return isLearner &&
              (_search.isEmpty ||
                  '${_string(user['display_name'])} ${_string(user['username'])}'
                      .toLowerCase()
                      .contains(_search.toLowerCase())) &&
              (_status == 'all' || status == _status);
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PageTitle(
              eyebrow: 'ADMIN  â€º  PENGGUNA',
              title: 'Kelola Pengguna',
              subtitle: 'Lihat akun pengguna dan perkembangan belajarnya.',
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final search = _SearchBox(
                  hint: 'Cari nama atau nama pengguna',
                  onChanged: (v) => setState(() => _search = v),
                );
                final statusFilter = DropdownButtonFormField<String>(
                  value: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Semua Status'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Semua Status')),
                    DropdownMenuItem(value: 'active', child: Text('Aktif')),
                    DropdownMenuItem(
                      value: 'inactive',
                      child: Text('Nonaktif'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? 'all'),
                );

                if (constraints.maxWidth < 720) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      search,
                      const SizedBox(height: 10),
                      statusFilter,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: search),
                    const SizedBox(width: 12),
                    SizedBox(width: 170, child: statusFilter),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rows.isEmpty)
                    const _EmptyPanel(
                      text: 'Belum ada pengguna yang cocok dengan pencarian atau filter.',
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: const WidgetStatePropertyAll(_sky),
                        columns: const [
                          DataColumn(label: Text('Nama Tampilan')),
                          DataColumn(label: Text('Nama Pengguna')),
                          DataColumn(label: Text('Tanggal Bergabung')),
                          DataColumn(label: Text('Status Akun')),
                          DataColumn(label: Text('Aksi')),
                        ],
                        rows: rows
                            .map(
                              (user) => DataRow(
                                cells: [
                                  DataCell(
                                    Text(
                                      _string(user['display_name']),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  DataCell(Text(_string(user['username']))),
                                  DataCell(Text(_date(user['created_at']))),
                                  DataCell(
                                    _StatusPill(
                                      _string(user['account_status']) ==
                                              'active'
                                          ? 'Aktif'
                                          : 'Nonaktif',
                                      tone:
                                          _string(user['account_status']) ==
                                              'active'
                                          ? _Tone.green
                                          : _Tone.purple,
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextButton(
                                          onPressed: () =>
                                              _showUserDetail(context, user),
                                          child: const Text('Detail'),
                                        ),
                                        TextButton(
                                          onPressed: () => _showUserProgress(
                                            context,
                                            _int(user['id']),
                                          ),
                                          child: const Text('Lihat Progres'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  const SizedBox(height: 8),
                  const _Notice(
                    icon: Icons.info_outline_rounded,
                    text: 'Status akun ditampilkan dari database. Perubahan aktif/nonaktif belum tersedia pada API pengelolaan pengguna.',
                    tone: _Tone.gold,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _showUserDetail(BuildContext context, AdminJson user) {
    final roles =
        (user['roles'] as List?)?.whereType<String>().join(', ') ?? '-';
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Detail Pengguna'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailLine('Nama tampilan', _string(user['display_name'])),
              _DetailLine('Nama pengguna', _string(user['username'])),
              _DetailLine('Role', roles),
              _DetailLine('Status akun', _string(user['account_status'])),
              _DetailLine('Tanggal bergabung', _date(user['created_at'])),
              _DetailLine('ID akun', _int(user['id']).toString()),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _showUserProgress(BuildContext context, int userId) async {
    try {
      final data = await widget.api.getUserProgress(userId);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) {
          final user = _map(data['user']);
          final materials = _map(data['materials']);
          final quizzes = _map(data['quizzes']);
          final practice = _map(data['practice']);
          return AlertDialog(
            title: Text('Progres ${_string(user['display_name'])}'),
            content: SizedBox(
              width: 500,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DetailLine(
                    'Materi selesai',
                    '${_int(materials['completed'])} dari ${_int(materials['total'])}',
                  ),
                  _DetailLine(
                    'Materi sedang dipelajari',
                    '${_int(materials['in_progress'])}',
                  ),
                  _DetailLine(
                    'Kuis selesai',
                    '${_int(quizzes['completed_attempts'])} percobaan',
                  ),
                  _DetailLine(
                    'Rata-rata nilai kuis',
                    _score(quizzes['average_score']),
                  ),
                  _DetailLine(
                    'Sesi latihan',
                    '${_int(practice['total_sessions'])}',
                  ),
                  const SizedBox(height: 8),
                  const _Notice(
                    icon: Icons.videocam_outlined,
                    text: 'Latihan kamera mencatat aktivitas, bukan penilaian ketepatan isyarat.',
                    tone: _Tone.gold,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Tutup'),
              ),
            ],
          );
        },
      );
    } catch (error) {
      if (context.mounted)
        _showMessage(context, _message(error), isError: true);
    }
  }
}

class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key, required this.api});

  final AdminManagementApiClient api;

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  late Future<List<_LearnerReport>> _future;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _loadReports();
  }

  Future<List<_LearnerReport>> _loadReports() async {
    final users = await widget.api.getUsers();
    final learners = users.where((user) {
      final roles = (user['roles'] as List?)?.whereType<String>() ?? const [];
      return roles.contains('learner');
    }).toList();
    final reports = <_LearnerReport>[];
    for (final user in learners) {
      final data = await widget.api.getUserProgress(_int(user['id']));
      reports.add(_LearnerReport(user: user, progress: data));
    }
    return reports;
  }

  void _refresh() => setState(_load);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_LearnerReport>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const _LoadingPanel();
        if (snapshot.hasError || !snapshot.hasData)
          return _ErrorPanel(
            message: _message(snapshot.error),
            onRetry: _refresh,
          );
        final reports = snapshot.data!;
        final filtered = reports
            .where(
              (r) =>
                  '${_string(r.user['display_name'])} ${_string(r.user['username'])}'
                      .toLowerCase()
                      .contains(_search.toLowerCase()),
            )
            .toList();
        final totalMaterials = reports.fold<int>(
          0,
          (sum, r) => sum + _int(_map(r.progress['materials'])['completed']),
        );
        final totalQuizzes = reports.fold<int>(
          0,
          (sum, r) =>
              sum + _int(_map(r.progress['quizzes'])['completed_attempts']),
        );
        final totalPractice = reports.fold<int>(
          0,
          (sum, r) =>
              sum + _int(_map(r.progress['practice'])['total_sessions']),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PageTitle(
              eyebrow: 'ADMIN  â€º  LAPORAN PROGRES',
              title: 'Laporan Progres',
              subtitle: 'Pantau materi yang dipelajari, hasil kuis, dan kegiatan latihan.',
              action: IconButton(
                tooltip: 'Muat ulang laporan',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded, color: _blue),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _SearchBox(
                    hint: 'Cari pengguna',
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                const SizedBox(width: 12),
                _CountPill('Seluruh waktu'),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Total seluruh aktivitas yang tercatat',
              style: TextStyle(fontWeight: FontWeight.w700, color: _navy),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final count = width > 850
                    ? 3
                    : width > 520
                    ? 2
                    : 1;
                final gap = 10.0;
                final cardWidth = (width - gap * (count - 1)) / count;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    _ReportStat(
                      width: cardWidth,
                      label: 'Materi Diselesaikan',
                      value: '$totalMaterials',
                      icon: Icons.menu_book_outlined,
                    ),
                    _ReportStat(
                      width: cardWidth,
                      label: 'Kuis Dikerjakan',
                      value: '$totalQuizzes',
                      icon: Icons.fact_check_outlined,
                    ),
                    _ReportStat(
                      width: cardWidth,
                      label: 'Sesi Latihan',
                      value: '$totalPractice',
                      icon: Icons.videocam_outlined,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _Panel(
              title: 'Ringkasan per Pengguna',
              child: filtered.isEmpty
                  ? const _EmptyPanel(text: 'Belum ada data progres pengguna.')
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: const WidgetStatePropertyAll(_sky),
                        columns: const [
                          DataColumn(label: Text('Pengguna')),
                          DataColumn(label: Text('Materi Selesai')),
                          DataColumn(label: Text('Kuis Dikerjakan')),
                          DataColumn(label: Text('Rata-rata Nilai Kuis')),
                          DataColumn(label: Text('Sesi Latihan')),
                          DataColumn(label: Text('Aksi')),
                        ],
                        rows: filtered.map((r) {
                          final materials = _map(r.progress['materials']);
                          final quizzes = _map(r.progress['quizzes']);
                          final practice = _map(r.progress['practice']);
                          return DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  _string(r.user['display_name']),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(Text('${_int(materials['completed'])}')),
                              DataCell(
                                Text('${_int(quizzes['completed_attempts'])}'),
                              ),
                              DataCell(Text(_score(quizzes['average_score']))),
                              DataCell(
                                Text('${_int(practice['total_sessions'])}'),
                              ),
                              DataCell(
                                TextButton(
                                  onPressed: () =>
                                      _showReportDetail(context, r),
                                  child: const Text('Lihat Rincian'),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            _Panel(title: 'Aktivitas Terbaru', child: _recentActivity(reports)),
            const SizedBox(height: 10),
            const _Notice(
              icon: Icons.info_outline_rounded,
              text: 'Data ditampilkan berdasarkan seluruh riwayat yang tersedia. API saat ini belum menyediakan filter rentang tanggal atau tahap. Sesi latihan tidak menunjukkan skor ketepatan isyarat.',
              tone: _Tone.gold,
            ),
          ],
        );
      },
    );
  }

  Widget _recentActivity(List<_LearnerReport> reports) {
    final events = <_ActivityRow>[];
    for (final report in reports) {
      final name = _string(report.user['display_name']);
      final materials = _maps(_map(report.progress['materials'])['recent']);
      final quizzes = _maps(_map(report.progress['quizzes'])['recent']);
      final practice = _maps(_map(report.progress['practice'])['recent']);
      for (final item in materials) {
        events.add(
          _ActivityRow(
            user: name,
            activity: _string(item['progress_status']) == 'completed'
                ? 'Belajar materi'
                : 'Membuka materi',
            material: _string(item['title']),
            date: _string(item['updated_at']),
            result: _string(item['progress_status']) == 'completed'
                ? 'Ditandai selesai'
                : 'Sedang dipelajari',
          ),
        );
      }
      for (final item in quizzes) {
        events.add(
          _ActivityRow(
            user: name,
            activity: 'Mengerjakan kuis',
            material: _string(item['quiz_title']),
            date: _string(
              item['completed_at'],
              fallback: _string(item['started_at']),
            ),
            result: _string(item['attempt_status']) == 'completed'
                ? 'Nilai ${_score(item['score'])} Â· Percobaan ke-${_int(item['attempt_number'])}'
                : _string(item['attempt_status']),
          ),
        );
      }
      for (final item in practice) {
        events.add(
          _ActivityRow(
            user: name,
            activity: _string(item['practice_type']) == 'camera'
                ? 'Latihan kamera'
                : 'Latihan terpandu',
            material: _string(item['material_title']),
            date: _string(
              item['ended_at'],
              fallback: _string(item['started_at']),
            ),
            result: item['ended_at'] == null
                ? 'Sedang berlangsung'
                : _string(item['assessment_status']) == 'not_assessed'
                ? 'Selesai berlatih Â· Belum dinilai'
                : _string(item['assessment_status']),
          ),
        );
      }
    }
    events.sort((a, b) => _dateValue(b.date).compareTo(_dateValue(a.date)));
    final latest = events.take(8).toList();
    if (latest.isEmpty)
      return const _EmptyPanel(text: 'Belum ada aktivitas yang tercatat.');
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: const WidgetStatePropertyAll(_sky),
        columns: const [
          DataColumn(label: Text('Pengguna')),
          DataColumn(label: Text('Aktivitas')),
          DataColumn(label: Text('Materi / Kuis')),
          DataColumn(label: Text('Tanggal')),
          DataColumn(label: Text('Hasil')),
        ],
        rows: latest
            .map(
              (e) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      e.user,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  DataCell(Text(e.activity)),
                  DataCell(Text(e.material)),
                  DataCell(Text(_date(e.date))),
                  DataCell(Text(e.result)),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  void _showReportDetail(BuildContext context, _LearnerReport report) {
    final materials = _map(report.progress['materials']);
    final quizzes = _map(report.progress['quizzes']);
    final practice = _map(report.progress['practice']);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Rincian ${_string(report.user['display_name'])}'),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailLine(
                'Materi selesai',
                '${_int(materials['completed'])} dari ${_int(materials['total'])}',
              ),
              _DetailLine(
                'Sedang dipelajari',
                '${_int(materials['in_progress'])}',
              ),
              _DetailLine('Belum dimulai', '${_int(materials['not_started'])}'),
              _DetailLine(
                'Percobaan kuis selesai',
                '${_int(quizzes['completed_attempts'])}',
              ),
              _DetailLine(
                'Rata-rata nilai kuis',
                _score(quizzes['average_score']),
              ),
              _DetailLine(
                'Total sesi latihan',
                '${_int(practice['total_sessions'])}',
              ),
              _DetailLine(
                'Sesi latihan selesai',
                '${_int(practice['completed_sessions'])}',
              ),
              _DetailLine(
                'Durasi latihan',
                _duration(_int(practice['total_duration_seconds'])),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }
}

class _LearnerReport {
  const _LearnerReport({required this.user, required this.progress});
  final AdminJson user;
  final AdminJson progress;
}

class _ActivityRow {
  const _ActivityRow({
    required this.user,
    required this.activity,
    required this.material,
    required this.date,
    required this.result,
  });
  final String user;
  final String activity;
  final String material;
  final String date;
  final String result;
}

class _PageTitle extends StatelessWidget {
  const _PageTitle({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final titleContent = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _gold,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                eyebrow,
                style: const TextStyle(
                  color: Color(0xFF79530A),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: _navy, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: _muted, height: 1.35)),
          ],
        );

        if (action == null) return titleContent;
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titleContent,
              const SizedBox(height: 12),
              Align(alignment: Alignment.centerRight, child: action!),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: titleContent),
            const SizedBox(width: 12),
            Padding(padding: const EdgeInsets.only(top: 22), child: action!),
          ],
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.title, this.subtitle});

  final Widget child;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A17345F),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: const TextStyle(
                color: _navy,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: const TextStyle(color: _muted)),
            ],
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 14,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.label, {required this.tone});

  final String label;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final colors = switch (tone) {
      _Tone.green => (const Color(0xFFD9F7EE), const Color(0xFF13765D)),
      _Tone.blue => (const Color(0xFFDDEEFF), const Color(0xFF145DB8)),
      _Tone.gold => (const Color(0xFFFFF0B9), const Color(0xFF8B6500)),
      _Tone.purple => (const Color(0xFFF0DFFF), const Color(0xFF76519A)),
      _Tone.red => (const Color(0xFFFFE1E1), const Color(0xFFA33A3A)),
      _Tone.gray => (const Color(0xFFE8EDF3), const Color(0xFF5D6B7C)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.$2,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

enum _Tone { green, blue, gold, purple, red, gray }

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    this.tone = _Tone.gold,
  });

  final IconData icon;
  final String text;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final background = tone == _Tone.gold
        ? const Color(0xFFFFF4D2)
        : const Color(0xFFE8F4FF);
    final foreground = tone == _Tone.gold
        ? const Color(0xFF805A13)
        : const Color(0xFF315D88);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: foreground.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: foreground, height: 1.4, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: _sky,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: _blue,
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _SmallTag extends StatelessWidget {
  const _SmallTag(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(
      label,
      style: const TextStyle(
        fontSize: 10,
        color: _blue,
        fontWeight: FontWeight.w700,
      ),
    ),
    backgroundColor: _sky,
    side: BorderSide.none,
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
  );
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 145,
          child: Text(
            label,
            style: const TextStyle(color: _muted, fontSize: 13),
          ),
        ),
        const Text(':  '),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: _navy,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ],
    ),
  );
}

class _LoadingPanel extends StatelessWidget {
  const _LoadingPanel();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 100),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: _blue),
          SizedBox(height: 12),
          Text('Memuat data dari server...', style: TextStyle(color: _muted)),
        ],
      ),
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      children: [
        const Icon(Icons.cloud_off_rounded, size: 38, color: _muted),
        const SizedBox(height: 8),
        const Text(
          'Data belum dapat dimuat',
          style: TextStyle(
            color: _navy,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba Lagi'),
        ),
      ],
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: _Notice(
      icon: Icons.error_outline_rounded,
      text: message,
      tone: _Tone.red,
    ),
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _muted),
      ),
    ),
  );
}

class _ReportStat extends StatelessWidget {
  const _ReportStat({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
  });
  final double width;
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _sky,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _blue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

String _message(Object? error) {
  if (error == null) return 'Terjadi kesalahan yang belum diketahui.';
  if (error is FormatException) return error.message.toString();
  return error.toString().replaceFirst('Exception: ', '');
}

void _showMessage(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError
          ? const Color(0xFFB33B3B)
          : const Color(0xFF16785D),
    ),
  );
}

String _string(Object? value, {String fallback = ''}) =>
    value is String && value.trim().isNotEmpty ? value : fallback;

int _int(Object? value) => value is int
    ? value
    : value is num
    ? value.toInt()
    : int.tryParse('$value') ?? 0;

AdminJson _map(Object? value) {
  if (value is Map<String, dynamic>) return Map<String, Object?>.from(value);
  if (value is Map<String, Object?>) return value;
  return <String, Object?>{};
}

List<AdminJson> _maps(Object? value) {
  if (value is! List) return [];
  return value.map(_map).toList(growable: false);
}

String _date(Object? value) {
  final date = _dateValue(value);
  if (date == DateTime.fromMillisecondsSinceEpoch(0))
    return _string(value, fallback: '-');
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

DateTime _dateValue(Object? value) {
  if (value is! String || value.isEmpty)
    return DateTime.fromMillisecondsSinceEpoch(0);
  return DateTime.tryParse(value.replaceFirst(' ', 'T')) ??
      DateTime.fromMillisecondsSinceEpoch(0);
}

String _score(Object? value) {
  if (value == null) return 'â€”';
  final number = value is num ? value.toDouble() : double.tryParse('$value');
  if (number == null) return 'â€”';
  return number == number.roundToDouble()
      ? number.toStringAsFixed(0)
      : number.toStringAsFixed(1);
}

String _duration(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (hours > 0) return '$hours jam $minutes menit';
  if (minutes > 0) return '$minutes menit';
  return '$seconds detik';
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final megabytes = bytes / (1024 * 1024);
  if (megabytes >= 1) return '${megabytes.toStringAsFixed(1)} MB';
  return '${(bytes / 1024).toStringAsFixed(1)} KB';
}
