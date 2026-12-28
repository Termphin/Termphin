import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/utils/platform_info.dart';

void main() {
  final phone = TargetPlatformVariant.only(TargetPlatform.android);

  Future<bool> wideAt(WidgetTester tester, Size size) async {
    late bool wide;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: size),
        child: Builder(
          builder: (context) {
            wide = isWideLayout(context);
            return const SizedBox();
          },
        ),
      ),
    );
    return wide;
  }

  testWidgets('a phone turned to landscape gets the sidebar', (tester) async {
    expect(await wideAt(tester, const Size(915, 412)), isTrue);
  }, variant: phone);

  testWidgets('a portrait phone keeps the bottom bar', (tester) async {
    expect(await wideAt(tester, const Size(412, 915)), isFalse);
  }, variant: phone);

  testWidgets('an opened foldable gets the sidebar, folding it brings the '
      'bottom bar back', (tester) async {
    expect(await wideAt(tester, const Size(852, 883)), isTrue);
    expect(await wideAt(tester, const Size(669, 951)), isTrue);
    expect(await wideAt(tester, const Size(443, 994)), isFalse);
  }, variant: phone);

  testWidgets('only an opened foldable and an upright tablet are a book', (
    tester,
  ) async {
    late bool book;
    Future<bool> bookAt(Size size) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: Builder(
            builder: (context) {
              book = isBookLayout(context);
              return const SizedBox();
            },
          ),
        ),
      );
      return book;
    }

    expect(await bookAt(const Size(852, 883)), isTrue);
    expect(await bookAt(const Size(951, 669)), isTrue);
    expect(await bookAt(const Size(834, 1194)), isTrue);
    expect(await bookAt(const Size(412, 915)), isFalse);
    expect(await bookAt(const Size(915, 412)), isFalse);
    expect(await bookAt(const Size(1194, 834)), isFalse);
  }, variant: phone);

  testWidgets('half a split screen keeps the bottom bar even when it is wider '
      'than tall, or the sidebar would leave the screen a sliver', (
    tester,
  ) async {
    expect(await wideAt(tester, const Size(412, 400)), isFalse);
  }, variant: phone);
}
