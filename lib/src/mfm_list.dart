import 'package:flutter/material.dart';
import 'package:mfm_parser/mfm_parser.dart';
import 'package:mfm/src/mfm_align_scope.dart';
import 'package:mfm/src/mfm_element_widget.dart';

/// A line which is written as a list item, such as `- foo` or `1. foo`.
class MfmListItem {
  /// nesting level. 0 is the outermost.
  final int level;

  /// number of an ordered list item. null if it is a bullet item.
  final int? number;

  /// contents after the marker.
  final List<MfmNode> children;

  const MfmListItem({
    required this.level,
    required this.number,
    required this.children,
  });

  String get marker {
    if (number != null) return "$number.";
    return const ["•", "◦", "▪"][level.clamp(0, 2)];
  }
}

final _listMarker = RegExp(r"^([ \t]*)(?:[-+]|([0-9]{1,9})\.) ");
final _lineBreak = RegExp(r"\r\n|\r|\n");

const _spacesPerLevel = 2;
const _spacesPerTab = 4;

bool _isBlock(MfmNode node) =>
    node is MfmQuote ||
    node is MfmCenter ||
    node is MfmCodeBlock ||
    node is MfmMathBlock ||
    node is MfmSearch;

/// Replaces the list lines in [nodes] with [MfmListItem].
///
/// The result contains [MfmNode] and [MfmListItem]. Other lines are kept as is.
List<Object> splitMfmList(List<MfmNode> nodes) {
  final result = <Object>[];
  final text = StringBuffer();
  var line = <MfmNode>[];
  // next number for each level.
  final counters = <int, int>{};

  void addText() {
    if (text.isEmpty) return;
    result.add(MfmText(text.toString()));
    text.clear();
  }

  void add(MfmNode node) {
    if (node is MfmText) {
      text.write(node.text);
    } else {
      addText();
      result.add(node);
    }
  }

  void endLine({required bool hasNewLine}) {
    final head = line.firstOrNull;
    final match = head is MfmText ? _listMarker.firstMatch(head.text) : null;

    if (head is MfmText && match != null) {
      final spaces = match
          .group(1)!
          .replaceAll("\t", " " * _spacesPerTab)
          .length;
      final level = spaces ~/ _spacesPerLevel;
      final written = match.group(2);

      int? number;
      if (written == null) {
        counters.removeWhere((key, _) => key >= level);
      } else {
        counters.removeWhere((key, _) => key > level);
        number = counters[level] ?? int.parse(written);
        counters[level] = number + 1;
      }

      final rest = head.text.substring(match.end);
      addText();
      result.add(MfmListItem(
        level: level,
        number: number,
        children: [if (rest.isNotEmpty) MfmText(rest), ...line.skip(1)],
      ));
    } else {
      // a blank line or a normal line ends the list.
      if (line.isNotEmpty || hasNewLine) counters.clear();
      line.forEach(add);
    }

    if (hasNewLine) text.write("\n");
    line = [];
  }

  for (final node in nodes) {
    if (node is MfmText) {
      final parts = node.text.split(_lineBreak);
      for (var i = 0; i < parts.length; i++) {
        if (i > 0) endLine(hasNewLine: true);
        if (parts[i].isNotEmpty) line.add(MfmText(parts[i]));
      }
    } else if (_isBlock(node)) {
      // the parser removes line breaks around blocks,
      // so a new line starts before and after them.
      endLine(hasNewLine: false);
      counters.clear();
      add(node);
    } else {
      line.add(node);
    }
  }
  endLine(hasNewLine: false);
  addText();

  return result;
}

/// Renders a [MfmListItem] with a hanging indent.
class MfmListItemWidget extends StatelessWidget {
  final MfmListItem item;
  final TextStyle? style;
  final int depth;

  const MfmListItemWidget({
    super.key,
    required this.item,
    required this.style,
    required this.depth,
  });

  @override
  Widget build(BuildContext context) {
    final fontSize =
        style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize ?? 14;
    final isCenter = MfmAlignScope.of(context) == TextAlign.center;

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: fontSize * 1.5 * item.level),
        child: Row(
          mainAxisAlignment:
              isCenter ? MainAxisAlignment.center : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: fontSize * 1.5),
              child: Text(
                item.marker,
                style: style,
                textScaler: TextScaler.noScaling,
              ),
            ),
            SizedBox(width: fontSize * 0.25),
            Flexible(
              child: MfmElementWidget(
                nodes: item.children,
                style: style,
                depth: depth + 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
