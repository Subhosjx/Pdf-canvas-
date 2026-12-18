import 'dart:convert';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_canvas/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows an empty canvas and PDF import action', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PdfCanvasApp());
    await tester.pumpAndSettle();

    expect(find.text('PDF CANVAS'), findsOneWidget);
    expect(find.text('Make room for ideas.'), findsOneWidget);
    expect(find.text('Choose PDF files'), findsOneWidget);
    expect(find.byKey(const Key('canvas-minimap')), findsOneWidget);
    expect(find.text('© @sjx · Dec 2026'), findsOneWidget);
  });

  testWidgets('minimap navigates to the selected canvas area', (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PdfCanvasApp());
    await tester.pumpAndSettle();

    final minimap = find.byKey(const Key('canvas-minimap'));
    final minimapTopLeft = tester.getTopLeft(minimap);
    final minimapSize = tester.getSize(minimap);
    await tester.tapAt(
      minimapTopLeft +
          Offset(minimapSize.width * 0.9, minimapSize.height * 0.85),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));

    final preferences = await SharedPreferences.getInstance();
    final workspaces =
        jsonDecode(preferences.getString('saved_workspaces')!) as List;
    final canvasPosition = workspaces.first['canvasPosition'] as List;
    expect(canvasPosition[0], greaterThan(0));
    expect(canvasPosition[1], greaterThan(0));
  });

  testWidgets('restores a named workspace and saves new workspaces', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'saved_workspaces': jsonEncode([
        {
          'id': 'reading',
          'name': 'Reading Desk',
          'notes': 'Pick up at chapter four',
          'notePosition': [420, 34],
          'canvasPosition': [0, 0],
          'documents': [],
        },
      ]),
      'active_workspace': 'reading',
    });

    await tester.pumpWidget(const PdfCanvasApp());
    await tester.pumpAndSettle();

    expect(find.text('Reading Desk'), findsOneWidget);
    expect(find.text('Pick up at chapter four'), findsOneWidget);

    final noteGesture = await tester.startGesture(
      tester.getCenter(find.text('Canvas note')),
    );
    await noteGesture.moveBy(const Offset(50, 40));
    await noteGesture.up();
    await tester.pumpAndSettle();

    final canvasOrigin = tester.getTopLeft(
      find.byKey(const Key('canvas-viewport')),
    );
    final canvasGesture = await tester.startGesture(
      canvasOrigin + const Offset(500, 700),
    );
    await canvasGesture.moveBy(const Offset(-100, -100));
    await canvasGesture.up();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));

    var preferences = await SharedPreferences.getInstance();
    var savedWorkspaces =
        jsonDecode(preferences.getString('saved_workspaces')!) as List;
    expect(savedWorkspaces.first['notePosition'], [470, 74]);
    expect(savedWorkspaces.first['canvasPosition'], [100, 100]);

    await tester.tap(find.text('Workspaces'));
    await tester.pumpAndSettle();
    expect(find.text('Reading Desk'), findsNWidgets(2));

    await tester.enterText(
      find.byKey(const Key('new-workspace-name')),
      'Research Notes',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));

    preferences = await SharedPreferences.getInstance();
    final workspaces =
        jsonDecode(preferences.getString('saved_workspaces')!) as List;
    expect(workspaces, hasLength(2));
    expect(preferences.getString('active_workspace'), isNot('reading'));
  });
}
