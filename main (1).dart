import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';

const topics = ['Movies', 'Music', 'Travel', 'Food', 'Career', 'Books'];
FirebaseFirestore get db => FirebaseFirestore.instance;
String get me => FirebaseAuth.instance.currentUser!.uid;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(MaterialApp(
    title: 'Koottu',
    theme: ThemeData(colorSchemeSeed: const Color(0xFF6A2C91)),
    home: const Gate(),
  ));
}

void toast(BuildContext c, String text) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));

const loading = Scaffold(body: Center(child: CircularProgressIndicator()));

/// Login -> profile -> home
class Gate extends StatelessWidget {
  const Gate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, auth) {
          if (auth.connectionState == ConnectionState.waiting) return loading;
          if (auth.data == null) return const LoginScreen();
          return StreamBuilder(
            stream: db.collection('users').doc(auth.data!.uid).snapshots(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Scaffold(body: Center(child: Text('${snap.error}')));
              }
              if (!snap.hasData) return loading;
              final data = snap.data!.data();
              return data == null
                  ? const ProfileScreen()
                  : HomeScreen(topicsOfMine: List<String>.from(data['topics']));
            },
          );
        },
      );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();

  Future<void> submit(bool isNew) async {
    final auth = FirebaseAuth.instance;
    try {
      isNew
          ? await auth.createUserWithEmailAndPassword(
              email: email.text.trim(), password: password.text)
          : await auth.signInWithEmailAndPassword(
              email: email.text.trim(), password: password.text);
    } on FirebaseAuthException catch (e) {
      if (mounted) toast(context, e.message ?? 'Login failed');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Koottu')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email')),
          TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password')),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => submit(false), child: const Text('Log in')),
          TextButton(onPressed: () => submit(true), child: const Text('Create account')),
        ]),
      );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends State<ProfileScreen> {
  final name = TextEditingController();
  final age = TextEditingController();
  final city = TextEditingController();
  final selected = <String>{};

  Future<void> save() async {
    final years = int.tryParse(age.text) ?? 0;
    if (name.text.trim().isEmpty || years < 18 || selected.isEmpty) {
      toast(context, 'Enter your name, an age of 18 or more, and a topic.');
      return;
    }
    await db.collection('users').doc(me).set({
      'name': name.text.trim(),
      'age': years,
      'city': city.text.trim(),
      'topics': selected.toList(),
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Your profile')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          TextField(
              controller: age,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Age')),
          TextField(controller: city, decoration: const InputDecoration(labelText: 'City')),
          Wrap(spacing: 8, children: [
            for (final t in topics)
              FilterChip(
                label: Text(t),
                selected: selected.contains(t),
                onSelected: (on) =>
                    setState(() => on ? selected.add(t) : selected.remove(t)),
              ),
          ]),
          FilledButton(onPressed: save, child: const Text('Save')),
        ]),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.topicsOfMine});
  final List<String> topicsOfMine;
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  int tab = 0;
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? people;

  @override
  void initState() {
    super.initState();
    load();
  }

  int score(Map<String, dynamic> p) =>
      List<String>.from(p['topics']).where(widget.topicsOfMine.contains).length;

  Future<void> load() async {
    final liked = await db.collection('likes').where('from', isEqualTo: me).get();
    final seen = {me, for (final d in liked.docs) d['to'] as String};
    final users = await db.collection('users').limit(100).get();
    final list = users.docs.where((d) => !seen.contains(d.id)).toList()
      ..sort((a, b) => score(b.data()).compareTo(score(a.data())));
    if (mounted) setState(() => people = list);
  }

  Future<void> like(String other) async {
    await db.collection('likes').doc('${me}_$other').set({'from': me, 'to': other});
    final back = await db.collection('likes').doc('${other}_$me').get();
    if (back.exists) {
      final pair = [me, other]..sort();
      await db.collection('matches').doc(pair.join('_')).set({'users': pair});
      if (mounted) toast(context, 'It’s a match!');
    }
    if (mounted) setState(() => people!.removeAt(0));
  }

  Widget discover() {
    if (people == null) return const Center(child: CircularProgressIndicator());
    if (people!.isEmpty) {
      return Center(
          child: FilledButton(onPressed: load, child: const Text('Check again')));
    }
    final doc = people!.first;
    final p = doc.data();
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 60, child: Text(p['name'][0], style: const TextStyle(fontSize: 48))),
        Text('${p['name']}, ${p['age']}', style: Theme.of(context).textTheme.headlineSmall),
        Text('${p['city']}'),
        Text((p['topics'] as List).join(', ')),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          OutlinedButton(
              onPressed: () => setState(() => people!.removeAt(0)),
              child: const Text('Skip')),
          FilledButton(onPressed: () => like(doc.id), child: const Text('Like')),
        ]),
      ]),
    );
  }

  Widget matches() => StreamBuilder(
        stream: db.collection('matches').where('users', arrayContains: me).snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(children: [
            for (final m in snap.data!.docs)
              FutureBuilder(
                future: db
                    .collection('users')
                    .doc((m['users'] as List).firstWhere((u) => u != me))
                    .get(),
                builder: (context, user) {
                  final name = user.data?.data()?['name'] ?? '...';
                  return ListTile(
                    title: Text(name),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => ChatScreen(m.id, name))),
                  );
                },
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Koottu'), actions: [
          IconButton(
              onPressed: () => FirebaseAuth.instance.signOut(),
              icon: const Icon(Icons.logout)),
        ]),
        body: tab == 0 ? discover() : matches(),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.explore), label: 'Discover'),
            NavigationDestination(icon: Icon(Icons.favorite), label: 'Matches'),
          ],
        ),
      );
}

class ChatScreen extends StatefulWidget {
  const ChatScreen(this.matchId, this.name, {super.key});
  final String matchId, name;
  @override
  State<ChatScreen> createState() => _ChatState();
}

class _ChatState extends State<ChatScreen> {
  final input = TextEditingController();
  CollectionReference<Map<String, dynamic>> get messages =>
      db.collection('matches').doc(widget.matchId).collection('messages');

  void send() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    messages.add({'from': me, 'text': text, 'at': FieldValue.serverTimestamp()});
    input.clear();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: StreamBuilder(
                stream: messages.orderBy('at', descending: true).limit(100).snapshots(),
                builder: (context, snap) => ListView(reverse: true, children: [
                  for (final m in snap.data?.docs ?? [])
                    Align(
                      alignment:
                          m['from'] == me ? Alignment.centerRight : Alignment.centerLeft,
                      child: Card(
                        child: Padding(
                            padding: const EdgeInsets.all(12), child: Text(m['text'])),
                      ),
                    ),
                ]),
              ),
            ),
            Row(children: [
              Expanded(child: TextField(controller: input, onSubmitted: (_) => send())),
              IconButton(onPressed: send, icon: const Icon(Icons.send)),
            ]),
          ]),
        ),
      );
}
