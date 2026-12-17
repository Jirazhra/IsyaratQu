import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/admin_management_api.dart';
import 'package:isyaratqu_frontend/app/auth/api_transport.dart';
import 'package:isyaratqu_frontend/app/pages/admin_hijaiyah_batch_import_page.dart';
import 'package:isyaratqu_frontend/app/pages/admin_management_pages.dart';

void main() {
  testWidgets('Admin material page opens manifest preview without writing', (
    tester,
  ) async {
    final transport = _BatchImportTransport();
    final api = _client(transport);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: AdminMaterialsPage(api: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batch Import Hijaiyah'));
    await tester.pumpAndSettle();

    expect(find.text('Total: 32'), findsOneWidget);
    expect(find.text('Existing: 5'), findsOneWidget);
    expect(find.text('Siap impor: 0'), findsOneWidget);
    expect(find.text('Belum lengkap: 27'), findsOneWidget);
    expect(find.text('1. Alif · ا'), findsOneWidget);
    expect(find.text('32. Ta Marbuta · ة'), findsOneWidget);
    expect(find.text('Import Materi Siap (0)'), findsOneWidget);
    expect(transport.writeRequests, isEmpty);
  });

  testWidgets('verified and complete entry imports in API order', (
    tester,
  ) async {
    final transport = _BatchImportTransport();
    final api = _client(transport);
    var refreshed = false;
    final uploadAttempts = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminHijaiyahBatchImportPage(
              api: api,
              onBack: () {},
              onImported: () => refreshed = true,
              loadManifest: () async => _testManifest,
              loadAsset: (path) async {
                if (path.endsWith('3. SA.png')) {
                  return Uint8List.fromList([1, 2, 3]);
                }
                throw const FormatException('Fixture asset tidak disediakan.');
              },
              uploadAsset: (materialId, file, caption) async {
                expect(materialId, 70);
                expect(file.name, '3. SA.png');
                expect(caption, 'Batch Hijaiyah: Tsa');
                uploadAttempts.add('attempt-${uploadAttempts.length + 1}');
                if (uploadAttempts.length == 1) {
                  throw const FormatException('Simulasi upload gagal.');
                }
                transport.events.add('UPLOAD /api/admin/material-media');
                return {
                  'media': {'id': 501},
                };
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final tsaCard = find.byType(Card).at(3);
    final editButton = find.descendant(
      of: tsaCard,
      matching: find.text('Lengkapi data materi'),
    );
    await tester.ensureVisible(editButton);
    await tester.tap(editButton);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('instruction-3')),
      'Amati bentuk pada gambar pedoman.',
    );
    await tester.enterText(find.byKey(const ValueKey('page-3')), '15');
    final pageVerification = find.descendant(
      of: tsaCard,
      matching: find.text(
        'Saya sudah mencocokkan halaman cetak dengan pedoman.',
      ),
    );
    await tester.ensureVisible(pageVerification);
    await tester.tap(pageVerification);
    await tester.pumpAndSettle();
    final importButton = find.text('Import Materi Siap (1)');
    await tester.ensureVisible(importButton);
    await tester.tap(importButton);
    await tester.pumpAndSettle();

    expect(find.text('Gagal'), findsOneWidget);
    final retryButton = find.text('Retry materi ini');
    await tester.ensureVisible(retryButton);
    await tester.tap(retryButton);
    await tester.pumpAndSettle();

    expect(
      transport.events,
      containsAllInOrder([
        'GET /api/admin/categories',
        'GET /api/admin/materials',
        'GET /api/admin/materials',
        'POST /api/admin/materials',
        'GET /api/admin/material-media',
        'GET /api/admin/categories',
        'GET /api/admin/materials',
        'GET /api/admin/materials',
        'GET /api/admin/material-media',
        'UPLOAD /api/admin/material-media',
        'GET /api/admin/material-references',
        'POST /api/admin/material-references',
        'POST /api/admin/materials/finalize',
      ]),
    );
    expect(uploadAttempts, ['attempt-1', 'attempt-2']);
    expect(transport.createdMaterial?['arabic_text'], 'ث');
    expect(transport.createdReference?['page_number'], '15');
    expect(find.text('Tersedia'), findsOneWidget);
    expect(refreshed, isTrue);
  });
}

AdminManagementApiClient _client(_BatchImportTransport transport) =>
    AdminManagementApiClient(
      accessToken: () => 'admin-test-session',
      transport: transport,
    );

final _testManifest = [
  'kelompok,urutan_dalam_kelompok,nama_huruf,teks_arab,file_asset_persis',
  'Huruf dasar,1,Alif,ا,0. ALIF.png',
  'Huruf dasar,2,Ba,ب,1. BA.png',
  'Huruf dasar,3,Ta,ت,2. TA.png',
  'Huruf dasar,4,Tsa,ث,3. SA.png',
  'Huruf dasar,5,Jim,ج,4. JIM.png',
  'Huruf dasar,6,Ha,ح,5. HA.png',
  'Huruf dasar,7,Kha,خ,6. KHA.png',
  'Huruf dasar,8,Dal,د,7. DAL.png',
  'Huruf dasar,9,Dzal,ذ,8. ZAL.png',
  'Huruf dasar,10,Ra,ر,9. RA.png',
  'Huruf dasar,11,Zai,ز,10. ZAI.png',
  'Huruf dasar,12,Sin,س,11. SIN.png',
  'Huruf dasar,13,Syin,ش,12. SYIN.png',
  'Huruf dasar,14,Sad,ص,13. SAD.png',
  'Huruf dasar,15,Dad,ض,14. DAD.png',
  'Huruf dasar,16,Tha,ط,15. THA.png',
  'Huruf dasar,17,Zha,ظ,16. ZHA.png',
  'Huruf dasar,18,Ain,ع,17. AIN.png',
  'Huruf dasar,19,Ghain,غ,18. GHAIN.png',
  'Huruf dasar,20,Fa,ف,19. FA.png',
  'Huruf dasar,21,Qaf,ق,20. QAF.png',
  'Huruf dasar,22,Kaf,ك,21. KAF.png',
  'Huruf dasar,23,Lam,ل,22. LAM.png',
  'Huruf dasar,24,Mim,م,23. MIM.png',
  'Huruf dasar,25,Nun,ن,24. NUN.png',
  'Huruf dasar,26,Wau,و,25. WAU.png',
  'Huruf dasar,27,Ha (h),ه,26. HA2.png',
  'Huruf dasar,28,Ya,ي,27. YA.png',
  'Bentuk tambahan,1,Lam-Alif,لا,28. LAM ALIF.png',
  'Bentuk tambahan,2,Hamzah,ء,29. HAMZAH.png',
  'Bentuk tambahan,3,Alif Maqsura,ى,30. ALIF MAQSURA.png',
  'Bentuk tambahan,4,Ta Marbuta,ة,31. TA MARBUTA.png',
].join('\n');

class _BatchImportTransport implements ApiTransport {
  final events = <String>[];
  final materials = <Map<String, Object?>>[
    {
      'id': 60,
      'category_id': 12,
      'title': 'Huruf Alif',
      'arabic_text': 'ا',
      'publication_status': 'published',
    },
    {
      'id': 61,
      'category_id': 12,
      'title': 'Huruf Ba',
      'arabic_text': 'ب',
      'publication_status': 'published',
    },
    {
      'id': 62,
      'category_id': 12,
      'title': 'Huruf Ta',
      'arabic_text': 'ت',
      'publication_status': 'published',
    },
    {
      'id': 63,
      'category_id': 12,
      'title': 'Huruf Jim',
      'arabic_text': 'ج',
      'publication_status': 'published',
    },
    {
      'id': 64,
      'category_id': 12,
      'title': 'Huruf Dal',
      'arabic_text': 'د',
      'publication_status': 'published',
    },
  ];
  Map<String, Object?>? createdMaterial;
  Map<String, Object?>? createdReference;

  List<String> get writeRequests => events
      .where((event) => event.startsWith('POST ') || event.startsWith('PUT '))
      .toList();

  @override
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  }) async {
    final key = '${method.toUpperCase()} ${uri.path}';
    events.add(key);
    Object data;
    switch (key) {
      case 'GET /api/admin/categories':
        data = {
          'categories': [
            {'id': 12, 'name': 'Kenali Huruf', 'slug': 'kenali-huruf'},
          ],
        };
      case 'GET /api/admin/materials':
        data = uri.queryParameters.containsKey('id')
            ? {'material': materials.singleWhere((item) => item['id'] == 70)}
            : {'materials': materials};
      case 'POST /api/admin/materials':
        createdMaterial = body;
        final item = {'id': 70, ...?body, 'publication_status': 'draft'};
        materials.add(item);
        data = {
          'material': {'id': 70},
        };
      case 'GET /api/admin/material-media':
        data = {'media': <Object>[]};
      case 'GET /api/admin/material-references':
        data = {'references': <Object>[]};
      case 'POST /api/admin/material-references':
        createdReference = body;
        data = {
          'reference': {'id': 901},
        };
      case 'POST /api/admin/materials/finalize':
        for (final item in materials) {
          if (item['id'] == body?['material_id']) {
            item['publication_status'] = 'published';
          }
        }
        data = {'publication_status': 'published'};
      default:
        data = <String, Object?>{};
    }
    return ApiTransportResponse(
      statusCode: key == 'POST /api/admin/materials' ? 201 : 200,
      body: jsonEncode({'success': true, 'data': data}),
    );
  }
}
