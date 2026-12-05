import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const owner = 'احمد عصام محمد توفيق حسن';
const gateway = 'https://ahmed-essam-portfolio-tau.vercel.app/api/ai';
const kStore = 'mudhakkira_v1';
const kLang = 'mudhakkira_lang';

class Note {
  String id;
  String title;
  String body;
  DateTime at;
  Note({required this.id, required this.title, required this.body, required this.at});
  Map<String, dynamic> toJson() => {'id': id, 't': title, 'b': body, 'a': at.millisecondsSinceEpoch};
  static Note fromJson(Map<String, dynamic> m) => Note(
        id: m['id'] ?? '',
        title: m['t'] ?? '',
        body: m['b'] ?? '',
        at: DateTime.fromMillisecondsSinceEpoch((m['a'] as num?)?.toInt() ?? 0),
      );
}

class L {
  final bool ar;
  L(this.ar);
  String t(String a, String e) => ar ? a : e;
}

void main() => runApp(const App());

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => AppState();
}

class AppState extends State<App> {
  bool ar = true;
  bool ready = false;
  List<Note> notes = [];
  String query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    ar = sp.getBool(kLang) ?? true;
    final raw = sp.getString(kStore);
    if (raw != null) {
      try {
        notes = (jsonDecode(raw) as List).map((e) => Note.fromJson(Map<String, dynamic>.from(e))).toList();
      } catch (_) {}
    }
    notes.sort((a, b) => b.at.compareTo(a.at));
    setState(() => ready = true);
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(kStore, jsonEncode(notes.map((n) => n.toJson()).toList()));
  }

  Future<void> setLang(bool v) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(kLang, v);
    setState(() => ar = v);
  }

  void upsert(Note n) {
    setState(() {
      final i = notes.indexWhere((x) => x.id == n.id);
      if (i >= 0) {
        notes[i] = n;
      } else {
        notes = [n, ...notes];
      }
      notes.sort((a, b) => b.at.compareTo(a.at));
    });
    _save();
  }

  void remove(String id) {
    setState(() => notes = notes.where((n) => n.id != id).toList());
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final l = L(ar);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MUDHAKKIRA',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE8B84B), brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF0B0D12),
      ),
      builder: (c, child) => Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr, child: child!),
      home: ready ? Home(state: this, l: l) : const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

class Home extends StatefulWidget {
  final AppState state;
  final L l;
  Home({super.key, required this.state, required this.l});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final l = widget.l;
    final query = q.trim().toLowerCase();
    final list = query.isEmpty
        ? state.notes
        : state.notes.where((n) => n.title.toLowerCase().contains(query) || n.body.toLowerCase().contains(query)).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0D12),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('MUDHAKKIRA · مذكرة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          Text(owner, style: const TextStyle(fontSize: 11, color: Colors.white54)),
        ]),
        actions: [
          TextButton(onPressed: () => state.setLang(!state.ar), child: Text(state.ar ? 'EN' : 'ع', style: const TextStyle(fontWeight: FontWeight.bold))),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final n = await Navigator.push<Note>(context, MaterialPageRoute(builder: (_) => Editor(state: state, l: l, note: null)));
          if (n != null) state.upsert(n);
        },
        icon: const Icon(Icons.edit),
        label: Text(l.t('مذكرة جديدة', 'New note')),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText: l.t('ابحث في المذكرات', 'Search notes'),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.sticky_note_2_outlined, size: 56, color: Colors.white24),
                      const SizedBox(height: 12),
                      Text(l.t('مفيش مذكرات لسه. اضغط الزر تحت واكتب أول واحدة.', 'No notes yet. Tap the button below to write one.'),
                          textAlign: TextAlign.center),
                    ]),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: list.length,
                  itemBuilder: (c, i) {
                    final n = list[i];
                    return Dismissible(
                      key: ValueKey(n.id),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => state.remove(n.id),
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 20),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(color: Colors.red.shade900, borderRadius: BorderRadius.circular(16)),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      child: GestureDetector(
                        onTap: () async {
                          final n2 = await Navigator.push<Note>(context, MaterialPageRoute(builder: (_) => Editor(state: state, l: l, note: n)));
                          if (n2 != null) state.upsert(n2);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: const Color(0xFF14171F), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(n.title.isEmpty ? l.t('بدون عنوان', 'Untitled') : n.title,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFFE8B84B))),
                            const SizedBox(height: 6),
                            Text(n.body, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.45, color: Colors.white70)),
                            const SizedBox(height: 8),
                            Text('${n.at.day}/${n.at.month}/${n.at.year}', style: const TextStyle(fontSize: 10, color: Colors.white38)),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class Editor extends StatefulWidget {
  final AppState state;
  final L l;
  final Note? note;
  Editor({super.key, required this.state, required this.l, this.note});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final TextEditingController titleCtl;
  late final TextEditingController bodyCtl;
  String? summary;
  bool busy = false;
  String? err;

  @override
  void initState() {
    super.initState();
    titleCtl = TextEditingController(text: widget.note?.title ?? '');
    bodyCtl = TextEditingController(text: widget.note?.body ?? '');
  }

  @override
  void dispose() {
    titleCtl.dispose();
    bodyCtl.dispose();
    super.dispose();
  }

  void save() {
    final body = bodyCtl.text.trim();
    if (body.isEmpty && titleCtl.text.trim().isEmpty) {
      Navigator.pop(context);
      return;
    }
    Navigator.pop(
      context,
      Note(
        id: widget.note?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: titleCtl.text.trim(),
        body: body,
        at: DateTime.now(),
      ),
    );
  }

  Future<void> summarize() async {
    final body = bodyCtl.text.trim();
    if (body.isEmpty) {
      setState(() => err = widget.l.t('اكتب حاجة الأول.', 'Write something first.'));
      return;
    }
    setState(() {
      busy = true;
      err = null;
      summary = null;
    });
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
      final req = await client.postUrl(Uri.parse(gateway));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'prompt': 'Summarize this note in ${widget.l.ar ? "Arabic" : "English"} in at most 3 short bullet lines, '
            'and list any action items. Note:\n${body.length > 3000 ? body.substring(0, 3000) : body}',
        'system': 'Be concise. No markdown symbols except simple dashes.',
      }));
      final res = await req.close().timeout(const Duration(seconds: 30));
      final txt = (jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>)['text'].toString().trim();
      setState(() {
        busy = false;
        if (txt.isEmpty) {
          err = widget.l.t('الخدمة مردتش. جرب تاني.', 'The service returned nothing. Try again.');
        } else {
          summary = txt;
        }
      });
    } catch (_) {
      setState(() {
        busy = false;
        err = widget.l.t('محتاج إنترنت عشان التلخيص يشتغل.', 'Summarising needs an internet connection.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('مذكرة', 'Note')),
        actions: [IconButton(onPressed: save, icon: const Icon(Icons.check))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: titleCtl,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            decoration: InputDecoration(hintText: l.t('العنوان', 'Title'), border: InputBorder.none),
          ),
          const Divider(),
          TextField(
            controller: bodyCtl,
            maxLines: null,
            minLines: 8,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(hintText: l.t('اكتب هنا...', 'Write here...'), border: InputBorder.none),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy ? null : summarize,
            icon: busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome, size: 18),
            label: Text(busy ? l.t('بيلخص...', 'Summarising...') : l.t('لخص بالذكاء الاصطناعي', 'Summarise with AI')),
          ),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12))),
          if (summary != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFF14171F), borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.auto_awesome, size: 16, color: Color(0xFFE8B84B)),
                  const SizedBox(width: 8),
                  Text(l.t('الملخص', 'Summary'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: summary!));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.t('تم النسخ', 'Copied'))));
                      }
                    },
                    child: Text(l.t('انسخ', 'Copy'), style: const TextStyle(fontSize: 12)),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(summary!, style: const TextStyle(fontSize: 13, height: 1.5)),
              ]),
            ),
          ],
          const SizedBox(height: 10),
          Text(l.t('المذكرات محفوظة على جهازك. التلخيص مجاني ومحتاج نت.', 'Notes stay on your device. The AI summary is free and needs internet.'),
              style: const TextStyle(fontSize: 10, color: Colors.white38)),
        ],
      ),
    );
  }
}
