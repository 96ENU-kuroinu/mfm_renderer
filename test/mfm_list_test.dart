import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mfm/mfm.dart';
import 'package:mfm/src/mfm_list.dart';
import 'package:mfm_parser/mfm_parser.dart';

/// the split result as readable strings.
List<String> split(String mfm) => [
      for (final item in splitMfmList(const MfmParser().parse(mfm)))
        if (item is MfmListItem)
          "${item.level} ${item.marker} ${_text(item.children)}"
        else if (item is MfmText)
          "text ${item.text}"
        else
          (item as MfmNode).type
    ];

String _text(List<MfmNode> nodes) => nodes
    .map((node) => node is MfmText ? node.text : "<${node.type}>")
    .join();

Future<void> pump(WidgetTester tester, String mfm, {bool enable = true}) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            child: Mfm(mfmText: mfm, enableListSyntax: enable),
          ),
        ),
      ),
    ));

Finder text(String value) => find.text(value, findRichText: true);

double height(WidgetTester tester) =>
    tester.getSize(find.byType(Mfm)).height;

void main() {
  group("splitMfmList", () {
    test("bullet items", () {
      expect(split("- a\n+ b"), ["0 • a", "text \n", "0 • b"]);
    });

    test("marker needs a space", () {
      expect(split("-5度\n+1\n1.5倍"), ["text -5度\n+1\n1.5倍"]);
    });

    test("ordered items are renumbered", () {
      expect(split("3. a\n3. b\n3. c").where((e) => e != "text \n"),
          ["0 3. a", "0 4. b", "0 5. c"]);
    });

    test("blank line and normal line reset numbering", () {
      expect(split("1. a\n\n1. b\nx\n1. c").where((e) => e.startsWith("0")),
          ["0 1. a", "0 1. b", "0 1. c"]);
    });

    test("nested items keep the number of the parent", () {
      expect(
          split("1. a\n  1. b\n  1. c\n1. d\n  1. e")
              .where((e) => e != "text \n"),
          ["0 1. a", "1 1. b", "1 2. c", "0 2. d", "1 1. e"]);
    });

    test("mixed nesting and tab", () {
      expect(split("1. a\n  - b\n\t- c\n1. d").where((e) => e != "text \n"),
          ["0 1. a", "1 ◦ b", "2 ▪ c", "0 2. d"]);
    });

    test("inline nodes are kept in the item", () {
      expect(split("- a **b** c\n**- d**"),
          ["0 • a <bold> c", "text \n", "bold"]);
    });

    test("line after a block is a start of line", () {
      expect(split("> q\n- a\n```\ncode\n```\n- b"),
          ["quote", "0 • a", "blockCode", "0 • b"]);
    });

    test("CRLF", () {
      expect(split("- a\r\n- b"), ["0 • a", "text \n", "0 • b"]);
    });
  });

  group("rendering", () {
    testWidgets("disabled by default", (tester) async {
      await pump(tester, "- a", enable: false);
      expect(find.byType(MfmListItemWidget), findsNothing);
      expect(text("- a"), findsOneWidget);
    });

    testWidgets("lists in a quote and a center", (tester) async {
      await pump(tester, "> - a\n\n<center>\n- b\n</center>");
      expect(find.byType(MfmListItemWidget), findsNWidgets(2));
      expect(tester.getTopLeft(text("•").last).dx, greaterThan(50));
    });

    testWidgets("no list inside inline syntax", (tester) async {
      await pump(tester, "**- a**\n\$[fg.color=f00 - b]");
      expect(find.byType(MfmListItemWidget), findsNothing);
    });

    testWidgets("wrapped lines are aligned after the marker", (tester) async {
      await pump(tester, "- ${"あ" * 60}");
      final marker = tester.getRect(text("•"));
      final body = tester.getRect(text("あ" * 60));
      expect(body.left, greaterThanOrEqualTo(marker.right));
      expect(body.height, greaterThan(marker.height * 1.5));
    });

    testWidgets("deeper items are indented", (tester) async {
      await pump(tester, "- a\n  - b");
      expect(tester.getTopLeft(text("b")).dx,
          greaterThan(tester.getTopLeft(text("a")).dx));
    });

    testWidgets("no extra blank lines", (tester) async {
      await pump(tester, "x\ny\nz\nw", enable: false);
      final plain = height(tester);
      await pump(tester, "x\n- y\n- z\nw");
      expect(height(tester), closeTo(plain, 4));
    });

    testWidgets("blank lines are kept", (tester) async {
      await pump(tester, "x\n\ny\n\nz", enable: false);
      final plain = height(tester);
      await pump(tester, "x\n\n- y\n\nz");
      expect(height(tester), closeTo(plain, 4));
    });
  });
}
