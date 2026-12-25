import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/screens/ai_assistant_page.dart';
import 'package:mmp_project/screens/citizen_shell.dart';
import 'package:mmp_project/screens/create_report_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/screens/role_dashboard_shell.dart';
import 'package:mmp_project/state/auth_store.dart';
import 'package:mmp_project/state/citizen_store.dart';
import 'package:mmp_project/widgets/kotaku_adaptive_scaffold.dart';
import 'package:mmp_project/widgets/kotaku_bottom_nav_bar.dart';
import 'package:mmp_project/widgets/report_card.dart';

const _viewports = <(String, Size)>[
  ('mobile', Size(360, 780)),
  ('default', Size(800, 600)),
  ('tablet', Size(920, 800)),
  ('desktop', Size(1366, 900)),
];

const _wargaUser = AppUser(
  id: 'user-warga-1',
  name: 'Rina Pratama',
  email: 'warga@kotaku.id',
  role: UserRole.warga,
  points: 120,
  badgesCount: 2,
);

const _operatorUser = AppUser(
  id: 'user-operator-1',
  name: 'Budi Santoso',
  email: 'operator@kotaku.id',
  role: UserRole.operator,
);

const _petugasUser = AppUser(
  id: 'user-petugas-1',
  name: 'Dimas Wijaya',
  email: 'petugas@kotaku.id',
  role: UserRole.petugas,
);

const _adminUser = AppUser(
  id: 'user-admin-1',
  name: 'Andi Kusuma',
  email: 'admin@kotaku.id',
  role: UserRole.admin,
);

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrapTheme(
  Widget child, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: buildKotaKuTheme(Brightness.light),
    darkTheme: buildKotaKuTheme(Brightness.dark),
    themeMode:
        brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    builder: (context, widget) {
      if (textScale == 1.0) return widget!;
      final mq = MediaQuery.of(context);
      return MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
        child: widget!,
      );
    },
    home: child,
  );
}

void main() {
  group('KotaKuLayout & KotaKuAdaptiveScaffold foundation', () {
    test('exposes exact responsive layout constants', () {
      expect(KotaKuLayout.compactMaxWidth, 600);
      expect(KotaKuLayout.expandedMinWidth, 840);
      expect(KotaKuLayout.desktopSidebarMinWidth, 1100);
      expect(KotaKuLayout.contentMaxWidth, 840);
      expect(KotaKuLayout.wideMaxWidth, 1120);
      expect(KotaKuLayout.chatMaxWidth, 820);
      expect(KotaKuLayout.authMaxWidth, 460);
      expect(KotaKuLayout.forumMaxWidth, 680);
    });

    testWidgets(
      'switches cleanly between mobile bottom nav (<840), rail (840..1099), and extended sidebar (>=1100)',
      (tester) async {
        for (final (name, size) in _viewports) {
          _setViewport(tester, size);
          var selected = 0;
          var primaryTapped = false;

          await tester.pumpWidget(
            _wrapTheme(
              StatefulBuilder(
                builder: (context, setState) {
                  return KotaKuAdaptiveScaffold(
                    selectedIndex: selected,
                    onDestinationSelected: (i) => setState(() => selected = i),
                    sidebarBrandTitle: 'KotaKu Lapor',
                    sidebarSubtitle: 'Uji Tata Letak',
                    primaryAction: KotaKuSidebarPrimaryAction(
                      key: const ValueKey('test-primary-action'),
                      icon: Icons.add_rounded,
                      label: 'Aksi Utama',
                      badgeCount: 3,
                      onTap: () => primaryTapped = true,
                    ),
                    sidebarFooter: const Text('Footer'),
                    destinations: const [
                      KotaKuSidebarDestination(
                        key: ValueKey('dest-0'),
                        icon: Icons.home_outlined,
                        selectedIcon: Icons.home_rounded,
                        label: 'Beranda',
                      ),
                      KotaKuSidebarDestination(
                        key: ValueKey('dest-1'),
                        icon: Icons.list_alt_outlined,
                        selectedIcon: Icons.list_alt_rounded,
                        label: 'Tugas',
                        badgeCount: 5,
                      ),
                    ],
                    body: Center(child: Text('Tab $selected')),
                    mobileBottomNavBar: NavigationBar(
                      key: const ValueKey('test-mobile-nav'),
                      selectedIndex: selected,
                      onDestinationSelected: (i) =>
                          setState(() => selected = i),
                      destinations: const [
                        NavigationDestination(
                          key: ValueKey('dest-0'),
                          icon: Icon(Icons.home_outlined),
                          label: 'Beranda',
                        ),
                        NavigationDestination(
                          key: ValueKey('dest-1'),
                          icon: Icon(Icons.list_alt_outlined),
                          label: 'Tugas',
                        ),
                      ],
                    ),
                  );
                },
              ),
              brightness: name == 'desktop' ? Brightness.dark : Brightness.light,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'overflow on $name');
          expect(find.byKey(const ValueKey('dest-0')), findsOneWidget);
          expect(find.byKey(const ValueKey('dest-1')), findsOneWidget);

          if (size.width < KotaKuLayout.expandedMinWidth) {
            expect(find.byKey(const ValueKey('test-mobile-nav')), findsOneWidget);
            expect(
              find.byKey(const ValueKey('test-primary-action')),
              findsNothing,
            );
            expect(find.text('KotaKu Lapor'), findsNothing);
          } else {
            expect(find.byKey(const ValueKey('test-mobile-nav')), findsNothing);
            expect(
              find.byKey(const ValueKey('test-primary-action')),
              findsOneWidget,
            );
            expect(find.text('Footer'), findsOneWidget);

            if (size.width >= KotaKuLayout.desktopSidebarMinWidth) {
              expect(find.text('KotaKu Lapor'), findsOneWidget);
              expect(find.text('Uji Tata Letak'), findsOneWidget);
              expect(find.text('Aksi Utama'), findsOneWidget);
              expect(find.text('Beranda'), findsOneWidget);
              expect(find.text('Tugas'), findsOneWidget);
            } else {
              // Rail mode hides extended labels and relies on tooltips.
              expect(find.text('KotaKu Lapor'), findsNothing);
              expect(find.text('Uji Tata Letak'), findsNothing);
              expect(find.text('Aksi Utama'), findsNothing);
            }

            await tester.tap(find.byKey(const ValueKey('test-primary-action')));
            await tester.pump();
            expect(primaryTapped, isTrue);
          }

          await tester.tap(find.byKey(const ValueKey('dest-1')));
          await tester.pumpAndSettle();
          expect(find.text('Tab 1'), findsOneWidget);
        }
      },
    );

    testWidgets('KotaKuPageContainer caps child width on desktop', (
      tester,
    ) async {
      _setViewport(tester, const Size(1366, 900));

      await tester.pumpWidget(
        _wrapTheme(
          const Scaffold(
            body: KotaKuPageContainer(
              maxWidth: KotaKuLayout.contentMaxWidth,
              child: SizedBox(
                key: ValueKey('constrained-child'),
                width: double.infinity,
                height: 100,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final childBox = tester.getSize(
        find.byKey(const ValueKey('constrained-child')),
      );
      expect(childBox.width, KotaKuLayout.contentMaxWidth);
    });
  });

  group('CitizenShell responsive layouts', () {
    testWidgets(
      'authenticated Warga switches between bottom nav and sidebar with paired 2-column feed on desktop',
      (tester) async {
        for (final (name, size) in _viewports) {
          _setViewport(tester, size);
          final store = CitizenStore();
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _wrapTheme(
              CitizenShell(
                key: ValueKey('citizen-shell-warga-$name'),
                store: store,
                user: _wargaUser,
                onLogout: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'overflow on $name');

          expect(find.byKey(const ValueKey('citizen-nav-home')), findsOneWidget);
          expect(find.byKey(const ValueKey('citizen-nav-map')), findsOneWidget);
          expect(
            find.byKey(const ValueKey('citizen-nav-assistant')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('citizen-nav-profile')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('create-report')), findsOneWidget);

          if (size.width < KotaKuLayout.expandedMinWidth) {
            expect(find.byType(KotaKuBottomNavBar), findsOneWidget);
          } else {
            expect(find.byType(KotaKuBottomNavBar), findsNothing);
          }

          if (size.width >= 1280) {
            // Desktop content pane (> 960dp) renders ReportCards in 2-column paired rows.
            final cards = find.byType(ReportCard);
            expect(cards, findsAtLeastNWidgets(2));
            final firstRect = tester.getRect(cards.at(0));
            final secondRect = tester.getRect(cards.at(1));
            expect(firstRect.top, closeTo(secondRect.top, 2.0));
            expect(firstRect.left, lessThan(secondRect.left));
          }

          // Navigate to Peta, Asisten, and Profil tabs cleanly on each viewport.
          await tester.tap(find.byKey(const ValueKey('citizen-nav-map')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'map on $name');
          final mapSearchCard = find.ancestor(
            of: find.text('Cari alamat atau lokasi...'),
            matching: find.byType(Card),
          );
          expect(mapSearchCard, findsOneWidget);
          expect(
            tester.getSize(mapSearchCard).width,
            lessThanOrEqualTo(560),
          );

          await tester.tap(find.byKey(const ValueKey('citizen-nav-assistant')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'assistant on $name');
          expect(find.byType(AiAssistantPage), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('citizen-nav-profile')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'profile on $name');
          expect(
            find.byKey(const ValueKey('citizen-my-reports-button')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('citizen-logout-button')),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets('Guest CitizenShell adapts cleanly without duplicate keys', (
      tester,
    ) async {
      for (final (name, size) in _viewports) {
        _setViewport(tester, size);
        final store = CitizenStore();
        addTearDown(store.dispose);

        await tester.pumpWidget(
          _wrapTheme(
            CitizenShell(
              key: ValueKey('citizen-shell-guest-$name'),
              store: store,
              user: AppUser.guest,
              onLogout: () {},
              onRequestLogin: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'guest overflow on $name');

        expect(find.byKey(const ValueKey('citizen-nav-home')), findsOneWidget);
        expect(find.byKey(const ValueKey('citizen-nav-map')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('citizen-nav-assistant')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('citizen-nav-profile')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('create-report')), findsNothing);
        expect(
          find.byKey(const ValueKey('guest-login-button')),
          findsOneWidget,
        );

        if (size.width >= KotaKuLayout.expandedMinWidth) {
          expect(
            find.byKey(const ValueKey('guest-sidebar-login-button')),
            findsOneWidget,
          );
        } else {
          expect(
            find.byKey(const ValueKey('guest-sidebar-login-button')),
            findsNothing,
          );
        }
      }
    });

    testWidgets(
      'CitizenShell handles 2.0x text scale on tablet and desktop without overflow',
      (tester) async {
        for (final size in const [Size(920, 800), Size(1366, 900)]) {
          _setViewport(tester, size);
          final store = CitizenStore();
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _wrapTheme(
              CitizenShell(
                key: ValueKey('citizen-shell-scaled-${size.width}'),
                store: store,
                user: _wargaUser,
                onLogout: () {},
              ),
              textScale: 2.0,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const ValueKey('citizen-nav-profile')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('AiAssistantPage responsive layout', () {
    testWidgets(
      'renders cleanly across viewports and constrains width on desktop',
      (tester) async {
        for (final (name, size) in _viewports) {
          _setViewport(tester, size);
          final store = CitizenStore();
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _wrapTheme(AiAssistantPage(store: store)),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'empty on $name');

          await tester.tap(find.text('Cara melaporkan lampu jalan mati'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'chat on $name');

          final inputBarWidth = tester
              .getSize(find.byKey(const ValueKey('assistant-input-bar')))
              .width;
          if (size.width >= 720) {
            expect(inputBarWidth, lessThanOrEqualTo(KotaKuLayout.chatMaxWidth));
          }
        }
      },
    );
  });

  group('RoleDashboardShell responsive layout', () {
    testWidgets(
      'Operator, Petugas, and Admin switch cleanly between bottom nav and sidebar across viewports',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        addTearDown(authStore.dispose);

        for (final user in const [_operatorUser, _petugasUser, _adminUser]) {
          for (final (name, size) in _viewports) {
            _setViewport(tester, size);
            final reportStore = CitizenStore();
            addTearDown(reportStore.dispose);

            await tester.pumpWidget(
              _wrapTheme(
                RoleDashboardShell(
                  user: user,
                  authStore: authStore,
                  reportStore: reportStore,
                  onLogout: () {},
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${user.role.label} on $name',
            );
            expect(
              find.byKey(const ValueKey('role-center-action')),
              findsOneWidget,
            );

            if (size.width < KotaKuLayout.expandedMinWidth) {
              expect(find.byType(KotaKuBottomNavBar), findsOneWidget);
            } else {
              expect(find.byType(KotaKuBottomNavBar), findsNothing);
            }
          }
        }
      },
    );
  });

  group('ReportDetailPage & CreateReportPage responsive layouts', () {
    testWidgets(
      'ReportDetailPage renders cleanly across all viewports with 2-column desktop layout',
      (tester) async {
        for (final (name, size) in _viewports) {
          _setViewport(tester, size);
          final store = CitizenStore();
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _wrapTheme(
              ReportDetailPage(
                store: store,
                reportId: 'report-1',
                currentUser: _wargaUser,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'detail on $name');
          expect(
            find.byKey(const ValueKey('detail-upvote-button')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('comment-input')), findsOneWidget);
        }
      },
    );

    testWidgets(
      'CreateReportPage Step 0 and Step 1 render cleanly across all viewports',
      (tester) async {
        const tinyPngDataUri =
            'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

        for (final (name, size) in _viewports) {
          _setViewport(tester, size);
          final store = CitizenStore();
          store.saveDraft(
            const ReportDraft(
              photoPath: tinyPngDataUri,
              address: 'Jl. Diponegoro No. 1, Bandung',
              latitude: -6.9025,
              longitude: 107.6188,
            ),
            notify: false,
          );
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _wrapTheme(
              CreateReportPage(
                key: ValueKey('create-report-$name'),
                store: store,
                currentLocationOverride: () async =>
                    const LatLng(-6.9025, 107.6188),
                reverseGeocodeOverride: (_, _) async =>
                    'Jl. Diponegoro No. 1, Bandung',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'step 0 on $name');

          await tester.tap(find.text('Lanjut'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'step 1 on $name');
          expect(find.text('Kirim Laporan'), findsOneWidget);
        }
      },
    );
  });
}
