import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/screens/citizen_shell.dart';
import 'package:mmp_project/screens/notification_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/screens/settings_page.dart';
import 'package:mmp_project/state/citizen_store.dart';
import 'package:mmp_project/widgets/auth_widgets.dart';
import 'package:mmp_project/widgets/soft_deleted_block.dart';

void main() {
  group('User-facing copy sanitization', () {
    testWidgets('SettingsPage hides internal dev/debug items and technical jargon', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: SettingsPage(
            store: store,
            themeMode: ThemeMode.system,
            onThemeModeChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Firestore'), findsNothing);
      expect(find.textContaining('Seed Data'), findsNothing);
      expect(find.textContaining('Simulasi Mode Offline'), findsNothing);
      expect(find.textContaining('accelerometer'), findsNothing);
      expect(find.textContaining('SDG 11'), findsNothing);
      expect(find.text('English'), findsNothing);
      expect(find.text('Indonesia'), findsOneWidget);
      expect(find.text('Versi 1.0.0'), findsOneWidget);
    });

    testWidgets('SoftDeletedBlock hides raw sentinel brackets', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: const Scaffold(body: SoftDeletedBlock()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Konten telah dihapus oleh admin'), findsOneWidget);
      expect(find.text('<telah dihapus admin>'), findsNothing);
    });

    testWidgets('AuthSecurityFooter does not expose PBKDF2 algorithm name', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: const Scaffold(body: AuthSecurityFooter()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('PBKDF2'), findsNothing);
      expect(
        find.text('Keamanan akun dilindungi enkripsi dan batas percobaan masuk.'),
        findsOneWidget,
      );
    });

    testWidgets('ReportDetailPage hides AI summary placeholder, fake compass, and unimplemented actions', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);
      const user = AppUser(
        id: 'user-warga-1',
        name: 'Rina Pratama',
        email: 'warga@kotaku.id',
        role: UserRole.warga,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: ReportDetailPage(
            store: store,
            reportId: 'report-1',
            currentUser: user,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Ringkasan AI'), findsNothing);
      expect(find.textContaining('Timur Laut 45°'), findsNothing);
      expect(find.text('Flag'), findsNothing);
      expect(find.text('Laporkan'), findsOneWidget);

      await tester.tap(find.byTooltip('Opsi lainnya'));
      await tester.pumpAndSettle();

      expect(find.text('Ekspor PDF'), findsNothing);
      expect(find.textContaining('WhatsApp'), findsNothing);
      expect(find.text('Bagikan laporan'), findsOneWidget);
    });

    testWidgets('CitizenShell ProfileTab filters notifications to Warga role only', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);
      const user = AppUser(
        id: 'user-warga-1',
        name: 'Rina Pratama',
        email: 'warga@kotaku.id',
        role: UserRole.warga,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: CitizenShell(
            store: store,
            user: user,
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('citizen-nav-profile')));
      await tester.pumpAndSettle();

      final expectedUnread = store.unreadNotificationCountForRole(UserRole.warga);
      expect(find.text('$expectedUnread belum dibaca'), findsOneWidget);

      final notifTile = find.text('Notifikasi');
      await tester.ensureVisible(notifTile);
      await tester.tap(notifTile);
      await tester.pumpAndSettle();

      expect(find.byType(NotificationPage), findsOneWidget);
      expect(find.text('Bukti Lapangan Siap Diverifikasi'), findsNothing);
      expect(find.textContaining('Antrean Moderasi'), findsNothing);
    });
  });
}
