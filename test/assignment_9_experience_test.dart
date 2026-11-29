import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/screens/experience_detail_screen.dart';
import 'package:myportofolio_mobile/screens/experience_form.dart';
import 'package:myportofolio_mobile/screens/experience_list_screen.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _experienceJson({
  String id = 'uuid-1',
  String title = 'Asisten Dosen PBP',
  String category = 'part-time',
  Object? thumbnail = '',
  bool ongoing = true,
}) => {
  'id': id,
  'title': title,
  'description': 'Membantu sesi praktikum.',
  'category': category,
  'category_display': 'Part-Time',
  'thumbnail': thumbnail,
  'started_at': '2026-09-01T08:30:00Z',
  'ended_at': ongoing ? null : '2026-12-01T08:30:00Z',
  'is_ongoing': ongoing,
  'star_count': 2,
  'is_starred': false,
  'starred_by_names': 'owner, editor',
};

void main() {
  group('Experience model', () {
    test('fromJson membaca snake_case, enum, tanggal, dan nilai default', () {
      final experience = Experience.fromJson(
        _experienceJson(thumbnail: null, category: 'full-time'),
      );

      expect(experience.id, 'uuid-1');
      expect(experience.category, ExperienceCategory.fullTime);
      expect(experience.categoryDisplay, 'Part-Time');
      expect(experience.categoryLabel, 'Part-Time');
      expect(experience.thumbnail, '');
      expect(experience.startedAt, DateTime.utc(2026, 9, 1, 8, 30));
      expect(experience.endedAt, isNull);
      expect(experience.isOngoing, isTrue);
      expect(experience.starCount, 2);
      expect(experience.starredByNames, 'owner, editor');
    });

    test('toJson hanya mengirim field yang boleh ditulis klien', () {
      final json = Experience.fromJson(_experienceJson()).toJson();

      expect(json, {
        'title': 'Asisten Dosen PBP',
        'description': 'Membantu sesi praktikum.',
        'category': 'part-time',
        'thumbnail': '',
      });
    });

    test('field opsional memakai nilai default saat dibuat dari form', () {
      const experience = Experience(
        title: 'Relawan',
        description: 'Desc',
        category: ExperienceCategory.volunteer,
      );

      expect(experience.thumbnail, '');
      expect(experience.id, isNull);
      expect(experience.categoryLabel, 'Volunteer');
      expect(experience.toJson()['category'], 'volunteer');
    });
  });

  group('ApiClient experiences', () {
    test('GET daftar dan detail bersifat publik tanpa Authorization', () async {
      final requests = <http.Request>[];
      final client = ApiClient(
        baseUrl: 'http://localhost:8000',
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/api/v1/experiences/') {
            return http.Response(jsonEncode([_experienceJson()]), 200);
          }
          return http.Response(jsonEncode(_experienceJson()), 200);
        }),
      );

      final list = await client.getExperiences();
      final detail = await client.getExperience('uuid-1');

      expect(list.single.title, 'Asisten Dosen PBP');
      expect(detail.id, 'uuid-1');
      expect(requests.map((r) => r.url.path), [
        '/api/v1/experiences/',
        '/api/v1/experiences/uuid-1/',
      ]);
      for (final request in requests) {
        expect(request.headers.containsKey('Authorization'), isFalse);
      }
    });

    test('POST mengirim token dan body tanpa id', () async {
      late http.Request captured;
      final client = ApiClient(
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode(_experienceJson(id: 'new-id', title: 'Baru')),
            201,
          );
        }),
      );

      final created = await client.createExperience(
        const Experience(
          title: 'Baru',
          description: 'Desc',
          category: ExperienceCategory.partTime,
          thumbnail: 'https://example.com/a.png',
        ),
        token: 'abc',
      );

      expect(captured.method, 'POST');
      expect(captured.headers['Authorization'], 'Token abc');
      expect(captured.headers['Content-Type'], contains('application/json'));
      expect(jsonDecode(captured.body), {
        'title': 'Baru',
        'description': 'Desc',
        'category': 'part-time',
        'thumbnail': 'https://example.com/a.png',
      });
      expect(created.id, 'new-id');
    });

    test('DELETE mengirim token dan menerima 204', () async {
      late http.Request captured;
      final client = ApiClient(
        client: MockClient((request) async {
          captured = request;
          return http.Response('', 204);
        }),
      );

      await client.deleteExperience('uuid-1', token: 'abc');

      expect(captured.method, 'DELETE');
      expect(captured.url.path, '/api/v1/experiences/uuid-1/');
      expect(captured.headers['Authorization'], 'Token abc');
    });

    test('respons non-2xx melempar ApiException, bukan null', () async {
      final client = ApiClient(
        client: MockClient(
          (_) async => http.Response('{"detail":"Not found."}', 404),
        ),
      );

      await expectLater(
        client.getExperiences(),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    test('teks UTF-8 tanpa charset terbaca benar', () async {
      final bytes = utf8.encode(
        jsonEncode([_experienceJson(title: 'Pengalaman – Kontribusi ✓')]),
      );
      final client = ApiClient(
        client: MockClient(
          (_) async => http.Response.bytes(
            bytes,
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(
        (await client.getExperiences()).single.title,
        'Pengalaman – Kontribusi ✓',
      );
    });

    test('friendlyMessage tidak menampilkan body HTML mentah', () {
      expect(
        const ApiException(500, '<html>Traceback</html>').friendlyMessage,
        isNot(contains('Traceback')),
      );
      expect(const ApiException(401, '').friendlyMessage, contains('login'));
      expect(const ApiException(403, '').friendlyMessage, contains('not'));
      expect(
        const ApiException(
          400,
          '{"title":["This field may not be blank."]}',
        ).friendlyMessage,
        contains('title: This field may not be blank.'),
      );
    });
  });

  group('Experience screens', () {
    Future<void> pumpScreen(
      WidgetTester tester,
      ApiClient client, {
      required Widget home,
      String? token,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 1200);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: client),
            ChangeNotifierProvider<AuthState>(
              create: (_) => AuthState(client, initialToken: token),
            ),
          ],
          child: MaterialApp(home: home),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('daftar menangani error + Retry, kosong, lalu data + detail', (
      tester,
    ) async {
      var calls = 0;
      final client = ApiClient(
        client: MockClient((request) async {
          calls++;
          if (calls == 1) return http.Response('<html>boom</html>', 500);
          if (calls == 2) return http.Response('[]', 200);
          return http.Response(jsonEncode([_experienceJson()]), 200);
        }),
      );
      await pumpScreen(tester, client, home: const ExperienceListScreen());

      expect(find.textContaining('Failed to load experiences'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No experiences found.'), findsOneWidget);

      await tester.drag(
        find.text('No experiences found.'),
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();
      expect(find.text('Asisten Dosen PBP'), findsOneWidget);
      expect(find.textContaining('Part-Time'), findsOneWidget);
      expect(calls, 3);

      await tester.tap(find.text('Asisten Dosen PBP'));
      await tester.pumpAndSettle();
      expect(find.byType(ExperienceDetailScreen), findsOneWidget);
      for (final text in [
        'Description',
        'Membantu sesi praktikum.',
        'Started',
        '1 Sep 2026',
        'Still ongoing',
        'Stars',
        '2',
        'owner, editor',
        'Not provided',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('future tidak dipanggil ulang pada rebuild biasa', (
      tester,
    ) async {
      var calls = 0;
      final client = ApiClient(
        client: MockClient((request) async {
          calls++;
          return http.Response(jsonEncode([_experienceJson()]), 200);
        }),
      );
      await pumpScreen(tester, client, home: const ExperienceListScreen());
      // Mengubah ukuran viewport membangun ulang layar tanpa request baru.
      tester.view.physicalSize = const Size(700, 900);
      await tester.pumpAndSettle();
      expect(find.text('Asisten Dosen PBP'), findsOneWidget);
      expect(calls, 1);
    });

    testWidgets('detail menampilkan gambar hanya jika thumbnail terisi', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ExperienceDetailScreen(
            experience: Experience.fromJson(
              _experienceJson(
                thumbnail: 'https://example.com/a.png',
                ongoing: false,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
    });

    testWidgets('detail DELETE terautentikasi mengembalikan true ke daftar', (
      tester,
    ) async {
      var items = [
        _experienceJson(),
        _experienceJson(id: 'uuid-2', title: 'B'),
      ];
      String? deleteAuth;
      final client = ApiClient(
        client: MockClient((request) async {
          if (request.method == 'DELETE') {
            deleteAuth = request.headers['Authorization'];
            items = items.where((e) => e['id'] != 'uuid-1').toList();
            return http.Response('', 204);
          }
          return http.Response(jsonEncode(items), 200);
        }),
      );
      await pumpScreen(
        tester,
        client,
        home: const ExperienceListScreen(),
        token: 'tok',
      );

      await tester.tap(find.text('Asisten Dosen PBP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete experience'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(deleteAuth, 'Token tok');
      expect(find.byType(ExperienceDetailScreen), findsNothing);
      expect(find.text('Asisten Dosen PBP'), findsNothing);
      expect(find.text('B'), findsOneWidget);
    });

    testWidgets('DELETE 403 menampilkan SnackBar dan tetap di detail', (
      tester,
    ) async {
      final client = ApiClient(
        client: MockClient((request) async {
          if (request.method == 'DELETE') {
            return http.Response('{"detail":"forbidden"}', 403);
          }
          return http.Response(jsonEncode([_experienceJson()]), 200);
        }),
      );
      await pumpScreen(
        tester,
        client,
        home: const ExperienceListScreen(),
        token: 'tok',
      );
      await tester.tap(find.text('Asisten Dosen PBP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete experience'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.byType(ExperienceDetailScreen), findsOneWidget);
      expect(find.textContaining('not allowed'), findsOneWidget);
    });
  });

  group('Experience form with backend', () {
    late List<Map<String, dynamic>> server;
    late int postCount;
    late int Function(http.Request) postStatus;

    ApiClient buildClient() => ApiClient(
      client: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/auth/token/') {
          return http.Response(jsonEncode({'token': 'tok-1'}), 200);
        }
        if (path == '/api/v1/auth/logout/') return http.Response('', 204);
        if (path == '/api/v1/experiences/' && request.method == 'POST') {
          postCount++;
          final status = postStatus(request);
          if (status == 201) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final created = _experienceJson(
              id: 'uuid-${server.length + 10}',
              title: body['title'] as String,
              category: body['category'] as String,
            );
            server.insert(0, created);
            return http.Response(jsonEncode(created), 201);
          }
          if (status == 400) {
            return http.Response('{"title":["Too long."]}', 400);
          }
          return http.Response('{"detail":"nope"}', status);
        }
        if (path == '/api/v1/experiences/') {
          return http.Response(jsonEncode(server), 200);
        }
        return http.Response('Not found', 404);
      }),
    );

    setUp(() {
      server = [];
      postCount = 0;
      postStatus = (_) => 201;
    });

    Future<ApiClient> pumpForm(WidgetTester tester, {String? token}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 1400);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = buildClient();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: client),
            ChangeNotifierProvider<AuthState>(
              create: (_) => AuthState(client, initialToken: token),
            ),
          ],
          child: const MaterialApp(home: ExperienceFormPage()),
        ),
      );
      await tester.pumpAndSettle();
      return client;
    }

    Future<void> fill(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const ValueKey('experience-title')),
        'Peran Baru',
      );
      await tester.enterText(
        find.byKey(const ValueKey('experience-description')),
        'Deskripsi peran baru.',
      );
    }

    Future<void> save(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
    }

    testWidgets('Simpan tanpa login membuka LoginScreen lalu mengirim POST', (
      tester,
    ) async {
      await pumpForm(tester);
      await fill(tester);
      await save(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(postCount, 0);

      await tester.enterText(
        find.byKey(const ValueKey('login-username')),
        'owner',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password')),
        'pass',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();

      expect(postCount, 1);
      expect(find.text('Pengalaman berhasil disimpan!'), findsOneWidget);
      expect(find.text('Posisi / Kegiatan: Peran Baru'), findsOneWidget);
    });

    testWidgets('Lihat Daftar menampilkan entri yang baru dibuat', (
      tester,
    ) async {
      await pumpForm(tester, token: 'tok-1');
      await fill(tester);
      await save(tester);
      await tester.tap(find.text('Lihat Daftar'));
      await tester.pumpAndSettle();

      expect(find.byType(ExperienceListScreen), findsOneWidget);
      expect(find.text('Peran Baru'), findsOneWidget);
    });

    testWidgets('401 menghapus sesi dan meminta login kembali', (tester) async {
      postStatus = (_) => 401;
      await pumpForm(tester, token: 'stale');
      await fill(tester);
      await save(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      final context = tester.element(find.byType(LoginScreen));
      expect(context.read<AuthState>().isLoggedIn, isFalse);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('403 dan 400 menampilkan SnackBar tanpa dialog sukses', (
      tester,
    ) async {
      postStatus = (_) => 403;
      await pumpForm(tester, token: 'tok-1');
      await fill(tester);
      await save(tester);
      expect(find.textContaining('(403)'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      postStatus = (_) => 400;
      await save(tester);
      expect(find.textContaining('title: Too long.'), findsOneWidget);
      expect(postCount, 2);
    });

    testWidgets('form invalid tidak mengirim request', (tester) async {
      await pumpForm(tester, token: 'tok-1');
      await save(tester);
      expect(postCount, 0);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
