import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/screens/ai_assistant_page.dart';
import 'package:mmp_project/services/gemini_chat_service.dart';
import 'package:mmp_project/services/kotaku_chat_prompt.dart';
import 'package:mmp_project/state/citizen_store.dart';

class _CapturedCall {
  const _CapturedCall({
    required this.userPrompt,
    required this.relatedReports,
    required this.reportDistancesMeters,
    required this.isFallbackNewest,
    this.previousInteractionId,
    this.activeKeyword,
    this.rangeMeters,
  });

  final String userPrompt;
  final List<CityReport> relatedReports;
  final Map<String, double> reportDistancesMeters;
  final bool isFallbackNewest;
  final String? previousInteractionId;
  final String? activeKeyword;
  final double? rangeMeters;
}

class _FakeGeminiChatService implements GeminiChatService {
  _FakeGeminiChatService({
    this.configured = true,
    required this.handler,
  });

  final bool configured;
  final Future<GeminiChatReply> Function(_CapturedCall call) handler;
  final List<_CapturedCall> calls = [];
  bool disposed = false;

  @override
  Duration get timeout => const Duration(seconds: 20);

  @override
  bool get isConfigured => configured;

  @override
  String get model => 'gemini-helium';

  @override
  Future<GeminiChatReply> sendMessage({
    required String userPrompt,
    required List<CityReport> relatedReports,
    Map<String, double> reportDistancesMeters = const {},
    String? activeUserName,
    String? previousInteractionId,
    String? activeKeyword,
    double? rangeMeters,
    bool usedOutOfRangeFallback = false,
    bool isFallbackNewest = false,
  }) {
    final call = _CapturedCall(
      userPrompt: userPrompt,
      relatedReports: relatedReports,
      reportDistancesMeters: reportDistancesMeters,
      isFallbackNewest: isFallbackNewest,
      previousInteractionId: previousInteractionId,
      activeKeyword: activeKeyword,
      rangeMeters: rangeMeters,
    );
    calls.add(call);
    return handler(call);
  }

  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  group('CitizenStore AI keyword & range search', () {
    test('sorts matching reports newest-first and respects rangeMeters', () {
      final store = CitizenStore();

      // Default center (-6.9147, 107.6098):
      // report-6 (Banjir & Drainase, 6h ago) is ~318m away
      // report-3 (Banjir & Drainase, 1d ago) is ~503m away
      final match500 = store.searchReportsForPrompt(
        'banjir',
        keyword: 'Banjir',
        rangeMeters: 500,
      );

      expect(match500.reports, isNotEmpty);
      expect(match500.reports.first.id, 'report-6');
      expect(match500.usedOutOfRangeFallback, isFalse);
      expect(match500.isFallbackNewest, isFalse);
      for (final r in match500.reports) {
        expect(match500.distancesMeters[r.id]!, lessThanOrEqualTo(500));
      }

      // Within 1 km, both report-6 (6h ago) and report-3 (1d ago) match, newest first
      final match1000 = store.searchReportsForPrompt(
        'banjir dalam radius 1 km',
      );
      expect(match1000.rangeMeters, 1000);
      expect(match1000.reports.length, 2);
      expect(match1000.reports.first.id, 'report-6');
      expect(match1000.reports.last.id, 'report-3');
    });

    test('shows at least the newest matching report when out of range', () {
      final store = CitizenStore();

      // report-4 (Lampu Jalan) is ~960m from default center
      final match = store.searchReportsForPrompt(
        'lampu',
        keyword: 'Lampu',
        rangeMeters: 500,
      );

      expect(match.reports.length, 1);
      expect(match.reports.first.id, 'report-4');
      expect(match.usedOutOfRangeFallback, isTrue);
    });

    test('falls back to at least the newest report when keyword has no match', () {
      final store = CitizenStore();

      final match = store.searchReportsForPrompt(
        'heliport',
        keyword: 'heliport',
        rangeMeters: 500,
      );

      expect(match.reports.length, 1);
      // report-1 is the newest demo report (2 hours ago)
      expect(match.reports.first.id, 'report-1');
      expect(match.isFallbackNewest, isTrue);
    });

    test('extracts area/city keyword and adapts question vs statement without always giving steps', () {
      final store = CitizenStore();

      // Question with area/city keyword
      store.sendChatMessage('Apakah ada banjir di Braga?');
      final qReply = store.chatHistory.last;
      expect(qReply.isUser, isFalse);
      expect(qReply.relatedReportIds, contains('report-6'));
      expect(qReply.text, contains('Ya, ditemukan'));
      expect(qReply.text, contains('braga'));
      expect(qReply.text, isNot(contains('Foto mulut gorong-gorong')));

      // Statement with area/city keyword
      store.sendChatMessage('Ada jalan berlubang di Jl. Merdeka');
      final sReply = store.chatHistory.last;
      expect(sReply.isUser, isFalse);
      expect(sReply.relatedReportIds, contains('report-1'));
      expect(sReply.text, contains('catat informasi Anda'));
      expect(sReply.text, isNot(contains('Ketuk tombol **Lapor** (ikon pengeras suara')));

      // Explicit how-to question still returns handling steps
      store.sendChatMessage('Cara melaporkan jalan berlubang?');
      final howToReply = store.chatHistory.last;
      expect(howToReply.text, contains('Untuk melaporkan kerusakan **Jalan atau Trotoar**'));
    });

    test('does not duplicate user chat message and avoids internal jargon or raw asterisks', () {
      final store = CitizenStore();
      addTearDown(store.dispose);

      store.sendChatMessage('Bagaimana mode offline bekerja?');
      final userMessages = store.chatHistory.where((m) => m.isUser).toList();
      expect(userMessages, hasLength(1));
      expect(store.chatHistory, hasLength(2));

      for (final prompt in [
        'Bagaimana mode offline bekerja?',
        'Bagaimana fitur AI membantu?',
        'Apa saja peran di aplikasi?',
        'Bagaimana cara lapor anonim?',
      ]) {
        store.clearChatHistory();
        store.sendChatMessage(prompt);
        final reply = store.chatHistory.last;
        expect(reply.isUser, isFalse);
        expect(reply.text, isNot(contains('Firestore')));
        expect(reply.text, isNot(contains('SQLite')));
        expect(reply.text, isNot(contains('Cloudinary')));
        expect(reply.text, isNot(contains('Gemini')));
        expect(reply.text, isNot(contains('soft-delete')));
        expect(reply.text, isNot(contains(RegExp(r'(?<!\*)\*(?!\*)'))));
      }
    });
  });

  group('AiAssistantPage keyword & range picker UI', () {
    testWidgets('user can pick a keyword and range and search reports', (
      tester,
    ) async {
      final store = CitizenStore();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: AiAssistantPage(store: store),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('assistant-keyword-Banjir')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('assistant-range-500 m')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('assistant-search-reports-button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Saluran air tersumbat sampah plastik'), findsWidgets);
    });

    testWidgets('renders bold and italic spans without leaking raw asterisk characters', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: AiAssistantPage(store: store),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Bagaimana cara **lapor** secara *anonim*?',
      );
      await tester.tap(find.byTooltip('Kirim pesan'));
      await tester.pumpAndSettle();

      expect(store.chatHistory.where((m) => m.isUser), hasLength(1));
      expect(
        find.textContaining('Privasi & Laporan Anonim', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('*', findRichText: true), findsNothing);

      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();

      expect(
        find.text('Bagaimana cara lapor secara anonim?', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('*', findRichText: true), findsNothing);
    });

    testWidgets(
      'quick chat prompts sit directly above chat input bar in embedded and standalone views',
      (tester) async {
        for (final showAppBar in [false, true]) {
          final store = CitizenStore();
          addTearDown(store.dispose);

          await tester.pumpWidget(
            MaterialApp(
              theme: buildKotaKuTheme(Brightness.light),
              home: showAppBar
                  ? AiAssistantPage(store: store, showAppBar: true)
                  : Scaffold(
                      body: AiAssistantPage(store: store, showAppBar: false),
                    ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Topik Pertanyaan Cepat'), findsOneWidget);

          final quickBar = find.byKey(
            const ValueKey('assistant-quick-prompts-bar'),
          );
          final inputBar = find.byKey(const ValueKey('assistant-input-bar'));
          expect(quickBar, findsOneWidget);
          expect(inputBar, findsOneWidget);
          expect(
            tester.getBottomLeft(quickBar).dy,
            lessThanOrEqualTo(tester.getTopLeft(inputBar).dy),
          );

          await tester.tap(find.text('Cara melaporkan lampu jalan mati'));
          await tester.pumpAndSettle();

          expect(store.chatHistory.where((m) => m.isUser), hasLength(1));
          expect(store.chatHistory.length, 2);
        }
      },
    );
  });

  group('CitizenStore Gemini async chat & guardrails', () {
    test(
      'chains previousInteractionId across turns and resets on clearChatHistory and user switch',
      () async {
        var turn = 0;
        final fakeService = _FakeGeminiChatService(
          handler: (call) async {
            turn++;
            return GeminiChatReply(
              text: 'Balasan AI ke-$turn untuk **KotaKu Lapor**.',
              interactionId: 'interaction-$turn',
            );
          },
        );
        final store = CitizenStore(geminiChatService: fakeService);

        expect(store.isAiChatConfigured, isTrue);

        await store.sendChatMessage('Ada banjir di Braga?');
        expect(fakeService.calls, hasLength(1));
        expect(fakeService.calls[0].previousInteractionId, isNull);
        expect(store.chatHistory.last.isUser, isFalse);
        expect(
          store.chatHistory.last.text,
          'Balasan AI ke-1 untuk **KotaKu Lapor**.',
        );
        expect(store.chatHistory.last.relatedReportIds, contains('report-6'));
        expect(store.chatNotice, isNull);

        await store.sendChatMessage('Statusnya apa?');
        expect(fakeService.calls, hasLength(2));
        expect(fakeService.calls[1].previousInteractionId, 'interaction-1');
        expect(
          store.chatHistory.last.text,
          'Balasan AI ke-2 untuk **KotaKu Lapor**.',
        );

        store.clearChatHistory();
        expect(store.chatHistory, isEmpty);
        expect(store.chatNotice, isNull);

        await store.sendChatMessage('Cara lapor lampu mati?');
        expect(fakeService.calls, hasLength(3));
        expect(fakeService.calls[2].previousInteractionId, isNull);

        // Switching user resets previousInteractionId as well
        store.syncSession(
          userId: 'user-warga-2',
          userName: 'Agus Setiawan',
          firebaseSession: false,
          userRole: UserRole.warga,
        );
        await store.sendChatMessage('Cara lapor jalan berlubang?');
        expect(fakeService.calls, hasLength(4));
        expect(fakeService.calls[3].previousInteractionId, isNull);

        // Injected mock must not be disposed by CitizenStore.dispose()
        store.dispose();
        expect(fakeService.disposed, isFalse);
      },
    );

    test(
      'falls back to local response with jargon-free chatNotice on rateLimited, network, and timeout',
      () async {
        final scenarios = <(GeminiChatErrorType, String)>[
          (
            GeminiChatErrorType.rateLimited,
            'Layanan asisten sedang padat, menampilkan panduan cepat lokal.',
          ),
          (
            GeminiChatErrorType.network,
            'Koneksi terganggu, menampilkan panduan cepat lokal.',
          ),
          (
            GeminiChatErrorType.timeout,
            'Koneksi terganggu, menampilkan panduan cepat lokal.',
          ),
        ];

        for (final (errorType, expectedNotice) in scenarios) {
          final fakeService = _FakeGeminiChatService(
            handler: (_) async => GeminiChatReply(
              text: '',
              isSuccess: false,
              errorType: errorType,
              fallbackReason: 'error',
            ),
          );
          final store = CitizenStore(geminiChatService: fakeService);

          await store.sendChatMessage('Cara melaporkan jalan berlubang?');

          expect(store.isChatLoading, isFalse);
          expect(store.chatNotice, expectedNotice);
          expect(store.chatNotice, isNot(contains('Gemini')));
          expect(store.chatNotice, isNot(contains('API')));
          expect(store.chatNotice, isNot(contains('Firestore')));
          expect(store.chatHistory, hasLength(2));
          expect(
            store.chatHistory.last.text,
            contains('Untuk melaporkan kerusakan **Jalan atau Trotoar**'),
          );

          store.dispose();
        }
      },
    );

    test(
      'blocks prompts longer than 500 chars locally without calling GeminiChatService',
      () async {
        final fakeService = _FakeGeminiChatService(
          handler: (_) async => const GeminiChatReply(text: 'Tidak terpanggil'),
        );
        final store = CitizenStore(geminiChatService: fakeService);
        addTearDown(store.dispose);

        final overLimit = 'a' * (KotaKuChatPrompt.maxUserPromptLength + 1);
        store.sendChatMessage(overLimit);

        expect(fakeService.calls, isEmpty);
        expect(store.isChatLoading, isFalse);
        expect(store.chatHistory, hasLength(2));
        expect(store.chatHistory.last.isUser, isFalse);
        expect(store.chatHistory.last.text, contains('500'));
      },
    );

    test(
      'ignores stale in-flight Gemini reply when clearChatHistory is called while loading',
      () async {
        final completer = Completer<GeminiChatReply>();
        final fakeService = _FakeGeminiChatService(
          handler: (_) => completer.future,
        );
        final store = CitizenStore(geminiChatService: fakeService);
        addTearDown(store.dispose);

        final future = store.sendChatMessage('Apakah ada banjir di Braga?');
        expect(store.isChatLoading, isTrue);
        expect(store.chatHistory, hasLength(1));

        store.clearChatHistory();
        expect(store.isChatLoading, isFalse);
        expect(store.chatHistory, isEmpty);

        completer.complete(
          const GeminiChatReply(
            text: 'Balasan terlambat',
            interactionId: 'stale-id',
          ),
        );
        await future;

        expect(store.isChatLoading, isFalse);
        expect(store.chatHistory, isEmpty);

        // Next turn after clearing starts fresh without stale interactionId
        final nextCompleter = Completer<GeminiChatReply>();
        final fakeService2 = _FakeGeminiChatService(
          handler: (call) => nextCompleter.future,
        );
        final store2 = CitizenStore(geminiChatService: fakeService2);
        addTearDown(store2.dispose);
        final future2 = store2.sendChatMessage('Cara lapor?');
        nextCompleter.complete(
          const GeminiChatReply(text: 'Panduan baru.', interactionId: 'fresh-1'),
        );
        await future2;
        expect(fakeService2.calls.single.previousInteractionId, isNull);
        expect(store2.chatHistory.last.text, 'Panduan baru.');
      },
    );
  });

  group('AiAssistantPage async loading, fallback notice, and layout guards', () {
    testWidgets(
      'shows loading bubble, prevents duplicate sends while loading, then shows reply',
      (tester) async {
        final completer = Completer<GeminiChatReply>();
        final fakeService = _FakeGeminiChatService(
          handler: (_) => completer.future,
        );
        final store = CitizenStore(geminiChatService: fakeService);
        addTearDown(store.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKotaKuTheme(Brightness.light),
            home: AiAssistantPage(store: store),
          ),
        );
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.maxLength, KotaKuChatPrompt.maxUserPromptLength);

        await tester.enterText(find.byType(TextField), 'Bagaimana alur laporan?');
        await tester.tap(find.byTooltip('Kirim pesan'));
        await tester.pump();

        expect(store.isChatLoading, isTrue);
        expect(
          find.byKey(const ValueKey('assistant-loading-bubble')),
          findsOneWidget,
        );
        expect(
          find.text('Asisten Kota sedang menyusun jawaban...'),
          findsOneWidget,
        );

        // Send button, search button, and quick chips ignore taps while loading
        final sendBtn = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.send_rounded),
            matching: find.byType(IconButton),
          ),
        );
        expect(sendBtn.onPressed, isNull);
        final searchBtn = tester.widget<FilledButton>(
          find.byKey(const ValueKey('assistant-search-reports-button')),
        );
        expect(searchBtn.onPressed, isNull);
        await tester.tap(find.text('Kategori masalah apa saja?'));
        await tester.pump();
        expect(fakeService.calls, hasLength(1));

        completer.complete(
          const GeminiChatReply(
            text: 'Berikut ringkasan alur penanganan laporan di **KotaKu Lapor**.',
            interactionId: 'int-ui-1',
          ),
        );
        await tester.pumpAndSettle();

        expect(store.isChatLoading, isFalse);
        expect(
          find.byKey(const ValueKey('assistant-loading-bubble')),
          findsNothing,
        );
        expect(
          find.textContaining('Berikut ringkasan alur penanganan laporan', findRichText: true),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'displays compact notice bar on fallback and stays overflow-free at 320dp and 2.0x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeService = _FakeGeminiChatService(
          handler: (_) async => const GeminiChatReply(
            text: '',
            isSuccess: false,
            errorType: GeminiChatErrorType.rateLimited,
          ),
        );
        final store = CitizenStore(geminiChatService: fakeService);
        addTearDown(store.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              theme: buildKotaKuTheme(Brightness.light),
              home: AiAssistantPage(store: store),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.enterText(
          find.byType(TextField),
          'Cara melaporkan lampu jalan mati?',
        );
        await tester.tap(find.byTooltip('Kirim pesan'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('assistant-notice-bar')), findsOneWidget);
        expect(
          find.text(
            'Layanan asisten sedang padat, menampilkan panduan cepat lokal.',
          ),
          findsOneWidget,
        );

        // Entering > 400 chars shows compact counter without overflow
        await tester.enterText(find.byType(TextField), 'x' * 420);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('420/500'), findsOneWidget);
      },
    );

    test(
      'falls back synchronously when service is not configured or store is offline',
      () {
        final unconfiguredService = _FakeGeminiChatService(
          configured: false,
          handler: (_) async => const GeminiChatReply(text: 'Should not run'),
        );
        final unconfiguredStore = CitizenStore(
          geminiChatService: unconfiguredService,
        );
        addTearDown(unconfiguredStore.dispose);

        unconfiguredStore.sendChatMessage('Cara melaporkan lampu jalan mati?');
        expect(unconfiguredService.calls, isEmpty);
        expect(unconfiguredStore.isAiChatConfigured, isFalse);
        expect(unconfiguredStore.chatNotice, isNull);
        expect(unconfiguredStore.chatHistory, hasLength(2));

        final configuredService = _FakeGeminiChatService(
          configured: true,
          handler: (_) async => const GeminiChatReply(text: 'Should not run'),
        );
        final offlineStore = CitizenStore(geminiChatService: configuredService);
        addTearDown(offlineStore.dispose);

        offlineStore.toggleOfflineMode();
        offlineStore.sendChatMessage('Cara melaporkan lampu jalan mati?');
        expect(configuredService.calls, isEmpty);
        expect(
          offlineStore.chatNotice,
          'Koneksi terganggu, menampilkan panduan cepat lokal.',
        );
        expect(offlineStore.chatHistory, hasLength(2));
      },
    );

    test(
      'omits unrelated fallback reports on remote Gemini path unless explicit keyword or range filter is set',
      () async {
        final fakeService = _FakeGeminiChatService(
          handler: (_) async => const GeminiChatReply(
            text: 'Silakan hubungi 112 atau ajukan topik seputar KotaKu Lapor.',
            interactionId: 'guard-1',
          ),
        );
        final store = CitizenStore(geminiChatService: fakeService);
        addTearDown(store.dispose);

        // Unmatched off-topic / emergency prompt without explicit filter
        await store.sendChatMessage(
          'Buatkan kode Python sorting dan resep nasi goreng',
        );
        expect(fakeService.calls, hasLength(1));
        expect(fakeService.calls.last.relatedReports, isEmpty);
        expect(fakeService.calls.last.reportDistancesMeters, isEmpty);
        expect(fakeService.calls.last.isFallbackNewest, isFalse);
        expect(store.chatHistory.last.relatedReportIds, isEmpty);
        expect(store.chatHistory.last.reportDistancesMeters, isEmpty);

        await store.sendChatMessage(
          'Ada kabel listrik putus terbakar dekat rumah saya!',
        );
        expect(fakeService.calls, hasLength(2));
        expect(fakeService.calls.last.relatedReports, isEmpty);
        expect(fakeService.calls.last.isFallbackNewest, isFalse);
        expect(store.chatHistory.last.relatedReportIds, isEmpty);

        // Unmatched query WITH explicit keyword/range filter still passes fallback report
        await store.sendChatMessage(
          'heliport',
          keyword: 'heliport',
          rangeMeters: 500,
        );
        expect(fakeService.calls, hasLength(3));
        expect(fakeService.calls.last.relatedReports, isNotEmpty);
        expect(fakeService.calls.last.isFallbackNewest, isTrue);
        expect(store.chatHistory.last.relatedReportIds, isNotEmpty);
      },
    );
  });
}
