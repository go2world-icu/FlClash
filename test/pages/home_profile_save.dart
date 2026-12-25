part of 'home_test.dart';

Future<void> _waitForSave(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 150 && !done(); i++) {
    await settle(tester, 1);
  }
}

Future<void> _waitForEditorClose(WidgetTester tester) => _waitForSave(
  tester,
  () => find.byType(EditProfileView, skipOffstage: false).evaluate().isEmpty,
);

class _ProfileValidation extends ProfilesAction {
  final attempts = <String>[];
  FutureOr<String?> Function() validate = () => null;

  @override
  Future<String?> validateConfigWithData(List<int> data) async {
    attempts.add(String.fromCharCodes(data));
    return validate();
  }
}
