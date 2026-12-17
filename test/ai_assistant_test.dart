import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/screens/ai_assistant_page.dart';
import 'package:mmp_project/state/citizen_store.dart';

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
}
