import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/kotaku_app.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/widgets/report_card.dart';

void main() {
  testWidgets('citizen can switch to their reports', (tester) async {
    await tester.pumpWidget(const KotaKuApp());
    await tester.pumpAndSettle();

    expect(find.byType(ReportCard), findsOneWidget);

    await tester.tap(find.byIcon(Icons.assignment_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Laporanku'), findsNWidgets(2));
    expect(find.byType(ReportCard), findsOneWidget);
  });

  testWidgets('citizen can comment on a report', (tester) async {
    await tester.pumpWidget(const KotaKuApp());
    await tester.pumpAndSettle();

    final reportCard = find.byType(ReportCard).first;
    await tester.ensureVisible(reportCard);
    await tester.tap(reportCard);
    await tester.pumpAndSettle();

    expect(find.byType(ReportDetailPage), findsOneWidget);
    final commentInput = find.byKey(const ValueKey('comment-input'));
    await tester.ensureVisible(commentInput);
    await tester.enterText(commentInput, 'Mohon segera ditangani.');
    final sendComment = find.byTooltip('Kirim komentar');
    await tester.ensureVisible(sendComment);
    await tester.tap(sendComment);
    await tester.pumpAndSettle();

    expect(find.text('Mohon segera ditangani.'), findsOneWidget);
  });
}
