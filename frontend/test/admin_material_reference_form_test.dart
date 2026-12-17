import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/admin_management_api.dart';
import 'package:isyaratqu_frontend/app/auth/api_transport.dart';
import 'package:isyaratqu_frontend/app/pages/admin_management_pages.dart';

void main() {
  testWidgets('material reference form sends institution and printed page', (
    tester,
  ) async {
    final transport = _MaterialFormTransport();
    final api = AdminManagementApiClient(
      accessToken: () => 'test-admin-token',
      transport: transport,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: AdminMaterialsPage(api: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Materi'));
    await tester.pumpAndSettle();

    await _enterField(tester, 'Judul Materi', 'Huruf Uji');
    await _enterField(tester, 'Huruf atau Teks Arab', 'ا');
    await _enterField(tester, 'Petunjuk Belajar', 'Amati contoh isyarat.');
    await _enterField(tester, 'Nama Sumber Rujukan', 'Pedoman Membaca');
    await _enterField(
      tester,
      'Institusi Penerbit',
      'LPMQ Kementerian Agama RI',
    );
    await _enterField(tester, 'Halaman cetak', '15');
    await _enterField(tester, 'Tahun', '2022');
    await _enterField(tester, 'Catatan Rujukan', 'Indeks PDF: 23');

    await tester.ensureVisible(find.text('Simpan Materi'));
    await tester.tap(find.text('Simpan Materi'));
    await tester.pumpAndSettle();

    expect(transport.referencePayload, {
      'material_id': 70,
      'source_title': 'Pedoman Membaca',
      'institution': 'LPMQ Kementerian Agama RI',
      'page_number': '15',
      'publication_year': 2022,
      'notes': 'Indeks PDF: 23',
    });
    expect(transport.finalized, isTrue);
    expect(
      find.text(
        'Materi berhasil disimpan dan sekarang tersedia di halaman pelajar.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('does not show save success without published confirmation', (
    tester,
  ) async {
    final transport = _MaterialFormTransport(confirmPublished: false);
    final api = AdminManagementApiClient(
      accessToken: () => 'test-admin-token',
      transport: transport,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: AdminMaterialsPage(api: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Materi'));
    await tester.pumpAndSettle();

    await _enterField(tester, 'Judul Materi', 'Huruf Uji');
    await _enterField(tester, 'Huruf atau Teks Arab', 'ا');
    await _enterField(tester, 'Petunjuk Belajar', 'Amati contoh isyarat.');
    await _enterField(tester, 'Nama Sumber Rujukan', 'Pedoman Membaca');
    await _enterField(tester, 'Halaman cetak', '15');
    await tester.ensureVisible(find.text('Simpan Materi'));
    await tester.tap(find.text('Simpan Materi'));
    await tester.pumpAndSettle();

    expect(find.textContaining('belum mengonfirmasi'), findsOneWidget);
    expect(
      find.text(
        'Materi berhasil disimpan dan sekarang tersedia di halaman pelajar.',
      ),
      findsNothing,
    );
  });
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.ancestor(
    of: find.text(label).first,
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(field.first);
  await tester.pumpAndSettle();
  await tester.enterText(field.first, value);
}

class _MaterialFormTransport implements ApiTransport {
  _MaterialFormTransport({this.confirmPublished = true});

  final bool confirmPublished;
  Map<String, Object?>? referencePayload;
  bool finalized = false;

  @override
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  }) async {
    final response = switch ('${method.toUpperCase()} ${uri.path}') {
      'GET /api/admin/categories' => {
        'categories': [
          {'id': 12, 'name': 'Kenali Huruf'},
        ],
      },
      'GET /api/admin/materials' => {'materials': <Object>[]},
      'POST /api/admin/materials' => {
        'material': {'id': 70},
      },
      'POST /api/admin/material-references' => (() {
        referencePayload = body;
        return {
          'reference': {'id': 90},
        };
      })(),
      'POST /api/admin/materials/finalize' => (() {
        finalized = true;
        return confirmPublished ? {'publication_status': 'published'} : {};
      })(),
      _ => <String, Object?>{},
    };

    return ApiTransportResponse(
      statusCode: method == 'POST' && uri.path == '/api/admin/materials'
          ? 201
          : 200,
      body: jsonEncode({'success': true, 'data': response}),
    );
  }
}
