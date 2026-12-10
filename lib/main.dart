import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const DaybookApp());

const _paper = Color(0xFFFAF6EF);
const _sepia = Color(0xFF8B5E3C);
const _ink = Color(0xFF2B2118);
const _serif = 'serif';

class DaybookApp extends StatelessWidget {
  const DaybookApp({super.key, this.skipSplash = false});
  final bool skipSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daybook',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _sepia, surface: _paper),
        scaffoldBackgroundColor: _paper,
        appBarTheme:
            const AppBarTheme(backgroundColor: _paper, foregroundColor: _ink),
      ),
      home: skipSplash ? const JournalScreen() : const SplashScreen(),
    );
  }
}

// ---------------------------------------------------------------- Splash

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, a, _) =>
            FadeTransition(opacity: a, child: const JournalScreen()),
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      backgroundColor: _ink,
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1400),
          curve: Curves.easeOut,
          builder: (_, v, child) => Opacity(opacity: v, child: child),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 92,
              height: 112,
              decoration: BoxDecoration(
                color: _sepia,
                borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(6), right: Radius.circular(16)),
                border: const Border(
                    left: BorderSide(color: Color(0xFF5C3B22), width: 10)),
                boxShadow: const [
                  BoxShadow(color: Colors.black54, blurRadius: 20)
                ],
              ),
              child: const Icon(Icons.auto_stories_rounded,
                  color: _paper, size: 46),
            ),
            const SizedBox(height: 26),
            const Text('Daybook',
                style: TextStyle(
                    fontFamily: _serif,
                    color: _paper,
                    fontSize: 40,
                    fontStyle: FontStyle.italic)),
            const SizedBox(height: 6),
            Text(longDate(now),
                style: const TextStyle(color: Colors.white54)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Model

const moods = ['😄', '🙂', '😐', '😔', '😡'];
const moodNames = ['Great', 'Good', 'Okay', 'Low', 'Rough'];

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December'
];
const _dayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];

String longDate(DateTime d) =>
    '${_dayNames[d.weekday - 1]}, ${d.day} ${_monthNames[d.month - 1]} ${d.year}';
String monthLabel(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

class Entry {
  Entry({
    required this.id,
    required this.date,
    this.title = '',
    this.body = '',
    this.mood = 1,
  });
  final String id;
  DateTime date;
  String title;
  String body;
  int mood;

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'title': title,
        'body': body,
        'mood': mood,
      };
  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as String,
        date: DateTime.parse(j['date'] as String),
        title: j['title'] as String,
        body: j['body'] as String,
        mood: j['mood'] as int,
      );
}

class Store {
  static const _k = 'daybook.entries.v1';
  static Future<List<Entry>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_k);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Entry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> save(List<Entry> e) async =>
      (await SharedPreferences.getInstance())
          .setString(_k, jsonEncode(e.map((x) => x.toJson()).toList()));
}

int writingStreak(List<Entry> entries) {
  final days =
      entries.map((e) => DateTime(e.date.year, e.date.month, e.date.day)).toSet();
  final n = DateTime.now();
  var d = DateTime(n.year, n.month, n.day);
  if (!days.contains(d)) d = DateTime(d.year, d.month, d.day - 1);
  var s = 0;
  while (days.contains(d)) {
    s++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return s;
}

// ---------------------------------------------------------------- Journal

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});
  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  List<Entry> _entries = [];
  bool _loading = true;
  String _query = '';
  DateTime? _month; // null = all months
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    Store.load().then((e) {
      if (!mounted) return;
      setState(() {
        _entries = e;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<DateTime> get _months {
    final set = _entries
        .map((e) => DateTime(e.date.year, e.date.month))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));
    return set;
  }

  List<Entry> get _visible {
    final q = _query.toLowerCase();
    return _entries.where((e) {
      if (_month != null &&
          (e.date.year != _month!.year || e.date.month != _month!.month)) {
        return false;
      }
      return q.isEmpty ||
          e.title.toLowerCase().contains(q) ||
          e.body.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> _write([Entry? e]) async {
    final result = await Navigator.of(context).push<EntryResult>(
        MaterialPageRoute(builder: (_) => EntryEditor(entry: e)));
    if (result == null) return;
    setState(() {
      _entries.removeWhere((x) => x.id == result.entry.id);
      if (!result.deleted) _entries.add(result.entry);
    });
    Store.save(_entries);
    if (result.deleted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: const Text('Entry deleted'),
        action: SnackBarAction(
            label: 'UNDO',
            onPressed: () {
              setState(() => _entries.add(result.entry));
              Store.save(_entries);
            }),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    // Group by month for section headers.
    final groups = <String, List<Entry>>{};
    for (final e in visible) {
      groups.putIfAbsent(monthLabel(e.date), () => []).add(e);
    }
    final streak = writingStreak(_entries);

    return Scaffold(
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(longDate(DateTime.now()).toUpperCase(),
                            style: const TextStyle(
                                color: _sepia,
                                fontSize: 12,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        const Text('Daybook',
                            style: TextStyle(
                                fontFamily: _serif,
                                fontSize: 36,
                                fontStyle: FontStyle.italic,
                                color: _ink)),
                        const SizedBox(height: 14),
                        Row(children: [
                          _StatBox(
                              icon: Icons.menu_book_rounded,
                              value: '${_entries.length}',
                              label: 'entries'),
                          const SizedBox(width: 10),
                          _StatBox(
                              icon: Icons.local_fire_department_rounded,
                              value: '$streak',
                              label: 'day streak'),
                        ]),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _search,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: 'Search your memories',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(Icons.close),
                                    onPressed: () => setState(() {
                                      _search.clear();
                                      _query = '';
                                    }),
                                  ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none),
                          ),
                        ),
                        if (_months.length > 1) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 40,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: const Text('All'),
                                    selected: _month == null,
                                    onSelected: (_) =>
                                        setState(() => _month = null),
                                  ),
                                ),
                                ..._months.map((m) => Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text(monthLabel(m)),
                                        selected: _month == m,
                                        onSelected: (_) =>
                                            setState(() => _month = m),
                                      ),
                                    )),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(searching: _query.isNotEmpty),
                  )
                else
                  for (final g in groups.entries) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                        child: Text(g.key,
                            style: const TextStyle(
                                fontFamily: _serif,
                                fontSize: 20,
                                color: _sepia,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                    SliverList.builder(
                      itemCount: g.value.length,
                      itemBuilder: (_, i) => _EntryCard(
                          entry: g.value[i], onTap: () => _write(g.value[i])),
                    ),
                  ],
                const SliverToBoxAdapter(child: SizedBox(height: 96)),
              ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _sepia,
        foregroundColor: _paper,
        onPressed: () => _write(),
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Write today'),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox(
      {required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value, label;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _sepia.withValues(alpha: 0.12)),
        ),
        child: Row(children: [
          Icon(icon, color: _sepia),
          const SizedBox(width: 10),
          Text(value,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: _ink.withValues(alpha: 0.6))),
          ),
        ]),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, required this.onTap});
  final Entry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                    color: _sepia.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12)),
                child: Column(children: [
                  Text('${e.date.day}',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _sepia)),
                  Text(_dayNames[e.date.weekday - 1].substring(0, 3),
                      style: const TextStyle(fontSize: 11, color: _sepia)),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          e.title.isEmpty ? 'Untitled entry' : e.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontFamily: _serif,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: _ink),
                        ),
                      ),
                      Text(moods[e.mood], style: const TextStyle(fontSize: 20)),
                    ]),
                    const SizedBox(height: 4),
                    Text(e.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: _ink.withValues(alpha: 0.7), height: 1.4)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.searching});
  final bool searching;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(searching ? Icons.search_off_rounded : Icons.history_edu_rounded,
            size: 72, color: _sepia.withValues(alpha: 0.35)),
        const SizedBox(height: 14),
        Text(searching ? 'No entries found' : 'Your first page awaits',
            style: const TextStyle(
                fontFamily: _serif,
                fontSize: 22,
                fontStyle: FontStyle.italic,
                color: _ink)),
        const SizedBox(height: 6),
        Text(
          searching
              ? 'Try another word or month.'
              : 'How was your day? Tap "Write today" to begin.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _ink.withValues(alpha: 0.6)),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Editor

class EntryResult {
  EntryResult(this.entry, {this.deleted = false});
  final Entry entry;
  final bool deleted;
}

class EntryEditor extends StatefulWidget {
  const EntryEditor({super.key, this.entry});
  final Entry? entry;
  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  late final _title = TextEditingController(text: widget.entry?.title ?? '');
  late final _body = TextEditingController(text: widget.entry?.body ?? '');
  late DateTime _date = widget.entry?.date ?? DateTime.now();
  late int _mood = widget.entry?.mood ?? 1;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Entry _build() => Entry(
        id: widget.entry?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        date: _date,
        title: _title.text.trim(),
        body: _body.text.trim(),
        mood: _mood,
      );

  void _save() {
    if (_body.text.trim().isEmpty) {
      setState(() => _error = 'Write a few words first');
      return;
    }
    Navigator.pop(context, EntryResult(_build()));
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text('You can undo right after deleting.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.pop(context, EntryResult(widget.entry!, deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry == null ? 'New entry' : 'Edit entry',
            style: const TextStyle(fontFamily: _serif)),
        actions: [
          if (widget.entry != null)
            IconButton(
                tooltip: 'Delete entry',
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline)),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (d != null) {
                setState(() => _date = DateTime(
                    d.year, d.month, d.day, _date.hour, _date.minute));
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                const Icon(Icons.event_rounded, color: _sepia, size: 20),
                const SizedBox(width: 8),
                Text(longDate(_date),
                    style: const TextStyle(
                        color: _sepia, fontWeight: FontWeight.w700)),
                const Icon(Icons.arrow_drop_down, color: _sepia),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          const Text('How are you feeling?',
              style: TextStyle(fontWeight: FontWeight.w600, color: _ink)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(moods.length, (i) {
              final sel = i == _mood;
              return Semantics(
                button: true,
                selected: sel,
                label: moodNames[i],
                child: GestureDetector(
                  onTap: () => setState(() => _mood = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: sel ? _sepia.withValues(alpha: 0.15) : null,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: sel ? _sepia : Colors.transparent),
                    ),
                    child: Column(children: [
                      AnimatedScale(
                        scale: sel ? 1.2 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: Text(moods[i],
                            style: const TextStyle(fontSize: 28)),
                      ),
                      Text(moodNames[i],
                          style: TextStyle(
                              fontSize: 11,
                              color: sel ? _sepia : Colors.black45)),
                    ]),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('entryTitle'),
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(
                fontFamily: _serif,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: _ink),
            decoration: const InputDecoration(
                hintText: 'Give today a title', border: InputBorder.none),
          ),
          TextField(
            key: const Key('entryBody'),
            controller: _body,
            autofocus: widget.entry == null,
            maxLines: null,
            minLines: 14,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(
                fontFamily: _serif, fontSize: 17, height: 1.6, color: _ink),
            decoration: InputDecoration(
              hintText: 'Dear diary…',
              errorText: _error,
              border: InputBorder.none,
            ),
          ),
        ],
      ),
    );
  }
}
