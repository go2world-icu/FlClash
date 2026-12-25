import 'package:fl_clash/xboard/features/auth/auth_text_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('an input client edit during layout survives selection updates', (
    tester,
  ) async {
    final controller = AuthTextController();
    addTearDown(controller.dispose);
    final form = GlobalKey<FormFieldState<String>>();
    EditableTextState? client;
    const edit = TextEditingValue(
      text: '输入',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    Widget page() => MaterialApp(
      home: Material(
        child: Column(
          children: [
            TextFormField(key: form, controller: controller),
            LayoutBuilder(
              builder: (_, _) {
                client?.updateEditingValue(edit);
                return const SizedBox();
              },
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(page());
    await tester.showKeyboard(find.byType(TextFormField));
    client = tester.state<EditableTextState>(find.byType(EditableText));
    await tester.pumpWidget(page());
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(controller.value, edit);
    expect(form.currentState!.value, edit.text);
  });

  testWidgets('an edit during layout reaches listeners once after the frame', (
    tester,
  ) async {
    final controller = AuthTextController();
    addTearDown(controller.dispose);
    final edits = <TextEditingValue>[];
    controller.addListener(() => edits.add(controller.value));
    const last = TextEditingValue(
      text: 'input',
      selection: TextSelection.collapsed(offset: 5),
      composing: TextRange(start: 0, end: 5),
    );
    await tester.pumpWidget(
      LayoutBuilder(
        builder: (_, _) {
          controller.text = 'in';
          controller.value = last;
          expect(edits, isEmpty);
          return const SizedBox();
        },
      ),
    );
    expect(edits, [last]);
    controller.clear();
    expect(controller.text, isEmpty);
    expect(edits.length, 2);
  });

  testWidgets('a disposed field ignores deferred edits', (tester) async {
    final controller = AuthTextController();
    await tester.pumpWidget(
      LayoutBuilder(
        builder: (_, _) {
          controller.text = 'pending';
          controller.dispose();
          return const SizedBox();
        },
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
