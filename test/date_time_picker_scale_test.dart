import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oasx/modules/args/index.dart';

void main() {
  testWidgets('DateTimePicker keeps full text height at 130% font scale', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: Center(
              child: DateTimePicker(
                value: '2026-11-30 09:53:13',
                onChange: (_) {},
                notHoverStyle: const TextStyle(fontSize: 12),
                hoverStyle: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ),
      ),
    );

    final paragraph = tester.renderObject<RenderParagraph>(
      find.text('2026-11-30 09:53:13'),
    );
    expect(
      paragraph.size.height,
      greaterThanOrEqualTo(paragraph.getMinIntrinsicHeight(double.infinity) - 0.01),
    );
    expect(tester.takeException(), isNull);
  });
}
