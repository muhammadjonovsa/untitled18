// NeonHelper — bir faylda Flutter ilovasi
// Bu ilova quyidagilarni o'z ichiga oladi:
// - ToDo ro'yxati (qo'shish/ozgartirish/o'chirish)
// - Kundalik odatlarni kuzatish (habit tracker) va streaklar
// - Pomodoro timer (25/5 sikllar bilan)
// - Qisqa yozuvlar / Notalar
// - Suv ichish tracker
// Maqsad: hamma uchun foydali oddiy productivity + wellness ilova.
// Ishlatish: pubspec.yaml fayliga "shared_preferences: ^2.0.15" qo'shing.

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(NeonHelperApp(prefs: prefs));
}

class NeonHelperApp extends StatelessWidget {
  final SharedPreferences prefs;
  const NeonHelperApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NeonHelper',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        colorScheme: ColorScheme.dark(),
        scaffoldBackgroundColor: Colors.black,
        textTheme: TextTheme(
          bodyLarge: TextStyle(color: Colors.white.withOpacity(0.95)),
          bodyMedium: TextStyle(color: Colors.white70),
        ),
      ),
      home: HomePage(prefs: prefs),
    );
  }
}

// ---------- Helpers: Models ----------

class TodoItem {
  String id;
  String title;
  String note;
  bool done;

  TodoItem({
    required this.id,
    required this.title,
    this.note = '',
    this.done = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'note': note,
    'done': done,
  };

  factory TodoItem.fromJson(Map<String, dynamic> j) => TodoItem(
    id: j['id'],
    title: j['title'],
    note: j['note'] ?? '',
    done: j['done'] ?? false,
  );
}

class Habit {
  String id;
  String name;
  int streak; // current consecutive days
  List<String> completedDates; // yyyy-MM-dd strings

  Habit({required this.id, required this.name, this.streak = 0, List<String>? completedDates})
      : completedDates = completedDates ?? [];

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'streak': streak,
    'completedDates': completedDates,
  };

  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
    id: j['id'],
    name: j['name'],
    streak: j['streak'] ?? 0,
    completedDates: List<String>.from(j['completedDates'] ?? []),
  );
}

class NoteItem {
  String id;
  String title;
  String content;
  String createdAt;

  NoteItem({required this.id, required this.title, this.content = '', String? createdAt})
      : createdAt = createdAt ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'createdAt': createdAt,
  };

  factory NoteItem.fromJson(Map<String, dynamic> j) => NoteItem(
    id: j['id'],
    title: j['title'],
    content: j['content'] ?? '',
    createdAt: j['createdAt'],
  );
}

// ---------- Home Page ----------

class HomePage extends StatefulWidget {
  final SharedPreferences prefs;
  const HomePage({super.key, required this.prefs});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late List<TodoItem> todos;
  late List<Habit> habits;
  late List<NoteItem> notes;
  int waterGlasses = 0; // cups of water

  // Pomodoro state
  bool pomRunning = false;
  bool pomWork = true; // work or break
  Duration pomRemaining = Duration.zero;
  Timer? pomTimer;
  int workMinutes = 25;
  int breakMinutes = 5;

  @override
  void initState() {
    super.initState();
    todos = [];
    habits = [];
    notes = [];
    _loadAll();
  }

  void _loadAll() {
    // Load todos
    final todoJson = widget.prefs.getString('todos');
    if (todoJson != null) {
      final list = jsonDecode(todoJson) as List<dynamic>;
      todos = list.map((e) => TodoItem.fromJson(Map<String, dynamic>.from(e))).toList();
    }

    final habitsJson = widget.prefs.getString('habits');
    if (habitsJson != null) {
      final list = jsonDecode(habitsJson) as List<dynamic>;
      habits = list.map((e) => Habit.fromJson(Map<String, dynamic>.from(e))).toList();
    }

    final notesJson = widget.prefs.getString('notes');
    if (notesJson != null) {
      final list = jsonDecode(notesJson) as List<dynamic>;
      notes = list.map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e))).toList();
    }

    waterGlasses = widget.prefs.getInt('water') ?? 0;

    // Pomodoro remaining default
    final pomRem = widget.prefs.getInt('pomRemaining') ?? (workMinutes * 60);
    pomRemaining = Duration(seconds: pomRem);

    setState(() {});
  }

  void _saveTodos() => widget.prefs.setString('todos', jsonEncode(todos.map((e) => e.toJson()).toList()));
  void _saveHabits() => widget.prefs.setString('habits', jsonEncode(habits.map((e) => e.toJson()).toList()));
  void _saveNotes() => widget.prefs.setString('notes', jsonEncode(notes.map((e) => e.toJson()).toList()));
  void _saveWater() => widget.prefs.setInt('water', waterGlasses);
  void _savePom() => widget.prefs.setInt('pomRemaining', pomRemaining.inSeconds);

  // ---------- TODOs ----------
  void _addTodo(String title, {String note = ''}) {
    final t = TodoItem(id: DateTime.now().microsecondsSinceEpoch.toString(), title: title, note: note);
    todos.insert(0, t);
    _saveTodos();
    setState(() {});
  }

  void _toggleTodo(TodoItem item) {
    item.done = !item.done;
    _saveTodos();
    setState(() {});
  }

  void _removeTodo(TodoItem item) {
    todos.removeWhere((e) => e.id == item.id);
    _saveTodos();
    setState(() {});
  }

  // ---------- Habits ----------
  void _addHabit(String name) {
    final h = Habit(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name);
    habits.add(h);
    _saveHabits();
    setState(() {});
  }

  void _toggleHabitToday(Habit habit) {
    final today = DateTime.now();
    final key = _formatDate(today);
    if (habit.completedDates.contains(key)) {
      habit.completedDates.remove(key);
    } else {
      habit.completedDates.add(key);
    }
    habit.streak = _calculateStreak(habit.completedDates);
    _saveHabits();
    setState(() {});
  }

  int _calculateStreak(List<String> dates) {
    if (dates.isEmpty) return 0;
    // Convert to DateTime list
    final parsed = dates.map((e) => DateTime.parse(e)).toList()..sort((a, b) => b.compareTo(a));
    int streak = 0;
    DateTime day = DateTime.now();
    for (int i = 0; i < parsed.length; i++) {
      final d = parsed[i];
      final diff = _daysBetween(DateTime(day.year, day.month, day.day), DateTime(d.year, d.month, d.day));
      if (diff == 0) {
        streak++;
        day = day.subtract(Duration(days: 1));
      } else if (diff == 1) {
        // continue counting
        streak++;
        day = day.subtract(Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  int _daysBetween(DateTime a, DateTime b) {
    return a.difference(b).inDays.abs();
  }

  String _formatDate(DateTime d) => DateTime(d.year, d.month, d.day).toIso8601String();

  // ---------- Notes ----------
  void _addNote(String title, String content) {
    final n = NoteItem(id: DateTime.now().microsecondsSinceEpoch.toString(), title: title, content: content);
    notes.insert(0, n);
    _saveNotes();
    setState(() {});
  }

  void _updateNote(NoteItem note, String title, String content) {
    note.title = title;
    note.content = content;
    _saveNotes();
    setState(() {});
  }

  void _removeNote(NoteItem note) {
    notes.removeWhere((n) => n.id == note.id);
    _saveNotes();
    setState(() {});
  }

  // ---------- Water ----------
  void _drinkWater() {
    waterGlasses++;
    _saveWater();
    setState(() {});
  }

  void _resetWater() {
    waterGlasses = 0;
    _saveWater();
    setState(() {});
  }

  // ---------- Pomodoro ----------
  void _startPomodoro() {
    if (pomRunning) return;
    pomRunning = true;
    pomWork = true;
    pomRemaining = Duration(minutes: workMinutes);
    _savePom();
    pomTimer = Timer.periodic(Duration(seconds: 1), (t) {
      if (pomRemaining.inSeconds <= 0) {
        // switch
        pomWork = !pomWork;
        pomRemaining = Duration(minutes: pomWork ? workMinutes : breakMinutes);
      } else {
        pomRemaining = Duration(seconds: pomRemaining.inSeconds - 1);
      }
      _savePom();
      setState(() {});
    });
    setState(() {});
  }

  void _pausePomodoro() {
    pomTimer?.cancel();
    pomRunning = false;
    _savePom();
    setState(() {});
  }

  void _resetPomodoro() {
    pomTimer?.cancel();
    pomRunning = false;
    pomWork = true;
    pomRemaining = Duration(minutes: workMinutes);
    _savePom();
    setState(() {});
  }

  // ---------- UI Helpers ----------
  Widget neonCard({required Widget child, double radius = 14}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: [Colors.blue.shade900.withOpacity(0.25), Colors.purple.shade900.withOpacity(0.2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.cyanAccent.withOpacity(0.2)),
        boxShadow: [BoxShadow(color: Colors.cyan.withOpacity(0.05), blurRadius: 12, spreadRadius: 1)],
      ),
      padding: EdgeInsets.all(12),
      child: child,
    );
  }

  // Quick Actions Card for adding items
  Widget _buildQuickCard() {
    return neonCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Quick Add', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
          SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _quickActionButton(Icons.add_task, 'Todo', () => _openTodosDialog(context)),
              _quickActionButton(Icons.add_chart, 'Habit', () => _openAddHabit(context)),
              _quickActionButton(Icons.note_add, 'Note', () => _openAddNote(context)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickActionButton(IconData icon, String label, VoidCallback onPressed) {
    return GestureDetector(
        onTap: onPressed, child: Column(children: [Icon(icon, color: Colors.cyanAccent), SizedBox(height: 4), Text(label)]));
  }

  // ---------- Build ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('NeonHelper'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.settings),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsPage(
              workMinutes: workMinutes,
              breakMinutes: breakMinutes,
              onSave: (w, b) {
                workMinutes = w;
                breakMinutes = b;
                _resetPomodoro();
              },
            ))),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _buildQuickCard()),
                SizedBox(width: 12),
                GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AllFeaturesPage(
                    todos: todos,
                    habits: habits,
                    notes: notes,
                    water: waterGlasses,
                    onUpdateTodos: (t) { todos = t; _saveTodos(); setState(() {}); },
                    onUpdateHabits: (h) { habits = h; _saveHabits(); setState(() {}); },
                    onUpdateNotes: (n) { notes = n; _saveNotes(); setState(() {}); },
                    onUpdateWater: (w) { waterGlasses = w; _saveWater(); setState(() {}); },
                  ))),
                  child: Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(colors: [Colors.purple, Colors.blueAccent]),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.dashboard, size: 28, color: Colors.white),
                        SizedBox(height: 6),
                        Text('Barcha Bors', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                )
              ],
            ),
            SizedBox(height: 16),
            // Pomodoro
            neonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pomodoro Timer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                    SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pomWork ? 'Work' : 'Break', style: TextStyle(fontSize: 14)),
                            SizedBox(height: 6),
                            Text(_formatDuration(pomRemaining), style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Row(
                          children: [
                            ElevatedButton.icon(
                              onPressed: pomRunning ? _pausePomodoro : _startPomodoro,
                              icon: Icon(pomRunning ? Icons.pause : Icons.play_arrow),
                              label: Text(pomRunning ? 'Pause' : 'Start'),
                            ),
                            SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: _resetPomodoro,
                              icon: Icon(Icons.refresh),
                              label: Text('Reset'),
                            )
                          ],
                        )
                      ],
                    )
                  ],
                )),
            SizedBox(height: 16),
            // Todos preview
            neonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Todos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                        TextButton(onPressed: () => _openTodosDialog(context), child: Text('Add'))
                      ],
                    ),
                    SizedBox(height: 8),
                    Column(
                      children: todos.take(4).map((t) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(value: t.done, onChanged: (_) => _toggleTodo(t)),
                        title: Text(t.title, style: TextStyle(decoration: t.done ? TextDecoration.lineThrough : TextDecoration.none)),
                        subtitle: t.note.isNotEmpty ? Text(t.note) : null,
                        trailing: IconButton(icon: Icon(Icons.delete), onPressed: () => _removeTodo(t)),
                      )).toList(),
                    ),
                  ],
                )),
            SizedBox(height: 16),
            // Habits preview
            neonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Habits', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                        TextButton(onPressed: () => _openAddHabit(context), child: Text('Add'))
                      ],
                    ),
                    SizedBox(height: 8),
                    Column(
                      children: habits.take(3).map((h) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(h.name),
                        subtitle: Text('Streak: ${h.streak}'),
                        trailing: TextButton(onPressed: () => _toggleHabitToday(h), child: Text('Today')),
                      )).toList(),
                    )
                  ],
                )),
            SizedBox(height: 16),
            // Water tracker
            neonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Water Tracker', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                        Row(children: [
                          TextButton(onPressed: _drinkWater, child: Text('Drink +1')),
                          OutlinedButton(onPressed: _resetWater, child: Text('Reset'))
                        ])
                      ],
                    ),
                    SizedBox(height: 8),
                    LinearProgressIndicator(value: (waterGlasses % 8) / 8, minHeight: 10),
                    SizedBox(height: 8),
                    Text('Glasses: $waterGlasses / 8', style: TextStyle(fontSize: 14))
                  ],
                )),
            SizedBox(height: 16),
            // Notes preview
            neonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Quick Notes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                        TextButton(onPressed: () => _openAddNote(context), child: Text('Add'))
                      ],
                    ),
                    SizedBox(height: 8),
                    Column(
                      children: notes.take(3).map((n) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(n.title),
                        subtitle: Text(_short(n.content)),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: Icon(Icons.edit), onPressed: () => _openEditNote(context, n)),
                          IconButton(icon: Icon(Icons.delete), onPressed: () => _removeNote(n)),
                        ]),
                      )).toList(),
                    )
                  ],
                )),
            SizedBox(height: 40),
            Center(child: Text('NeonHelper — productivity + wellness', style: TextStyle(color: Colors.white38)))
          ],
        ),
      ),
    );
  }

  String _short(String s, [int l = 60]) => s.length <= l ? s : s.substring(0, l) + '...';

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ---------- Dialogs & Pages ----------
  void _openTodosDialog(BuildContext ctx) {
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    showDialog(
        context: ctx,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text('Add Todo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: InputDecoration(hintText: 'Title')),
              SizedBox(height: 8),
              TextField(controller: noteCtrl, decoration: InputDecoration(hintText: 'Note (optional)')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Cancel')),
            ElevatedButton(
                onPressed: () {
                  final t = titleCtrl.text.trim();
                  if (t.isNotEmpty) {
                    _addTodo(t, note: noteCtrl.text.trim());
                    Navigator.of(ctx).pop();
                  }
                },
                child: Text('Add'))
          ],
        ));
  }

  void _openAddHabit(BuildContext ctx) {
    final ctrl = TextEditingController();
    showDialog(
        context: ctx,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text('Add Habit'),
          content: TextField(controller: ctrl, decoration: InputDecoration(hintText: 'Habit name')),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Cancel')),
            ElevatedButton(
                onPressed: () {
                  final t = ctrl.text.trim();
                  if (t.isNotEmpty) {
                    _addHabit(t);
                    Navigator.of(ctx).pop();
                  }
                },
                child: Text('Add'))
          ],
        ));
  }

  void _openAddNote(BuildContext ctx) {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    showDialog(
        context: ctx,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text('New Note'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: titleCtrl, decoration: InputDecoration(hintText: 'Title')),
            SizedBox(height: 8),
            TextField(controller: contentCtrl, decoration: InputDecoration(hintText: 'Content'), maxLines: 4),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Cancel')),
            ElevatedButton(onPressed: () {
              final t = titleCtrl.text.trim();
              final c = contentCtrl.text.trim();
              if (t.isNotEmpty) {
                _addNote(t, c);
                Navigator.of(ctx).pop();
              }
            }, child: Text('Add'))
          ],
        ));
  }

  void _openEditNote(BuildContext ctx, NoteItem note) {
    final titleCtrl = TextEditingController(text: note.title);
    final contentCtrl = TextEditingController(text: note.content);
    showDialog(
        context: ctx,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text('Edit Note'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: titleCtrl, decoration: InputDecoration(hintText: 'Title')),
            SizedBox(height: 8),
            TextField(controller: contentCtrl, decoration: InputDecoration(hintText: 'Content'), maxLines: 4),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Cancel')),
            ElevatedButton(onPressed: () {
              final t = titleCtrl.text.trim();
              final c = contentCtrl.text.trim();
              if (t.isNotEmpty) {
                _updateNote(note, t, c);
                Navigator.of(ctx).pop();
              }
            }, child: Text('Save'))
          ],
        ));
  }
}

// ---------- Settings Page ----------

class SettingsPage extends StatefulWidget {
  final int workMinutes;
  final int breakMinutes;
  final void Function(int, int) onSave;
  const SettingsPage({super.key, required this.workMinutes, required this.breakMinutes, required this.onSave});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late int work;
  late int br;

  @override
  void initState() {
    super.initState();
    work = widget.workMinutes;
    br = widget.breakMinutes;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Settings')),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pomodoro durations', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Row(children: [
              Expanded(child: _numberField('Work minutes', work, (v) => setState(() => work = v))),
              SizedBox(width: 8),
              Expanded(child: _numberField('Break minutes', br, (v) => setState(() => br = v))),
            ]),
            SizedBox(height: 20),
            ElevatedButton(onPressed: () {
              widget.onSave(work, br);
              Navigator.of(context).pop();
            }, child: Text('Save'))
          ],
        ),
      ),
    );
  }

  Widget _numberField(String label, int value, void Function(int) onChanged) {
    final ctrl = TextEditingController(text: value.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        SizedBox(height: 6),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          onChanged: (s) {
            final v = int.tryParse(s) ?? value;
            onChanged(v);
          },
          decoration: InputDecoration(border: OutlineInputBorder()),
        )
      ],
    );
  }
}

// ---------- All Features Page (detailed) ----------

class AllFeaturesPage extends StatefulWidget {
  final List<TodoItem> todos;
  final List<Habit> habits;
  final List<NoteItem> notes;
  final int water;
  final void Function(List<TodoItem>) onUpdateTodos;
  final void Function(List<Habit>) onUpdateHabits;
  final void Function(List<NoteItem>) onUpdateNotes;
  final void Function(int) onUpdateWater;

  const AllFeaturesPage({super.key, required this.todos, required this.habits, required this.notes, required this.water, required this.onUpdateTodos, required this.onUpdateHabits, required this.onUpdateNotes, required this.onUpdateWater});

  @override
  State<AllFeaturesPage> createState() => _AllFeaturesPageState();
}

class _AllFeaturesPageState extends State<AllFeaturesPage> {
  late List<TodoItem> todos;
  late List<Habit> habits;
  late List<NoteItem> notes;
  late int water;

  @override
  void initState() {
    super.initState();
    todos = List.from(widget.todos);
    habits = List.from(widget.habits);
    notes = List.from(widget.notes);
    water = widget.water;
  }

  void _saveAll() {
    widget.onUpdateTodos(todos);
    widget.onUpdateHabits(habits);
    widget.onUpdateNotes(notes);
    widget.onUpdateWater(water);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('All Features')),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          children: [
            Expanded(
                child: ListView(
                  children: [
                    _sectionTitle('Todos'),
                    ...todos.map((t) => ListTile(
                      leading: Checkbox(value: t.done, onChanged: (_) => setState(() => t.done = !t.done)),
                      title: Text(t.title),
                      subtitle: t.note.isNotEmpty ? Text(t.note) : null,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: Icon(Icons.edit), onPressed: () => _editTodoDialog(t)),
                        IconButton(icon: Icon(Icons.delete), onPressed: () => setState(() => todos.removeWhere((e) => e.id == t.id))),
                      ]),
                    )),
                    SizedBox(height: 12),
                    _sectionTitle('Habits'),
                    ...habits.map((h) => ListTile(
                      title: Text(h.name),
                      subtitle: Text('Streak: \${h.streak} — done: \${h.completedDates.length}'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        TextButton(onPressed: () => setState(() {
                          final key = DateTime.now().toIso8601String();
                          if (h.completedDates.contains(key)) h.completedDates.remove(key); else h.completedDates.add(DateTime.now().toIso8601String());
                          h.streak = _calcLocalStreak(h.completedDates);
                        }), child: Text('Toggle Today')),
                        IconButton(icon: Icon(Icons.delete), onPressed: () => setState(() => habits.removeWhere((x) => x.id == h.id)))
                      ]),
                    )),
                    SizedBox(height: 12),
                    _sectionTitle('Notes'),
                    ...notes.map((n) => ListTile(
                      title: Text(n.title),
                      subtitle: Text(n.content, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: Icon(Icons.edit), onPressed: () => _editNoteDialog(n)),
                        IconButton(icon: Icon(Icons.delete), onPressed: () => setState(() => notes.removeWhere((x) => x.id == n.id)))
                      ]),
                    )),
                    SizedBox(height: 12),
                    _sectionTitle('Water'),
                    Row(children: [ElevatedButton(onPressed: () => setState(() => water++), child: Text('+1')), SizedBox(width: 8), OutlinedButton(onPressed: () => setState(() => water = 0), child: Text('Reset'))]),
                    SizedBox(height: 8),
                    Text('Glasses: \$water')
                  ],
                )),
            ElevatedButton(onPressed: () {
              _saveAll();
              Navigator.of(context).pop();
            }, child: Text('Save & Close'))
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)));

  void _editTodoDialog(TodoItem t) {
    final title = TextEditingController(text: t.title);
    final note = TextEditingController(text: t.note);
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: Colors.grey[900],
      title: Text('Edit Todo'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: title), SizedBox(height:8), TextField(controller: note)]),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Cancel')),
        ElevatedButton(
            onPressed: () {
              setState(() {t.title = title.text; t.note = note.text;});
              Navigator.of(context).pop();
            },
            child: Text('Save'))
      ],
    ));
  }

  void _editNoteDialog(NoteItem n) {
    final title = TextEditingController(text: n.title);
    final content = TextEditingController(text: n.content);
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: Colors.grey[900],
      title: Text('Edit Note'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: title), SizedBox(height:8), TextField(controller: content, maxLines:4)]),
      actions: [TextButton(onPressed: ()=>Navigator.of(context).pop(), child: Text('Cancel')), ElevatedButton(onPressed: (){ setState((){n.title=title.text; n.content=content.text;}); Navigator.of(context).pop();}, child: Text('Save'))],
    ));
  }

  int _calcLocalStreak(List<String> dates) {
    if (dates.isEmpty) return 0;
    final parsed = dates.map((e) => DateTime.parse(e)).toList()..sort((a, b) => b.compareTo(a));
    int streak = 0;
    DateTime day = DateTime.now();
    for (var d in parsed) {
      final diff = DateTime(day.year, day.month, day.day).difference(DateTime(d.year, d.month, d.day)).inDays;
      if (diff == 0) { streak++; day = day.subtract(Duration(days:1)); }
      else if (diff == 1) { streak++; day = day.subtract(Duration(days:1)); }
      else break;
    }
    return streak;
  }
}

// ---------- End of file ----------
// Eslatma: pubspec.yaml ga shared_preferences qo'shing:
// dependencies:
//   flutter:
//     sdk: flutter
//   shared_preferences: ^2.0.15

// Ushbu fayl bir faylda ishlaydigan minimal lekin keng funksiyali ilova sifatida yozildi.
// Qo'shimcha yaxshilanishlar: local notifications, background sync, cloud sync (Firebase), va push reminders.
