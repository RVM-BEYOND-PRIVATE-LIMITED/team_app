// team_app #156 (review of the flip, plan step 6): theme limits a call
// site has to work around, guarded in the source so a new screen cannot
// repeat them.
//
// 1. An AppBar re-themes its actions with on-shell but keeps no disabled
//    colour, so a disabled action falls back to Material's text colour at
//    38%: near-black on the near-black shell (1.03:1 in light). An app-bar
//    IconButton that can be disabled passes `disabledColor:` (shellMuted).
// 2. IconButton.filled takes the theme's text-coloured foreground on its
//    orange fill (2.37:1 in dark), so it passes RvmTheme.filledIconButton.
// 3. The date picker's day numbers wrap at large text on a 320 px phone
//    ("24" showed as "2"), which no theme value fixes, so every picker
//    opens through core_ui's showRvmDatePicker
//    (test/real_fonts/date_picker_fit_issue156_test.dart).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// [src] with every comment and string literal (interpolations included)
/// turned into spaces, line breaks kept: offsets and line numbers stay, and
/// no bracket, quote or `null` inside them is read as code.
String _code(String src) {
  final out = src.split('');
  void blank(int from, int to) {
    for (var k = from; k < to && k < out.length; k++) {
      if (out[k] != '\n') out[k] = ' ';
    }
  }

  late int Function(int, {bool untilBrace}) code;

  /// Skips the string literal starting at [i]; returns the index after it.
  int string(int i) {
    var j = i;
    final raw = src[j] == 'r';
    if (raw) j++;
    final q = src[j];
    final triple = src.startsWith(q * 3, j);
    final close = triple ? q * 3 : q;
    j += close.length;
    while (j < src.length) {
      if (!raw && src[j] == '\\') {
        j += 2;
      } else if (src.startsWith(close, j)) {
        return j + close.length;
      } else if (!raw && src.startsWith(r'${', j)) {
        j = code(j + 2, untilBrace: true);
      } else {
        j++;
      }
    }
    return j;
  }

  code = (int i, {bool untilBrace = false}) {
    var depth = 0;
    while (i < src.length) {
      final c = src[i];
      if (src.startsWith('//', i)) {
        final e = src.indexOf('\n', i);
        final stop = e < 0 ? src.length : e;
        blank(i, stop);
        i = stop;
      } else if (src.startsWith('/*', i)) {
        final e = src.indexOf('*/', i + 2);
        final stop = e < 0 ? src.length : e + 2;
        blank(i, stop);
        i = stop;
      } else if (c == "'" ||
          c == '"' ||
          (c == 'r' &&
              i + 1 < src.length &&
              (src[i + 1] == "'" || src[i + 1] == '"') &&
              (i == 0 || !RegExp(r'\w').hasMatch(src[i - 1])))) {
        final e = string(i);
        blank(i, e);
        i = e;
      } else if (c == '{') {
        depth++;
        i++;
      } else if (c == '}') {
        if (untilBrace && depth == 0) return i + 1;
        depth--;
        i++;
      } else {
        i++;
      }
    }
    return i;
  };
  code(0);
  return out.join();
}

/// The text from [open] (an opening bracket) to its matching close, in
/// [src] as [_code] returns it.
String _enclosed(String src, int open) {
  const pairs = {'(': ')', '[': ']', '{': '}'};
  final stack = <String>[];
  for (var i = open; i < src.length; i++) {
    final c = src[i];
    if (pairs.containsKey(c)) {
      stack.add(pairs[c]!);
    } else if (stack.isNotEmpty && c == stack.last) {
      stack.removeLast();
      if (stack.isEmpty) return src.substring(open, i + 1);
    }
  }
  return src.substring(open);
}

/// The top-level `name: value` arguments of a call's `(...)` text, in
/// [_code] form.
Map<String, String> _namedArgs(String call) {
  final inner = call.substring(1, call.length - 1);
  final args = <String>[];
  var depth = 0, start = 0;
  for (var i = 0; i < inner.length; i++) {
    final c = inner[i];
    if ('([{'.contains(c)) {
      depth++;
    } else if (')]}'.contains(c)) {
      depth--;
    } else if (c == ',' && depth == 0) {
      args.add(inner.substring(start, i));
      start = i + 1;
    }
  }
  args.add(inner.substring(start));
  return {
    for (final a in args)
      if (RegExp(r'^\s*(\w+)\s*:').firstMatch(a) case final m?)
        m.group(1)!: a.substring(m.end).trim(),
  };
}

/// The widget whose `actions:` list starts at [at]: the nearest owner
/// named before it.
String? _owner(String src, int at) {
  const owners = [
    'AppBar(',
    'SliverAppBar(',
    'TeamScaffold(',
    'TeamPageHeader(',
    'TeamCollapsingHeader(',
    'AlertDialog(',
    'Dialog(',
  ];
  String? best;
  var bestAt = -1;
  for (final o in owners) {
    final k = src.lastIndexOf(o, at);
    if (k > bestAt) {
      bestAt = k;
      best = o;
    }
  }
  return best;
}

/// Disabled-able IconButtons in app-bar actions with no disabledColor.
List<String> _undimmedAppBarActions(String path, String source) {
  final src = _code(source);
  final offenders = <String>[];
  for (final m
      in RegExp(r'actions:\s*(?:const\s*)?(?:<Widget>)?\[').allMatches(src)) {
    final owner = _owner(src, m.start);
    if (owner != 'AppBar(' &&
        owner != 'SliverAppBar(' &&
        owner != 'TeamScaffold(') {
      continue;
    }
    final list = _enclosed(src, m.end - 1);
    for (final b in RegExp(r'\bIconButton\(').allMatches(list)) {
      final args = _namedArgs(_enclosed(list, b.end - 1));
      final onPressed = args['onPressed'] ?? 'null';
      if (RegExp(r'\bnull\b').hasMatch(onPressed) &&
          !args.containsKey('disabledColor')) {
        final line = src.substring(0, m.start).split('\n').length;
        offenders.add('$path:$line actions: IconButton(onPressed: '
            '${onPressed.replaceAll(RegExp(r'\s+'), ' ')})');
      }
    }
  }
  return offenders;
}

/// IconButton.filled calls without RvmTheme.filledIconButton.
List<String> _unstyledFilled(String path, String source) => [
      for (final src in [_code(source)])
        for (final m in RegExp(r'\bIconButton\.filled\(').allMatches(src))
          if (!(_namedArgs(_enclosed(src, m.end - 1))['style'] ?? '')
              .contains('RvmTheme.filledIconButton('))
            '$path:${src.substring(0, m.start).split('\n').length}',
    ];

Iterable<(String, String)> _libSources() sync* {
  final root = Directory('lib');
  expect(root.existsSync(), isTrue, reason: 'run from rvm_team_app');
  for (final f in root.listSync(recursive: true).whereType<File>()) {
    if (f.path.endsWith('.dart')) {
      yield (f.path.replaceAll('\\', '/'), f.readAsStringSync());
    }
  }
}

void main() {
  test('a disabled app-bar action is shell-muted, not near-black', () {
    final offenders = [
      for (final (path, src) in _libSources())
        ..._undimmedAppBarActions(path, src),
    ];
    expect(offenders, isEmpty,
        reason: 'Pass disabledColor: context.palette.shellMuted:\n'
            '${offenders.join('\n')}');
  });

  test('every IconButton.filled passes RvmTheme.filledIconButton', () {
    final offenders = [
      for (final (path, src) in _libSources()) ..._unstyledFilled(path, src),
    ];
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('every date picker opens through showRvmDatePicker', () {
    final offenders = [
      for (final (path, source) in _libSources())
        for (final m in RegExp(r'\bshowDatePicker\(').allMatches(_code(source)))
          '$path:${source.substring(0, m.start).split('\n').length}',
    ];
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('the guards see what they look for', () {
    const caught = '''
AppBar(title: Text('a, b'), actions: [
  IconButton(tooltip: 'x', onPressed: busy ? null : go, icon: Icon(Icons.a)),
  BlocBuilder<B, S>(builder: (c, s) => IconButton(
      onPressed: s.canEdit
          ? () => c.read<B>().add(const E())
          : null,
      icon: const Icon(Icons.b))),
]);
TeamScaffold(title: 'T', actions: [
  IconButton(onPressed: null, icon: Icon(Icons.c)),
]);
''';
    expect(_undimmedAppBarActions('x', caught), hasLength(3));
    const fine = '''
AppBar(actions: [
  IconButton(onPressed: go, icon: Icon(Icons.a)),
  IconButton(disabledColor: p.shellMuted, onPressed: busy ? null : go,
      icon: Icon(Icons.b)),
]);
AlertDialog(content: Text('c'), actions: [
  IconButton(onPressed: busy ? null : go, icon: Icon(Icons.c)),
]);
''';
    expect(_undimmedAppBarActions('x', fine), isEmpty);
    expect(_unstyledFilled('x', '''
IconButton.filled(onPressed: go, icon: Icon(Icons.send));
IconButton.filled(style: IconButton.styleFrom(), onPressed: go, icon: i);
'''), hasLength(2));
    expect(_unstyledFilled('x', '''
IconButton.filled(
    style: RvmTheme.filledIconButton(context.palette),
    onPressed: go,
    icon: const Icon(Icons.send));
'''), isEmpty);
  });
}
