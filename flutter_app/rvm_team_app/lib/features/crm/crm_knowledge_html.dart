import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'crm_kb_keywords.dart';

/// The server's cleaned Sales Knowledge Base HTML, drawn with Flutter widgets
/// only (team_app #158). No package is added: the allowed subset is h1, h2,
/// p, ul/ol/li, table/tr/td/th, strong/b, em/i, u and br. Bold, italic and
/// underline nest, and an underline is never dropped (it marks the training's
/// bonus points). Tables scroll sideways inside the page, so a 320 dp phone
/// keeps its body text readable. Anything else (images, links, comments) is
/// ignored: the screen never loads a Doc URL.
///
/// With a [keyword] (a course button, KP 4 Dec 2026), every place the course
/// is in the Doc is marked, the [current] one stronger, and the page scrolls
/// to the current one; [onMatches] hears how many places there are.
class CrmKnowledgeHtmlView extends StatefulWidget {
  const CrmKnowledgeHtmlView({
    super.key,
    required this.html,
    this.sectionKeys = const {},
    this.keyword,
    this.current = 0,
    this.onMatches,
  });

  final String html;

  /// A [GlobalKey] per section id, so the section list can jump to a heading.
  final Map<String, GlobalKey> sectionKeys;

  /// The course whose places are marked, or null for none.
  final CrmKbKeyword? keyword;

  /// Which place (from 0, in reading order) is the current one.
  final int current;

  /// Told the number of places once they are drawn, and again whenever the
  /// keyword or the number changes.
  final ValueChanged<int>? onMatches;

  @override
  State<CrmKnowledgeHtmlView> createState() => _CrmKnowledgeHtmlViewState();
}

class _CrmKnowledgeHtmlViewState extends State<CrmKnowledgeHtmlView> {
  late List<_HtmlNode> _nodes;

  /// On the block that holds the current place, so it can be scrolled to.
  final _currentKey = GlobalKey(debugLabel: 'kb-current-place');

  /// What [CrmKnowledgeHtmlView.onMatches] was last told ("key:count"), and
  /// the place last scrolled to ("key#index").
  String? _told;
  String? _shown;

  @override
  void initState() {
    super.initState();
    _nodes = _parseHtml(widget.html);
  }

  @override
  void didUpdateWidget(covariant CrmKnowledgeHtmlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html) {
      _nodes = _parseHtml(widget.html);
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyword = widget.keyword;
    final p = context.palette;
    final find = keyword == null
        ? null
        : _Find(
            keyword: keyword,
            current: widget.current,
            currentKey: _currentKey,
            hit: p.accentTint,
            currentHit: p.primary.withValues(alpha: 0.45),
          );
    final children = _Render(context, widget.sectionKeys, find).blocks(_nodes);
    _afterBuild(find);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  /// Once the frame is drawn: tells the screen how many places there are and
  /// scrolls to the current one, each only when it changed.
  void _afterBuild(_Find? find) {
    if (find == null) {
      _told = null;
      _shown = null;
      return;
    }
    final count = find.count;
    final told = '${find.keyword.key}:$count';
    if (told != _told) {
      _told = told;
      final onMatches = widget.onMatches;
      if (onMatches != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) onMatches(count);
        });
      }
    }
    if (!find.placed) return;
    final shown = '${find.keyword.key}#${find.current}';
    if (shown == _shown) return;
    _shown = shown;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _currentKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: RvmMotion.of(context, const Duration(milliseconds: 250)),
        alignment: 0.3,
      );
    });
  }
}

// ── A very small HTML tree ──────────────────────────────────────────────────

abstract class _HtmlNode {
  const _HtmlNode();
}

class _HtmlText extends _HtmlNode {
  const _HtmlText(this.text);
  final String text;
}

class _HtmlElement extends _HtmlNode {
  _HtmlElement(this.tag, this.attrs);
  final String tag;
  final Map<String, String> attrs;
  final List<_HtmlNode> children = [];
}

const _voidTags = {'br', 'img', 'hr', 'meta', 'link', 'input'};

/// Parses the cleaned HTML into a small tree. Comments and processing
/// instructions are dropped; an unclosed element simply keeps what follows.
List<_HtmlNode> _parseHtml(String html) {
  final root = _HtmlElement('root', const {});
  final stack = <_HtmlElement>[root];
  var i = 0;
  while (i < html.length) {
    final lt = html.indexOf('<', i);
    if (lt < 0) {
      _addText(stack.last, html.substring(i));
      break;
    }
    if (lt > i) _addText(stack.last, html.substring(i, lt));
    if (html.startsWith('<!--', lt)) {
      final end = html.indexOf('-->', lt + 4);
      i = end < 0 ? html.length : end + 3;
      continue;
    }
    final gt = html.indexOf('>', lt + 1);
    if (gt < 0) {
      _addText(stack.last, html.substring(lt));
      break;
    }
    final raw = html.substring(lt + 1, gt).trim();
    i = gt + 1;
    if (raw.isEmpty || raw.startsWith('!') || raw.startsWith('?')) continue;
    if (raw.startsWith('/')) {
      final tag = raw.substring(1).trim().toLowerCase();
      for (var s = stack.length - 1; s > 0; s--) {
        if (stack[s].tag == tag) {
          stack.removeRange(s, stack.length);
          break;
        }
      }
      continue;
    }
    final selfClosing = raw.endsWith('/');
    final body = selfClosing ? raw.substring(0, raw.length - 1) : raw;
    final nameEnd = body.indexOf(RegExp(r'[\s/]'));
    final tag =
        (nameEnd < 0 ? body : body.substring(0, nameEnd)).trim().toLowerCase();
    if (tag.isEmpty) continue;
    final element = _HtmlElement(
        tag, _attributes(nameEnd < 0 ? '' : body.substring(nameEnd)));
    stack.last.children.add(element);
    if (!selfClosing && !_voidTags.contains(tag)) stack.add(element);
  }
  return root.children;
}

void _addText(_HtmlElement parent, String text) {
  if (text.isEmpty) return;
  parent.children.add(_HtmlText(text));
}

final _attribute = RegExp(
    r'''([a-zA-Z_:][-a-zA-Z0-9_:.]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''');

Map<String, String> _attributes(String source) {
  final attrs = <String, String>{};
  for (final m in _attribute.allMatches(source)) {
    final name = m.group(1)!.toLowerCase();
    final value = m.group(2) ?? m.group(3) ?? m.group(4) ?? '';
    attrs[name] = _decodeEntities(value);
  }
  return attrs;
}

final _entity = RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z][a-zA-Z0-9]*);');

String _decodeEntities(String text) => text.replaceAllMapped(_entity, (m) {
      final name = m.group(1)!;
      if (name.startsWith('#x') || name.startsWith('#X')) {
        final code = int.tryParse(name.substring(2), radix: 16);
        return code == null ? m.group(0)! : String.fromCharCode(code);
      }
      if (name.startsWith('#')) {
        final code = int.tryParse(name.substring(1));
        return code == null ? m.group(0)! : String.fromCharCode(code);
      }
      return switch (name.toLowerCase()) {
        'amp' => '&',
        'lt' => '<',
        'gt' => '>',
        'quot' => '"',
        'apos' => "'",
        'nbsp' => ' ',
        _ => m.group(0)!,
      };
    });

String _cleanText(String text) =>
    _decodeEntities(text).replaceAll(RegExp(r'\s+'), ' ');

// ── Rendering ───────────────────────────────────────────────────────────────

class _Marks {
  const _Marks(
      {this.bold = false, this.italic = false, this.underline = false});
  final bool bold;
  final bool italic;
  final bool underline;

  _Marks withTag(String tag) => switch (tag) {
        'strong' ||
        'b' =>
          _Marks(bold: true, italic: italic, underline: underline),
        'em' || 'i' => _Marks(bold: bold, italic: true, underline: underline),
        'u' => _Marks(bold: bold, italic: italic, underline: true),
        _ => this,
      };

  TextStyle apply(TextStyle base) => base.copyWith(
        fontWeight: bold ? FontWeight.w700 : base.fontWeight,
        fontStyle: italic ? FontStyle.italic : base.fontStyle,
        decoration: underline ? TextDecoration.underline : base.decoration,
      );
}

/// One drawing's keyword marks: the places are counted in reading order as
/// they are drawn, and the block holding the [current] one is put under
/// [currentKey].
class _Find {
  _Find({
    required this.keyword,
    required this.current,
    required this.currentKey,
    required this.hit,
    required this.currentHit,
  });

  final CrmKbKeyword keyword;
  final int current;
  final GlobalKey currentKey;
  final Color hit;
  final Color currentHit;

  /// The places drawn so far.
  int count = 0;

  /// Whether the current place was drawn (it is not when [current] is past
  /// the last place).
  bool placed = false;

  /// Whether the block being drawn holds the current place.
  bool inBlock = false;
}

TextStyle _base(BuildContext context, TextStyle style) =>
    style.copyWith(color: context.palette.text);

class _Render {
  _Render(this.context, this.sectionKeys, this.find);

  final BuildContext context;
  final Map<String, GlobalKey> sectionKeys;
  final _Find? find;

  List<InlineSpan> _inlineSpans(List<_HtmlNode> nodes, TextStyle base) {
    final spans = <InlineSpan>[];

    // A run of text, its keyword places marked.
    void add(String text, TextStyle style) {
      final f = find;
      if (f == null) {
        spans.add(TextSpan(text: text, style: style));
        return;
      }
      var at = 0;
      for (final place in crmKbKeywordRanges(f.keyword, text)) {
        if (place.start > at) {
          spans.add(
              TextSpan(text: text.substring(at, place.start), style: style));
        }
        final current = f.count == f.current;
        if (current) {
          f.placed = true;
          f.inBlock = true;
        }
        spans.add(TextSpan(
          text: text.substring(place.start, place.end),
          style: style.copyWith(
              backgroundColor: current ? f.currentHit : f.hit),
        ));
        f.count++;
        at = place.end;
      }
      if (at < text.length) {
        spans.add(TextSpan(text: text.substring(at), style: style));
      }
    }

    void walk(List<_HtmlNode> list, _Marks current) {
      final buffer = StringBuffer();
      void flush() {
        if (buffer.isEmpty) return;
        final text = _cleanText(buffer.toString());
        buffer.clear();
        if (text.isNotEmpty) add(text, current.apply(base));
      }

      for (final node in list) {
        if (node is _HtmlText) {
          buffer.write(node.text);
        } else if (node is _HtmlElement) {
          if (node.tag == 'br') {
            flush();
            spans.add(TextSpan(text: '\n', style: current.apply(base)));
          } else if (node.tag == 'img' ||
              node.tag == 'script' ||
              node.tag == 'style') {
            // Not part of the allowed subset; the cleaned copy may hold an
            // embedded image, which this screen does not draw.
          } else if (_voidTags.contains(node.tag)) {
            continue;
          } else {
            flush();
            walk(node.children, current.withTag(node.tag));
            flush();
          }
        }
      }
      flush();
    }

    walk(nodes, const _Marks());
    return spans;
  }

  /// One block of running text (a heading, a paragraph, a list item or a
  /// table cell), under the current place's key when it holds that place.
  Widget _text(List<_HtmlNode> nodes, TextStyle style) {
    find?.inBlock = false;
    final spans = _inlineSpans(nodes, style);
    if (spans.isEmpty) return const SizedBox.shrink();
    final text =
        Text.rich(TextSpan(children: spans, style: _base(context, style)));
    final f = find;
    if (f == null || !f.inBlock) return text;
    f.inBlock = false;
    return KeyedSubtree(key: f.currentKey, child: text);
  }

  List<Widget> blocks(List<_HtmlNode> nodes) {
    final widgets = <Widget>[];
    for (final node in nodes) {
      if (node is _HtmlText) {
        if (_cleanText(node.text).trim().isEmpty) continue;
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
          child: _text([node], RvmType.body),
        ));
        continue;
      }
      if (node is! _HtmlElement) continue;
      switch (node.tag) {
        case 'h1':
        case 'h2':
        case 'h3':
          final key = sectionKeys[node.attrs['id']];
          final style = node.tag == 'h1' ? RvmType.h2 : RvmType.h3;
          widgets.add(Padding(
            key: key,
            padding: EdgeInsets.only(
                top: widgets.isEmpty ? 0 : RvmSpacing.md,
                bottom: RvmSpacing.sm),
            child: Semantics(
              header: true,
              child: _text(node.children, style),
            ),
          ));
        case 'p':
          widgets.add(Padding(
            padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
            child: _text(node.children, RvmType.body),
          ));
        case 'ul':
        case 'ol':
          widgets.add(_list(node, ordered: node.tag == 'ol'));
          widgets.add(const SizedBox(height: RvmSpacing.sm));
        case 'table':
          widgets.add(_table(node));
          widgets.add(const SizedBox(height: RvmSpacing.sm));
        default:
          widgets.addAll(blocks(node.children));
      }
    }
    return widgets;
  }

  Widget _list(_HtmlElement node, {required bool ordered}) {
    final items = [
      for (final child in node.children)
        if (child is _HtmlElement && child.tag == 'li') child,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    ordered ? '${i + 1}.' : '•',
                    style: _base(context, RvmType.body),
                  ),
                ),
                Expanded(child: _text(items[i].children, RvmType.body)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _table(_HtmlElement node) {
    final rows = [
      for (final child in node.children)
        if (child is _HtmlElement && child.tag == 'tr') child,
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final cells = [
      for (final row in rows)
        [
          for (final cell in row.children)
            if (cell is _HtmlElement && (cell.tag == 'td' || cell.tag == 'th'))
              cell,
        ],
    ];
    final columns =
        cells.fold<int>(0, (max, row) => row.length > max ? row.length : max);
    if (columns == 0) return const SizedBox.shrink();
    final p = context.palette;
    final head = RvmType.bodySm.copyWith(fontWeight: FontWeight.w700);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(color: p.border),
        children: [
          for (final row in cells)
            TableRow(
              children: [
                for (var i = 0; i < columns; i++)
                  if (i < row.length)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: _text(row[i].children,
                          row[i].tag == 'th' ? head : RvmType.bodySm),
                    )
                  else
                    const SizedBox.shrink(),
              ],
            ),
        ],
      ),
    );
  }
}
