/// The Knowledge Base's course keywords (KP, 4 Dec 2026), the same list the
/// web CRM shows (Scheduler_frontend client/lib/crm/kbKeywords.ts): buttons
/// above the training Doc, in two groups. A tap marks every place the course
/// appears, with next and previous. The team's taps put the most used first
/// (KP: "the most used one will come front as soon as team starts using it"):
/// the Scheduler counts them over 30 days (contract 0.56.0).
///
/// A keyword is a label, a key (what a tap is recorded under: never change
/// one, or its count starts again, and keep it the same as the web's) and the
/// terms that stand for it in the Doc. The terms are what the Doc actually
/// says (read 4 Dec 2026): "UG NX" and "Siemens NX", the sliding head course
/// as ESPRIT, and "mold" beside "mould". Longer terms come first, so a mark
/// covers "UG NX", not just "NX".
///
/// A term matches whole words ("cnc" never finds "CNCs", "canva" never
/// "canvas"). A term ending in * also takes longer words, marked whole
/// ("mold*" finds "Molding" and "die-mould").
library;

enum CrmKbKeywordGroup {
  mechanical('Mechanical'),
  civil('Civil & Interior');

  const CrmKbKeywordGroup(this.label);
  final String label;
}

class CrmKbKeyword {
  const CrmKbKeyword(this.key, this.label, this.group, this.terms);

  final String key;
  final String label;
  final CrmKbKeywordGroup group;

  /// What stands for the keyword in the text, one or more words each,
  /// longest first.
  final List<String> terms;

  @override
  String toString() => 'CrmKbKeyword($key)';
}

const _m = CrmKbKeywordGroup.mechanical;
const _c = CrmKbKeywordGroup.civil;

/// In KP's order: the order they keep until the team's taps say otherwise.
const crmKbKeywords = <CrmKbKeyword>[
  CrmKbKeyword('autocad', 'AutoCAD', _m, ['autocad', 'auto cad']),
  CrmKbKeyword('solidworks', 'SolidWorks', _m,
      ['solidworks', 'solid works', 'solidwork']),
  CrmKbKeyword('ug-nx', 'UG NX', _m,
      ['ug nx', 'ugnx', 'siemens nx', 'unigraphics', 'nx']),
  CrmKbKeyword('creo', 'Creo', _m, ['creo', 'pro engineer', 'pro/e']),
  CrmKbKeyword('catia', 'CATIA', _m, ['catia']),
  CrmKbKeyword('delcam', 'Delcam / PowerMill', _m,
      ['delcam', 'powermill', 'power mill']),
  CrmKbKeyword('mastercam', 'Mastercam', _m, ['mastercam', 'master cam']),
  CrmKbKeyword('cnc', 'CNC', _m, ['cnc']),
  CrmKbKeyword('vmc', 'VMC', _m, ['vmc']),
  CrmKbKeyword('mold', 'Advance mold', _m, [
    'advanced mold*',
    'advance mold*',
    'advanced mould*',
    'advance mould*',
    'mold*',
    'mould*',
  ]),
  CrmKbKeyword('sheet-metal-die', 'Sheet metal + Die', _m, [
    'sheet metal*',
    'sheetmetal*',
    'tool and die',
    'tool & die',
    'press tool*',
    'die',
    'dies',
  ]),
  CrmKbKeyword('sliding-head', 'Sliding head', _m,
      ['sliding head*', 'swiss type', 'esprit']),
  CrmKbKeyword(
      'artcam', 'ArtCAM', _m, ['artcam', 'art cam', 'cnc router*', 'router*']),
  CrmKbKeyword('autocad-2d', 'AutoCAD 2D & Isometric', _c, [
    'autocad 2d',
    'auto 2d',
    'autocad civil',
    'autocad interior',
    '2d drawing*',
    'isometric*',
  ]),
  CrmKbKeyword('revit-architecture', 'Revit Architecture', _c,
      ['revit architecture', 'revit arch']),
  CrmKbKeyword(
      'revit-structure', 'Revit Structure', _c, ['revit structure*']),
  CrmKbKeyword('revit-mep', 'Revit MEP', _c, ['revit mep', 'mep']),
  CrmKbKeyword(
      'staad-pro', 'STAAD Pro', _c, ['staad pro', 'staad.pro', 'staad']),
  CrmKbKeyword('lumion', 'Lumion walkthrough', _c,
      ['lumion', 'walkthru*', 'walkthrough*', 'walk through*']),
  CrmKbKeyword('sketchup', 'SketchUp + 101 plugins', _c,
      ['sketchup', 'sketch up', 'plugin*']),
  CrmKbKeyword('3ds-max', '3ds Max', _c, ['3ds max', '3dsmax', '3d max', '3ds']),
  CrmKbKeyword('v-ray', 'V-Ray rendering', _c, ['v ray', 'vray', 'rendering']),
  CrmKbKeyword('filmora', 'Filmora video editing', _c,
      ['filmora', 'video editing']),
  CrmKbKeyword('canva', 'Canva', _c, ['canva']),
  CrmKbKeyword('photoshop', 'Photoshop', _c, ['photoshop']),
  CrmKbKeyword('enscape', 'Enscape / Corona', _c,
      ['enscape', 'endscape', 'corona']),
];

/// The pattern's own signs, escaped as the web escapes them (the patterns are
/// unicode ones, where escaping any other sign is an error).
final _sign = RegExp(r'[.*+?^${}()|[\]\\]');
String _escape(String word) =>
    word.replaceAllMapped(_sign, (m) => '\\${m[0]}');

/// One term: its words with any space, slash or dash between them, ending at
/// the word's end unless it ends in *.
String _termPattern(String term) {
  final prefix = term.endsWith('*');
  final words = (prefix ? term.substring(0, term.length - 1) : term)
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map(_escape)
      .join(r'[\s\u00a0/\-]+');
  return prefix ? '$words[\\p{L}\\p{N}]*' : '$words(?![\\p{L}])';
}

final _patterns = <String, RegExp>{};

/// The keyword as a pattern. Group 1 is the match itself; the character
/// before it (the start, or anything but a letter or digit) sits outside the
/// group, as on the web.
RegExp crmKbKeywordPattern(CrmKbKeyword k) => _patterns.putIfAbsent(
    k.key,
    () => RegExp(
          '(?:^|[^\\p{L}\\p{N}])(${k.terms.map(_termPattern).join('|')})',
          caseSensitive: false,
          unicode: true,
        ));

/// Every place the keyword is in [text]: where each match starts and ends
/// (the word itself, not the character before it).
List<({int start, int end})> crmKbKeywordRanges(CrmKbKeyword k, String text) => [
      for (final m in crmKbKeywordPattern(k).allMatches(text))
        (start: m.end - m.group(1)!.length, end: m.end),
    ];

/// One group's keywords, the team's most tapped first; equal counts keep KP's
/// order.
List<CrmKbKeyword> crmKbKeywordsByUse(
    CrmKbKeywordGroup group, Map<String, int>? uses) {
  int n(CrmKbKeyword k) {
    final v = uses?[k.key] ?? 0;
    return v < 0 ? 0 : v;
  }

  final indexed = [
    for (var i = 0; i < crmKbKeywords.length; i++)
      if (crmKbKeywords[i].group == group) (k: crmKbKeywords[i], i: i),
  ];
  indexed.sort((a, b) {
    final byUse = n(b.k).compareTo(n(a.k));
    return byUse != 0 ? byUse : a.i.compareTo(b.i);
  });
  return [for (final e in indexed) e.k];
}

/// The group shown first when nothing was picked yet: the one the team taps
/// more, else Mechanical.
CrmKbKeywordGroup crmKbFirstGroup(Map<String, int>? uses) {
  int total(CrmKbKeywordGroup g) => crmKbKeywords
      .where((k) => k.group == g)
      .fold<int>(0, (t, k) => t + (uses?[k.key] ?? 0));
  return total(_c) > total(_m) ? _c : _m;
}
