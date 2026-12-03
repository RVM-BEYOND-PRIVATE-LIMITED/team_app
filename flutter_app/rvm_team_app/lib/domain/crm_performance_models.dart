/// The Sales performance module in the Team app (team_app #159, #162, #163,
/// #164). Every reply is numbers and names from the server; nothing here is
/// written to disk, and a null is shown as `-` by the screens. A parser keeps
/// what it understands and drops the rest, so a newer server never blanks a
/// whole screen.
library;

import 'package:equatable/equatable.dart';

// ── small readers ───────────────────────────────────────────────────────────

int? perfInt(Object? value) => switch (value) {
      int i => i,
      num n => n.toInt(),
      String s => int.tryParse(s.trim()),
      _ => null,
    };

double? perfDouble(Object? value) => switch (value) {
      num n => n.toDouble(),
      String s => double.tryParse(s.trim()),
      _ => null,
    };

String? perfString(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

DateTime? perfDate(Object? value) {
  final text = perfString(value);
  if (text == null) return null;
  return DateTime.tryParse(text)?.toLocal();
}

Map<String, dynamic> perfMap(Object? value) =>
    value is Map ? value.cast<String, dynamic>() : const <String, dynamic>{};

List<dynamic> perfList(Object? value) => value is List ? value : const [];

bool perfBool(Object? value, {bool fallback = false}) =>
    value is bool ? value : fallback;

/// A percentage from either a number or the contract's `{pct, n}` object.
double? perfPct(Object? value) {
  if (value is Map) return perfDouble(value['pct'] ?? value['percent']);
  return perfDouble(value);
}

/// A period as the server names it. The app shows the server's dates, never a
/// week it computed itself.
class CrmPerfPeriod extends Equatable {
  const CrmPerfPeriod({this.key, this.from, this.to, this.label = ''});

  /// `this_week`, `last_week` or `this_month`, as the server names it.
  final String? key;
  final DateTime? from;
  final DateTime? to;
  final String label;

  static CrmPerfPeriod parse(Object? value) {
    if (value is String) {
      return CrmPerfPeriod(key: value, label: _periodLabel(value));
    }
    final map = perfMap(value);
    final key = perfString(map['key']);
    return CrmPerfPeriod(
      key: key,
      from: perfDate(map['from']),
      to: perfDate(map['to']),
      label: perfString(map['label']) ?? _periodLabel(key),
    );
  }

  static String _periodLabel(String? key) => switch (key) {
        'this_week' => 'This week',
        'last_week' => 'Last week',
        'this_month' => 'This month',
        _ => '',
      };

  @override
  List<Object?> get props => [key, from, to, label];
}

/// One score: a percentage and the count behind it, when the reply has them.
class CrmPerfMetric extends Equatable {
  const CrmPerfMetric({this.pct, this.n});

  final double? pct;
  final int? n;

  static CrmPerfMetric? parse(Object? value) {
    if (value == null) return null;
    if (value is num || value is String) {
      return CrmPerfMetric(pct: perfDouble(value));
    }
    if (value is! Map) return null;
    return CrmPerfMetric(
      pct: perfDouble(value['pct'] ?? value['percent'] ?? value['value']),
      n: perfInt(value['n'] ?? value['count'] ?? value['total']),
    );
  }

  @override
  List<Object?> get props => [pct, n];
}

// ── my scores (#159) ────────────────────────────────────────────────────────

class CrmPerformanceMe extends Equatable {
  const CrmPerformanceMe({
    required this.installed,
    required this.onRoster,
    required this.hasScores,
    required this.period,
    required this.quiz,
    required this.oneOnOne,
    required this.calling,
    required this.combined,
    required this.partsUsed,
    required this.counts,
  });

  final bool installed;
  final bool onRoster;

  /// False when the reply carried `scores: null`: the card is hidden.
  final bool hasScores;
  final CrmPerfPeriod period;
  final CrmPerfMetric? quiz;
  final CrmPerfMetric? oneOnOne;
  final CrmPerfMetric? calling;
  final CrmPerfMetric? combined;

  /// How many parts the combined score used (the contract's integer). The
  /// older list shape is still read for a saved reply, but nothing shows it.
  final int? partsUsed;
  final Map<String, int> counts;

  /// The card is shown only for an installed module, a caller on the roster
  /// and a reply that has scores at all.
  bool get visible => installed && onRoster && hasScores;

  static CrmPerformanceMe parse(Object? value) {
    final map = perfMap(value);
    final scores = map['scores'];
    final scoreMap = perfMap(scores);
    final combinedRaw = scoreMap['combined'];
    final combinedMap = perfMap(combinedRaw);
    final rawCounts = perfMap(map['counts']);
    return CrmPerformanceMe(
      installed: perfBool(map['installed'], fallback: true),
      onRoster: perfBool(map['on_roster'], fallback: true),
      hasScores: scores is Map,
      period: CrmPerfPeriod.parse(map['period']),
      quiz: CrmPerfMetric.parse(scoreMap['quiz']),
      oneOnOne: CrmPerfMetric.parse(
          scoreMap['one_on_one'] ?? scoreMap['one_on_ones']),
      calling: CrmPerfMetric.parse(scoreMap['calling'] ?? scoreMap['calls']),
      combined: CrmPerfMetric.parse(combinedRaw),
      partsUsed: perfInt(combinedMap['parts_used'] ?? scoreMap['parts_used']) ??
          (perfList(combinedMap['parts_used']).isEmpty
              ? null
              : perfList(combinedMap['parts_used']).length),
      counts: {
        for (final entry in rawCounts.entries)
          if (perfInt(entry.value) case final count?) entry.key: count,
      },
    );
  }

  @override
  List<Object?> get props => [
        installed,
        onRoster,
        hasScores,
        period,
        quiz,
        oneOnOne,
        calling,
        combined,
        partsUsed,
        counts,
      ];
}

class CrmLeaderboardRow extends Equatable {
  const CrmLeaderboardRow({this.rank, required this.name, this.pct});

  final int? rank;
  final String name;
  final double? pct;

  static CrmLeaderboardRow? parse(Object? value) {
    if (value is! Map) return null;
    final name = perfString(value['name'] ?? value['caller_name']);
    if (name == null) return null;
    return CrmLeaderboardRow(
      rank: perfInt(value['rank']),
      name: name,
      pct: perfDouble(value['combined_pct'] ??
          value['pct'] ??
          value['percent'] ??
          value['combined']),
    );
  }

  @override
  List<Object?> get props => [rank, name, pct];
}

class CrmLeaderboardMe extends Equatable {
  const CrmLeaderboardMe({this.rank, this.pct});

  final int? rank;
  final double? pct;

  bool get ranked => rank != null;

  static CrmLeaderboardMe parse(Object? value) {
    final map = perfMap(value);
    return CrmLeaderboardMe(
      rank: perfInt(map['rank']),
      pct: perfDouble(map['pct'] ?? map['combined_pct'] ?? map['percent']),
    );
  }

  @override
  List<Object?> get props => [rank, pct];
}

class CrmPerformanceLeaderboard extends Equatable {
  const CrmPerformanceLeaderboard({
    required this.installed,
    required this.period,
    required this.rows,
    required this.me,
  });

  final bool installed;
  final CrmPerfPeriod period;

  /// The contract's `top`: up to three rows.
  final List<CrmLeaderboardRow> rows;

  /// The caller's own line; an empty one (rank null) when the reply says
  /// the caller is not on the roster.
  final CrmLeaderboardMe me;

  bool get visible => installed;

  static CrmPerformanceLeaderboard parse(Object? value) {
    final map = perfMap(value);
    final me = map['me'] ?? map['you'];
    return CrmPerformanceLeaderboard(
      installed: perfBool(map['installed'], fallback: true),
      period: CrmPerfPeriod.parse(map['period']),
      rows: [
        for (final row in perfList(
            map['top'] ?? map['rows'] ?? map['leaderboard'] ?? map['people']))
          if (CrmLeaderboardRow.parse(row) case final parsed?) parsed,
      ],
      me: me is Map ? CrmLeaderboardMe.parse(me) : const CrmLeaderboardMe(),
    );
  }

  @override
  List<Object?> get props => [installed, period, rows, me];
}

// ── my schedule (#159) ──────────────────────────────────────────────────────

class CrmWeeklySlot extends Equatable {
  const CrmWeeklySlot({
    this.weekdayNumber,
    this.weekday,
    this.time,
    this.minutes,
    this.mode,
  });

  /// ISO weekday, 1 = Monday, as the contract sends it.
  final int? weekdayNumber;

  /// The weekday's name ("Tuesday"). Kept as a string too, so a reader that
  /// still names `weekday` gets the name it can show.
  final String? weekday;

  /// `HH:mm`.
  final String? time;
  final int? minutes;
  final String? mode;

  String get weekdayName =>
      weekday ?? _weekdayName(weekdayNumber) ?? crmPerfUnset;

  static String? _weekdayName(int? number) => switch (number) {
        1 => 'Monday',
        2 => 'Tuesday',
        3 => 'Wednesday',
        4 => 'Thursday',
        5 => 'Friday',
        6 => 'Saturday',
        7 => 'Sunday',
        _ => null,
      };

  static CrmWeeklySlot? parse(Object? value) {
    if (value is! Map) return null;
    final raw = value['weekday'] ?? value['day'];
    final number = raw is String ? int.tryParse(raw) : perfInt(raw);
    final slot = CrmWeeklySlot(
      weekdayNumber: number,
      weekday: _weekdayName(number) ?? (raw is String ? raw : null),
      time: perfString(value['start_time'] ?? value['time'] ?? value['at']),
      minutes: perfInt(value['minutes'] ?? value['duration_minutes']),
      mode: perfString(value['mode']),
    );
    if (slot.weekdayNumber == null &&
        slot.weekday == null &&
        slot.time == null &&
        slot.minutes == null) {
      return null;
    }
    return slot;
  }

  @override
  List<Object?> get props => [weekdayNumber, weekday, time, minutes, mode];
}

const crmPerfUnset = '-';

String _shortDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}';
}

String _clock(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
}

class CrmNextOneOnOne extends Equatable {
  const CrmNextOneOnOne({
    this.id,
    this.at,
    this.minutes,
    this.mode,
    this.link,
  });

  final int? id;
  final DateTime? at;
  final int? minutes;
  final String? mode;
  final String? link;

  /// The date and clock as words, for a reader that still asks for them.
  String? get day => at == null ? null : _shortDate(at!);
  String? get time => at == null ? null : _clock(at!);

  static CrmNextOneOnOne? parse(Object? value) {
    if (value is! Map) return null;
    final next = CrmNextOneOnOne(
      id: perfInt(value['id']),
      at: perfDate(value['scheduled_at'] ??
          value['day'] ??
          value['date'] ??
          value['at']),
      minutes: perfInt(value['minutes'] ?? value['duration_minutes']),
      mode: perfString(value['mode']),
      link: perfString(
          value['meet_url'] ?? value['meeting_link'] ?? value['link']),
    );
    if (next.at == null && next.link == null && next.minutes == null) {
      return null;
    }
    return next;
  }

  @override
  List<Object?> get props => [id, at, minutes, mode, link];
}

class CrmTrainingSession extends Equatable {
  const CrmTrainingSession({
    this.id,
    required this.topic,
    this.at,
    this.minutes,
    this.mode,
    this.place,
    this.link,
    this.trainer,
    this.invited,
    this.present,
    this.status,
  });

  final int? id;
  final String topic;
  final DateTime? at;
  final int? minutes;
  final String? mode;
  final String? place;
  final String? link;
  final String? trainer;
  final int? invited;
  final int? present;
  final String? status;

  static CrmTrainingSession? parse(Object? value) {
    if (value is! Map) return null;
    final topic = perfString(value['topic'] ??
        value['topic_title'] ??
        value['title'] ??
        value['name']);
    final location = value['location'];
    final trainer = value['trainer'];
    final attendees = perfList(value['attendees']);
    final invited = perfInt(value['invited']) ??
        (attendees.isEmpty
            ? null
            : attendees
                .where(
                    (a) => a is Map && (a['status'] ?? 'invited') == 'invited')
                .length);
    final present = perfInt(value['present']) ??
        (attendees.isEmpty
            ? null
            : attendees
                .where((a) => a is Map && a['attendance'] == 'present')
                .length);
    return CrmTrainingSession(
      id: perfInt(value['id']),
      topic: topic ?? 'Training',
      at: perfDate(value['at'] ??
          value['starts_at'] ??
          value['when'] ??
          value['date'] ??
          value['scheduled_at']),
      minutes: perfInt(value['minutes'] ?? value['duration_minutes']),
      mode: perfString(value['mode']),
      place: perfString(value['place'] ??
          value['branch'] ??
          value['room'] ??
          value['location_name'] ??
          (location is Map ? location['name'] : location)),
      link: perfString(
          value['meet_url'] ?? value['link'] ?? value['meeting_link']),
      trainer: perfString(trainer is Map
          ? (trainer['name'] ?? trainer['full_name'])
          : (value['trainer_name'] ?? trainer)),
      invited: invited,
      present: present,
      status: perfString(value['status']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        topic,
        at,
        minutes,
        mode,
        place,
        link,
        trainer,
        invited,
        present,
        status,
      ];
}

class CrmMySchedule extends Equatable {
  const CrmMySchedule({
    required this.installed,
    required this.onRoster,
    required this.weeklySlot,
    required this.nextOneOnOne,
    required this.sessions,
  });

  final bool installed;
  final bool onRoster;
  final CrmWeeklySlot? weeklySlot;
  final CrmNextOneOnOne? nextOneOnOne;
  final List<CrmTrainingSession> sessions;

  static CrmMySchedule parse(Object? value) {
    final map = perfMap(value);
    final oneOnOne = perfMap(map['one_on_one']);
    return CrmMySchedule(
      installed: perfBool(map['installed'], fallback: true),
      onRoster: perfBool(map['on_roster'], fallback: true),
      weeklySlot: CrmWeeklySlot.parse(oneOnOne['slot'] ??
          map['weekly_slot'] ??
          map['slot'] ??
          map['weekly_one_on_one']),
      nextOneOnOne: CrmNextOneOnOne.parse(
          oneOnOne['next'] ?? map['next_one_on_one'] ?? map['next']),
      sessions: [
        for (final session in perfList(map['sessions']))
          if (CrmTrainingSession.parse(session) case final parsed?) parsed,
      ],
    );
  }

  @override
  List<Object?> get props =>
      [installed, onRoster, weeklySlot, nextOneOnOne, sessions];
}

// ── the sales lead's list (#163) ────────────────────────────────────────────

class CrmPerfTile extends Equatable {
  const CrmPerfTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  List<Object?> get props => [label, value];
}

class CrmPerfPersonCard extends Equatable {
  const CrmPerfPersonCard({
    required this.employeeId,
    required this.name,
    this.verdict,
    this.combinedPct,
    this.quizPct,
    this.oneOnOnePct,
    this.skillTestPct,
    this.callingPct,
    this.weakTopics = const [],
    this.nextOneOnOne,
    this.branch,
    this.topic,
  });

  final String employeeId;
  final String name;

  /// `pass`, `needs_training`, `pending`, or null when the reply has none.
  final String? verdict;
  final double? combinedPct;
  final double? quizPct;
  final double? oneOnOnePct;
  final double? skillTestPct;
  final double? callingPct;
  final List<String> weakTopics;
  final CrmNextOneOnOne? nextOneOnOne;
  final String? branch;
  final String? topic;

  static CrmPerfPersonCard? parse(Object? value) {
    if (value is! Map) return null;
    final id = perfString(value['employee_id'] ??
        value['employeeId'] ??
        value['user_id'] ??
        value['id']);
    final name = perfString(value['name'] ?? value['caller_name']);
    if (id == null || name == null) return null;
    final scores = perfMap(value['scores']);
    final parts = perfMap(value['parts']);
    final combined = value['combined'];
    final branch = value['branch'];
    final meetings = perfMap(value['meetings']);
    return CrmPerfPersonCard(
      employeeId: id,
      name: name,
      verdict: perfString(value['verdict'] ?? value['status']),
      combinedPct: perfDouble(combined is Map
          ? combined['pct']
          : (value['combined_pct'] ?? combined ?? scores['combined'])),
      quizPct: _partPct(parts['quiz']) ??
          perfDouble(value['quiz_pct'] ?? value['quiz'] ?? scores['quiz']),
      oneOnOnePct: _partPct(parts['one_on_one']) ??
          perfDouble(value['one_on_one_pct'] ??
              value['one_on_one'] ??
              scores['one_on_one']),
      skillTestPct: _partPct(parts['skill_test']) ??
          perfDouble(value['skill_test_pct'] ??
              value['skill_test'] ??
              scores['skill_test']),
      callingPct: _partPct(parts['calling']) ??
          perfDouble(
              value['calling_pct'] ?? value['calling'] ?? scores['calling']),
      weakTopics: [
        for (final topic in perfList(value['weak_topics'] ?? value['topics']))
          if (perfString(
                  topic is Map ? (topic['code'] ?? topic['title']) : topic)
              case final text?)
            text,
      ],
      nextOneOnOne: CrmNextOneOnOne.parse(value['next_one_on_one'] ??
          value['next'] ??
          (meetings['next_at'] == null
              ? null
              : {'scheduled_at': meetings['next_at']})),
      branch: perfString(branch is Map
          ? (branch['name'] ?? branch['id'])
          : (value['branch_name'] ?? branch)),
      topic: perfString(value['topic']),
    );
  }

  static double? _partPct(Object? part) {
    if (part is Map) return perfDouble(part['pct']);
    return null;
  }

  @override
  List<Object?> get props => [
        employeeId,
        name,
        verdict,
        combinedPct,
        quizPct,
        oneOnOnePct,
        skillTestPct,
        callingPct,
        weakTopics,
        nextOneOnOne,
        branch,
        topic,
      ];
}

class CrmPerformanceTeam extends Equatable {
  const CrmPerformanceTeam({
    required this.from,
    required this.to,
    required this.tiles,
    required this.people,
    required this.warnings,
    required this.branches,
    required this.topics,
  });

  final DateTime? from;
  final DateTime? to;
  final List<CrmPerfTile> tiles;
  final List<CrmPerfPersonCard> people;
  final List<String> warnings;
  final List<({String id, String name})> branches;
  final List<String> topics;

  bool get callingUnavailable =>
      warnings.any((warning) => warning.contains('calling_unavailable'));

  static CrmPerformanceTeam parse(Object? value) {
    final map = perfMap(value);
    final rawPeople = map['people'] ?? map['rows'] ?? map['callers'];
    final parsedPeople = [
      for (final person in perfList(rawPeople))
        if (CrmPerfPersonCard.parse(person) case final parsed?) parsed,
    ];
    return CrmPerformanceTeam(
      from: perfDate(map['from']),
      to: perfDate(map['to']),
      tiles: _tiles(map['tiles']),
      people: parsedPeople,
      warnings: [
        for (final warning in perfList(map['warnings']))
          if (perfString(warning is Map
                  ? (warning['code'] ?? warning['message'])
                  : warning)
              case final text?)
            text,
      ],
      branches: [
        for (final branch in perfList(map['branches']))
          if (branch is Map)
            if (perfString(branch['id'] ?? branch['branch_id']) case final id?)
              (id: id, name: perfString(branch['name']) ?? id)
            else if (perfString(branch) case final name?)
              (id: name, name: name),
      ],
      topics: [
        for (final topic in perfList(map['topics'] ??
            parsedPeople.expand((person) => person.weakTopics).toList()))
          if (perfString(
                  topic is Map ? (topic['title'] ?? topic['code']) : topic)
              case final text?)
            text,
      ],
    );
  }

  static List<CrmPerfTile> _tiles(Object? value) {
    if (value is Map) {
      return [
        for (final entry in value.entries)
          CrmPerfTile(
            label: _tileLabel(entry.key.toString()),
            value: _tileValue(entry.value),
          ),
      ];
    }
    return [
      for (final tile in perfList(value))
        if (tile is Map)
          if (perfString(tile['label'] ?? tile['key'] ?? tile['name'])
              case final label?)
            CrmPerfTile(
                label: _tileLabel(label), value: _tileValue(tile['value'])),
    ];
  }

  static String _tileLabel(String key) => switch (key) {
        'people' || 'callers' || 'count' => 'Callers',
        'avg_combined' || 'average_combined' => 'Average',
        'pass' || 'passing' => 'Passing',
        'needs_training' => 'Needs training',
        'pending' => 'Pending',
        _ => key.replaceAll('_', ' '),
      };

  static String _tileValue(Object? value) {
    final number = perfDouble(value);
    if (number != null && !number.isNaN) {
      return number == number.roundToDouble()
          ? number.round().toString()
          : number.toStringAsFixed(1);
    }
    return perfString(value) ?? '-';
  }

  @override
  List<Object?> get props =>
      [from, to, tiles, people, warnings, branches, topics];
}

// ── one person (#163) ───────────────────────────────────────────────────────

class CrmPerfWeekPoint extends Equatable {
  const CrmPerfWeekPoint({
    required this.week,
    this.quizPct,
    this.oneOnOnePct,
    this.callingPct,
    this.combinedPct,
  });

  final String week;
  final double? quizPct;
  final double? oneOnOnePct;
  final double? callingPct;
  final double? combinedPct;

  static CrmPerfWeekPoint? parse(Object? value) {
    if (value is! Map) return null;
    final week = perfString(value['week'] ??
        value['week_start'] ??
        value['label'] ??
        value['from']);
    if (week == null) return null;
    final scores = perfMap(value['scores']);
    final combined = value['combined'];
    return CrmPerfWeekPoint(
      week: week,
      quizPct: perfPct(value['quiz'] ?? value['quiz_pct'] ?? scores['quiz']),
      oneOnOnePct: perfPct(value['one_on_one'] ??
          value['one_on_one_pct'] ??
          scores['one_on_one']),
      callingPct: perfPct(
          value['calling'] ?? value['calling_pct'] ?? scores['calling']),
      combinedPct:
          perfPct(combined ?? value['combined_pct'] ?? scores['combined']),
    );
  }

  @override
  List<Object?> get props =>
      [week, quizPct, oneOnOnePct, callingPct, combinedPct];
}

class CrmPerfItemMark extends Equatable {
  const CrmPerfItemMark({
    required this.qNo,
    this.topic,
    this.level,
    this.score,
    this.skipped = false,
    this.remark,
  });

  final int qNo;
  final String? topic;
  final int? level;
  final double? score;
  final bool skipped;
  final String? remark;

  static CrmPerfItemMark? parse(Object? value) {
    if (value is! Map) return null;
    final qNo = perfInt(value['q_no'] ?? value['qNo'] ?? value['number']);
    if (qNo == null) return null;
    return CrmPerfItemMark(
      qNo: qNo,
      topic: perfString(value['topic'] ?? value['topic_code']),
      level: perfInt(value['level']),
      score: perfDouble(value['score']),
      skipped: perfBool(value['skipped']),
      remark: perfString(value['remark']),
    );
  }

  @override
  List<Object?> get props => [qNo, topic, level, score, skipped, remark];
}

class CrmPerfOneOnOneHistory extends Equatable {
  const CrmPerfOneOnOneHistory({
    this.kind,
    this.name,
    this.at,
    this.status,
    this.pct,
    this.conductedBy,
    this.marks = const [],
    this.remark,
  });

  /// `one_on_one` or `skill_test`, from the contract's PerfSitting.
  final String? kind;
  final String? name;
  final DateTime? at;
  final String? status;
  final double? pct;
  final String? conductedBy;
  final List<CrmPerfItemMark> marks;
  final String? remark;

  static CrmPerfOneOnOneHistory? parse(Object? value) {
    if (value is! Map) return null;
    final conductedBy = value['conducted_by'];
    return CrmPerfOneOnOneHistory(
      kind: perfString(value['kind']),
      name: perfString(value['name']),
      at: perfDate(value['scheduled_at'] ??
          value['held_at'] ??
          value['at'] ??
          value['date'] ??
          value['when']),
      status: perfString(value['status']),
      pct: perfDouble(value['pct']),
      conductedBy: perfString(conductedBy is Map
          ? conductedBy['name']
          : (value['trainer'] ?? conductedBy)),
      marks: [
        for (final item in perfList(value['items'] ?? value['marks']))
          if (CrmPerfItemMark.parse(item) case final parsed?) parsed,
      ],
      remark: perfString(value['remark'] ?? value['private_remark']),
    );
  }

  @override
  List<Object?> get props =>
      [kind, name, at, status, pct, conductedBy, marks, remark];
}

class CrmPerfSkillTest extends Equatable {
  const CrmPerfSkillTest({
    this.name,
    this.at,
    this.status,
    this.mode,
    this.pct,
  });

  final String? name;
  final DateTime? at;
  final String? status;
  final String? mode;
  final double? pct;

  static CrmPerfSkillTest? parse(Object? value) {
    if (value is! Map) return null;
    if (value.isEmpty) return null;
    return CrmPerfSkillTest(
      name: perfString(value['name'] ?? value['topic'] ?? value['title']),
      at: perfDate(value['scheduled_at'] ??
          value['held_at'] ??
          value['at'] ??
          value['date'] ??
          value['finished_at']),
      status: perfString(value['status']),
      mode: perfString(value['mode']),
      pct: perfDouble(value['pct'] ?? value['percent'] ?? value['score_pct']),
    );
  }

  @override
  List<Object?> get props => [name, at, status, mode, pct];
}

class CrmPerfTopicScore extends Equatable {
  const CrmPerfTopicScore({required this.topic, this.pct, this.n});

  final String topic;
  final double? pct;
  final int? n;

  static CrmPerfTopicScore? parse(Object? value) {
    if (value is! Map) return null;
    final topic = perfString(value['topic'] ?? value['title'] ?? value['code']);
    if (topic == null) return null;
    return CrmPerfTopicScore(
      topic: topic,
      pct: perfDouble(value['pct'] ?? value['percent'] ?? value['score_pct']),
      n: perfInt(value['n'] ?? value['count'] ?? value['asked']),
    );
  }

  @override
  List<Object?> get props => [topic, pct, n];
}

class CrmPerfCallingWeek extends Equatable {
  const CrmPerfCallingWeek({required this.week, this.calls, this.pct});

  final String week;
  final int? calls;
  final double? pct;

  static CrmPerfCallingWeek? parse(Object? value) {
    if (value is! Map) return null;
    final week = perfString(value['week'] ??
        value['week_start'] ??
        value['label'] ??
        value['from']);
    if (week == null) return null;
    return CrmPerfCallingWeek(
      week: week,
      calls: perfInt(value['calls'] ?? value['n']),
      pct: perfDouble(value['pct'] ??
          value['percent'] ??
          value['calling_pct'] ??
          value['score_pct']),
    );
  }

  @override
  List<Object?> get props => [week, calls, pct];
}

class CrmTrainingCell extends Equatable {
  const CrmTrainingCell({
    required this.code,
    this.title,
    this.level = 0,
    this.latestPct,
    this.latestN,
    this.needsTraining = false,
    this.targetLevel,
    this.targetDate,
    this.note,
    this.lastSession,
  });

  final String code;
  final String? title;
  final int level;
  final double? latestPct;
  final int? latestN;
  final bool needsTraining;
  final int? targetLevel;
  final DateTime? targetDate;
  final String? note;
  final DateTime? lastSession;

  static CrmTrainingCell parse(Object? value, {String? fallbackCode}) {
    final map = perfMap(value);
    return CrmTrainingCell(
      code: perfString(map['code'] ?? map['topic'] ?? map['topic_code']) ??
          fallbackCode ??
          '',
      title: perfString(map['title'] ?? map['topic_title']),
      level: perfInt(map['level']) ?? 0,
      latestPct: perfDouble(map['latest_pct'] ?? map['pct']),
      latestN: perfInt(map['latest_n'] ?? map['n']),
      needsTraining: perfBool(map['needs_training']),
      targetLevel: perfInt(map['target_level']),
      targetDate: perfDate(map['target_date']),
      note: perfString(map['note']),
      lastSession: perfDate(map['last_session_at'] ??
          (map['last_session'] is Map
              ? perfMap(map['last_session'])['starts_at']
              : map['last_session'])),
    );
  }

  @override
  List<Object?> get props => [
        code,
        title,
        level,
        latestPct,
        latestN,
        needsTraining,
        targetLevel,
        targetDate,
        note,
        lastSession,
      ];
}

class CrmPerfPersonDetail extends Equatable {
  const CrmPerfPersonDetail({
    required this.employeeId,
    required this.name,
    this.branch,
    this.passPercent,
    this.weekly = const [],
    this.oneOnOnes = const [],
    this.skillTests = const [],
    this.quizByTopic = const [],
    this.calling = const [],
    this.training = const [],
    this.sessions = const [],
  });

  final String employeeId;
  final String name;
  final String? branch;
  final double? passPercent;
  final List<CrmPerfWeekPoint> weekly;
  final List<CrmPerfOneOnOneHistory> oneOnOnes;
  final List<CrmPerfSkillTest> skillTests;
  final List<CrmPerfTopicScore> quizByTopic;
  final List<CrmPerfCallingWeek> calling;
  final List<CrmTrainingCell> training;
  final List<CrmTrainingSession> sessions;

  static CrmPerfPersonDetail parse(Object? value,
      {required String employeeId}) {
    final map = perfMap(value);
    final employee = perfMap(map['employee']);
    final branch = employee['branch'] ?? map['branch'];
    final sittings = [
      for (final sitting in perfList(map['sittings']))
        if (CrmPerfOneOnOneHistory.parse(sitting) case final parsed?) parsed,
    ];
    // The contract's `matrix` (one row a topic); the older reply nested the
    // cells under `training`.
    final matrix = map['matrix'];
    final training = map['training'];
    final rawCells = matrix ?? (training is Map ? training['cells'] : training);
    final fromSittings = sittings
        .where((s) =>
            s.kind == 'one_on_one' && (s.status == null || s.status == 'held'))
        .toList();
    final skillFromSittings = [
      for (final s in sittings)
        if (s.kind == 'skill_test')
          CrmPerfSkillTest(
            name: s.name,
            at: s.at,
            status: s.status,
            pct: s.pct,
          ),
    ];
    return CrmPerfPersonDetail(
      employeeId:
          perfString(employee['id'] ?? map['employee_id'] ?? map['id']) ??
              employeeId,
      name: perfString(employee['name'] ?? map['name'] ?? map['caller_name']) ??
          'Caller',
      branch: perfString(
          branch is Map ? branch['name'] : (branch ?? map['branch_name'])),
      passPercent: perfDouble(map['pass_percent'] ?? map['pass']),
      weekly: [
        for (final point
            in perfList(map['weeks'] ?? map['weekly'] ?? map['trend']))
          if (CrmPerfWeekPoint.parse(point) case final parsed?) parsed,
      ],
      oneOnOnes: fromSittings.isNotEmpty
          ? fromSittings
          : [
              for (final one
                  in perfList(map['one_on_ones'] ?? map['one_on_one_history']))
                if (CrmPerfOneOnOneHistory.parse(one) case final parsed?)
                  parsed,
            ],
      skillTests: skillFromSittings.isNotEmpty
          ? skillFromSittings
          : [
              for (final test in perfList(map['skill_tests'] ?? map['tests']))
                if (CrmPerfSkillTest.parse(test) case final parsed?) parsed,
            ],
      quizByTopic: [
        for (final topic
            in perfList(map['quiz_topics'] ?? map['quiz_by_topic']))
          if (CrmPerfTopicScore.parse(topic) case final parsed?) parsed,
      ],
      calling: [
        for (final week in perfList(map['calling_weeks'] ?? map['calling']))
          if (week is String && perfString(week) != null)
            CrmPerfCallingWeek(week: perfString(week)!)
          else if (CrmPerfCallingWeek.parse(week) case final parsed?)
            parsed,
      ],
      training: [
        for (final cell in perfList(rawCells)) CrmTrainingCell.parse(cell),
      ],
      sessions: [
        for (final session
            in perfList(map['sessions'] ?? map['training_sessions']))
          if (CrmTrainingSession.parse(session) case final parsed?) parsed,
      ],
    );
  }

  @override
  List<Object?> get props => [
        employeeId,
        name,
        branch,
        passPercent,
        weekly,
        oneOnOnes,
        skillTests,
        quizByTopic,
        calling,
        training,
        sessions,
      ];
}

/// `GET /crm/performance/settings`: the viewer's topic and branch lists, for
/// the Performance filters. The setting values themselves stay on the web.
class CrmPerfSettings extends Equatable {
  const CrmPerfSettings({this.topics = const [], this.branches = const []});

  final List<CrmPerfSettingTopic> topics;
  final List<({String id, String name})> branches;

  static CrmPerfSettings parse(Object? value) {
    final map = perfMap(value);
    return CrmPerfSettings(
      topics: [
        for (final topic in perfList(map['topics']))
          if (CrmPerfSettingTopic.parse(topic) case final parsed?) parsed,
      ],
      branches: [
        for (final branch in perfList(map['branches']))
          if (branch is Map)
            if (perfString(branch['id']) case final id?)
              (id: id, name: perfString(branch['name']) ?? id)
            else if (perfString(branch) case final name?)
              (id: name, name: name),
      ],
    );
  }

  @override
  List<Object?> get props => [topics, branches];
}

class CrmPerfSettingTopic extends Equatable {
  const CrmPerfSettingTopic({required this.code, this.title});

  final String code;
  final String? title;

  static CrmPerfSettingTopic? parse(Object? value) {
    if (value is! Map) return null;
    final code = perfString(value['code'] ?? value['topic']);
    if (code == null) return null;
    return CrmPerfSettingTopic(code: code, title: perfString(value['title']));
  }

  @override
  List<Object?> get props => [code, title];
}

// ── one-on-ones (#162) ──────────────────────────────────────────────────────

class CrmOneOnOneRow extends Equatable {
  const CrmOneOnOneRow({
    required this.id,
    this.at,
    required this.callerName,
    required this.status,
    this.minutes,
    this.mode,
    this.overdue = false,
    this.pct,
    this.scored = false,
    this.conductedBy,
    this.changesCount = 0,
  });

  final int id;
  final DateTime? at;
  final String callerName;
  final String status;
  final int? minutes;
  final String? mode;
  final bool overdue;
  final double? pct;
  final bool scored;
  final String? conductedBy;
  final int changesCount;

  bool get canStart => status == 'scheduled' || status == 'not_started';
  bool get canContinue => status == 'in_progress' || status == 'started';
  bool get canClose => canStart || canContinue;

  static CrmOneOnOneRow? parse(Object? value) {
    if (value is! Map) return null;
    final id = perfInt(value['id'] ?? value['one_on_one_id']);
    if (id == null) return null;
    return CrmOneOnOneRow(
      id: id,
      at: perfDate(value['at'] ??
          value['time'] ??
          value['scheduled_at'] ??
          value['when']),
      callerName: perfString(value['caller_name'] ?? value['name']) ?? 'Caller',
      status: perfString(value['status']) ?? 'scheduled',
      minutes: perfInt(value['minutes'] ?? value['duration_minutes']),
      mode: perfString(value['mode']),
      overdue: perfBool(value['overdue']),
      pct: perfDouble(value['pct'] ?? value['percent']),
      scored: perfBool(value['scored']),
      conductedBy: perfString((value['conducted_by'] is Map)
          ? perfMap(value['conducted_by'])['name']
          : value['conducted_by']),
      changesCount: perfInt(value['changes_count']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [
        id,
        at,
        callerName,
        status,
        minutes,
        mode,
        overdue,
        pct,
        scored,
        conductedBy,
        changesCount,
      ];
}

class CrmOneOnOneWeek extends Equatable {
  const CrmOneOnOneWeek({
    this.weekStart,
    this.made = 0,
    this.rows = const [],
    this.slotsWithoutMeeting = 0,
  });

  final DateTime? weekStart;
  final int made;
  final List<CrmOneOnOneRow> rows;
  final int slotsWithoutMeeting;

  static CrmOneOnOneWeek parse(Object? value) {
    final map = perfMap(value);
    final slots = map['slots_without_meeting'];
    return CrmOneOnOneWeek(
      weekStart: perfDate(map['week'] ?? map['week_start'] ?? map['from']),
      made: perfInt(map['made']) ?? 0,
      rows: [
        for (final row in perfList(map['rows'] ?? map['meetings']))
          if (CrmOneOnOneRow.parse(row) case final parsed?) parsed,
      ],
      slotsWithoutMeeting: slots is List ? slots.length : (perfInt(slots) ?? 0),
    );
  }

  @override
  List<Object?> get props => [weekStart, made, rows, slotsWithoutMeeting];
}

class CrmEvalItem extends Equatable {
  const CrmEvalItem({
    required this.qNo,
    this.level,
    this.topic,
    required this.question,
    this.expected,
    this.score,
    this.skipped = false,
    this.remark,
  });

  final int qNo;
  final int? level;
  final String? topic;
  final String question;
  final String? expected;
  final double? score;
  final bool skipped;
  final String? remark;

  bool get marked => skipped || score != null;

  static CrmEvalItem? parse(Object? value) {
    if (value is! Map) return null;
    final qNo = perfInt(value['q_no'] ?? value['qNo'] ?? value['number']);
    if (qNo == null) return null;
    return CrmEvalItem(
      qNo: qNo,
      level: perfInt(value['level']),
      topic: perfString(value['topic'] ?? value['topic_code']),
      question: perfString(value['question'] ?? value['text']) ?? '',
      expected: perfString(value['expected'] ?? value['expected_answer']),
      score: perfDouble(value['score']),
      skipped: perfBool(value['skipped']),
      remark: perfString(value['remark']),
    );
  }

  @override
  List<Object?> get props =>
      [qNo, level, topic, question, expected, score, skipped, remark];
}

class CrmOneOnOneDetail extends Equatable {
  const CrmOneOnOneDetail({
    required this.id,
    required this.callerName,
    required this.status,
    this.pct,
    this.viewer = true,
    this.items = const [],
  });

  final int id;
  final String callerName;
  final String status;

  /// The live percent. Only a performance viewer ever sees it.
  final double? pct;
  final bool viewer;
  final List<CrmEvalItem> items;

  static CrmOneOnOneDetail parse(Object? value, {int? id}) {
    final map = perfMap(value);
    return CrmOneOnOneDetail(
      id: perfInt(map['id']) ?? id ?? 0,
      callerName: perfString(map['caller_name'] ?? map['name']) ?? 'Caller',
      status: perfString(map['status']) ?? 'in_progress',
      pct: perfDouble(map['pct'] ?? map['percent']),
      viewer: perfBool(map['viewer'], fallback: true),
      items: [
        for (final item in perfList(map['items'] ?? map['questions']))
          if (CrmEvalItem.parse(item) case final parsed?) parsed,
      ],
    );
  }

  @override
  List<Object?> get props => [id, callerName, status, pct, viewer, items];
}

// ── skill tests (#164) ──────────────────────────────────────────────────────

class CrmPerfRosterPerson extends Equatable {
  const CrmPerfRosterPerson({
    required this.employeeId,
    required this.name,
    this.branch,
    this.hasLogin = false,
  });

  final String employeeId;
  final String name;
  final String? branch;
  final bool hasLogin;

  static CrmPerfRosterPerson? parse(Object? value) {
    if (value is! Map) return null;
    final id = perfString(value['employee_id'] ??
        value['employeeId'] ??
        value['user_id'] ??
        value['id']);
    final name = perfString(value['name'] ?? value['caller_name']);
    if (id == null || name == null) return null;
    final branch = value['branch'];
    return CrmPerfRosterPerson(
      employeeId: id,
      name: name,
      branch: perfString(branch is Map
          ? (branch['name'] ?? branch['id'])
          : (value['branch_name'] ?? branch)),
      hasLogin: perfBool(value['has_login']),
    );
  }

  @override
  List<Object?> get props => [employeeId, name, branch, hasLogin];
}

class CrmSkillTestSummary extends Equatable {
  const CrmSkillTestSummary({
    required this.id,
    this.name,
    required this.status,
    this.mode,
    this.startedAt,
    this.finishedAt,
  });

  final int id;
  final String? name;
  final String status;
  final String? mode;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  static CrmSkillTestSummary? parse(Object? value) {
    if (value is! Map) return null;
    final id = perfInt(value['id'] ?? value['skill_test_id']);
    if (id == null) return null;
    return CrmSkillTestSummary(
      id: id,
      name: perfString(value['name'] ?? value['caller_name']),
      status: perfString(value['status']) ?? 'open',
      mode: perfString(value['mode']),
      startedAt: perfDate(value['started_at'] ?? value['scheduled_at']),
      finishedAt: perfDate(value['finished_at'] ?? value['held_at']),
    );
  }

  @override
  List<Object?> get props => [id, name, status, mode, startedAt, finishedAt];
}

class CrmSkillTestDetail extends Equatable {
  const CrmSkillTestDetail({
    required this.id,
    this.name,
    required this.status,
    this.mode,
    this.items = const [],
  });

  final int id;
  final String? name;
  final String status;
  final String? mode;
  final List<CrmEvalItem> items;

  static CrmSkillTestDetail parse(Object? value, {int? id}) {
    final map = perfMap(value);
    return CrmSkillTestDetail(
      id: perfInt(map['id']) ?? id ?? 0,
      name: perfString(map['name'] ?? map['caller_name']),
      status: perfString(map['status']) ?? 'open',
      mode: perfString(map['mode']),
      items: [
        for (final item in perfList(map['items'] ?? map['questions']))
          if (CrmEvalItem.parse(item) case final parsed?) parsed,
      ],
    );
  }

  @override
  List<Object?> get props => [id, name, status, mode, items];
}

// ── training (#164) ─────────────────────────────────────────────────────────

class CrmTrainingTopic extends Equatable {
  const CrmTrainingTopic({required this.code, this.title});

  final String code;
  final String? title;

  static CrmTrainingTopic? parse(Object? value) {
    if (value is! Map) return null;
    final code =
        perfString(value['code'] ?? value['topic'] ?? value['code_name']);
    if (code == null) return null;
    return CrmTrainingTopic(code: code, title: perfString(value['title']));
  }

  @override
  List<Object?> get props => [code, title];
}

class CrmTrainingMatrixPerson extends Equatable {
  const CrmTrainingMatrixPerson({
    required this.employeeId,
    required this.name,
    this.branch,
    this.cells = const [],
  });

  final String employeeId;
  final String name;
  final String? branch;
  final List<CrmTrainingCell> cells;

  CrmTrainingCell? cell(String code) {
    for (final cell in cells) {
      if (cell.code == code) return cell;
    }
    return null;
  }

  static CrmTrainingMatrixPerson? parse(Object? value) {
    if (value is! Map) return null;
    final id = perfString(value['employee_id'] ??
        value['employeeId'] ??
        value['user_id'] ??
        value['id']);
    final name = perfString(value['name'] ?? value['caller_name']);
    if (id == null || name == null) return null;
    final rawCells = value['cells'];
    final cells = <CrmTrainingCell>[];
    if (rawCells is Map) {
      for (final entry in rawCells.entries) {
        cells.add(CrmTrainingCell.parse(entry.value,
            fallbackCode: entry.key.toString()));
      }
    } else {
      for (final cell in perfList(rawCells)) {
        cells.add(CrmTrainingCell.parse(cell));
      }
    }
    return CrmTrainingMatrixPerson(
      employeeId: id,
      name: name,
      branch: perfString(value['branch'] ?? value['branch_name']),
      cells: cells,
    );
  }

  @override
  List<Object?> get props => [employeeId, name, branch, cells];
}

class CrmTrainingMatrix extends Equatable {
  const CrmTrainingMatrix({
    this.passPercent,
    this.topics = const [],
    this.people = const [],
    this.branches = const [],
  });

  final double? passPercent;
  final List<CrmTrainingTopic> topics;
  final List<CrmTrainingMatrixPerson> people;
  final List<({String id, String name})> branches;

  static CrmTrainingMatrix parse(Object? value) {
    final map = perfMap(value);
    final people = [
      for (final person
          in perfList(map['people'] ?? map['rows'] ?? map['callers']))
        if (CrmTrainingMatrixPerson.parse(person) case final parsed?) parsed,
    ];
    final topics = [
      for (final topic in perfList(map['topics'] ?? map['columns']))
        if (CrmTrainingTopic.parse(topic) case final parsed?) parsed,
    ];
    if (topics.isEmpty) {
      final codes = <String>{};
      for (final person in people) {
        for (final cell in person.cells) {
          if (cell.code.isNotEmpty) codes.add(cell.code);
        }
      }
      topics.addAll([
        for (final code in codes) CrmTrainingTopic(code: code),
      ]);
    }
    return CrmTrainingMatrix(
      passPercent: perfDouble(map['pass_percent'] ?? map['pass']),
      topics: topics,
      people: people,
      branches: [
        for (final branch in perfList(map['branches']))
          if (branch is Map)
            if (perfString(branch['id'] ?? branch['branch_id']) case final id?)
              (id: id, name: perfString(branch['name']) ?? id)
            else if (perfString(branch) case final name?)
              (id: name, name: name),
      ],
    );
  }

  @override
  List<Object?> get props => [passPercent, topics, people, branches];
}
