import 'package:flutter/material.dart';

void main() => runApp(const KoottuApp());

const topics = ['Movies', 'Music', 'Travel', 'Food', 'Career', 'Books'];

class Person {
  const Person(this.name, this.age, this.city, this.likes, this.bio);
  final String name, city, bio;
  final int age;
  final List<String> likes;
}

const people = [
  Person('Anjali', 25, 'Kochi', ['Movies', 'Food'], 'Weekend biryani hunter.'),
  Person('Rahul', 27, 'Bengaluru', ['Travel', 'Music'], 'Always planning the next trip.'),
  Person('Meera', 24, 'Kozhikode', ['Books', 'Music'], 'Reads on buses, sings at home.'),
  Person('Arjun', 28, 'Trivandrum', ['Career', 'Movies'], 'Building a small startup.'),
];

class KoottuApp extends StatelessWidget {
  const KoottuApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Koottu',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF6A2C91)),
        home: const SignUpScreen(),
      );
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final name = TextEditingController();
  final age = TextEditingController();
  final selected = <String>{};

  @override
  void dispose() {
    name.dispose();
    age.dispose();
    super.dispose();
  }

  void start() {
    final years = int.tryParse(age.text) ?? 0;
    if (name.text.trim().isEmpty || years < 18 || selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter your name, an age of 18 or more, and a topic.')));
      return;
    }
    Navigator.pushReplacement(context,
        MaterialPageRoute(builder: (_) => HomeScreen(myTopics: selected)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Koottu')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Your name'),
            ),
            TextField(
              controller: age,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Your age'),
            ),
            const SizedBox(height: 24),
            const Text('Pick your topics'),
            Wrap(
              spacing: 8,
              children: [
                for (final t in topics)
                  FilterChip(
                    label: Text(t),
                    selected: selected.contains(t),
                    onSelected: (on) => setState(
                        () => on ? selected.add(t) : selected.remove(t)),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: start, child: const Text('Start meeting')),
          ],
        ),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.myTopics});
  final Set<String> myTopics;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0, index = 0;
  final matches = <Person>[];
  final logs = <String, List<String>>{};

  late final List<Person> ranked = [...people]
    ..sort((a, b) => score(b).compareTo(score(a)));

  int score(Person p) => p.likes.where(widget.myTopics.contains).length;

  void openChat(Person p) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) =>
              ChatScreen(person: p, messages: logs.putIfAbsent(p.name, () => []))));

  void like(Person p) {
    setState(() {
      if (!matches.contains(p)) matches.add(p);
      index++;
    });
    openChat(p);
  }

  Widget discover() {
    if (index >= ranked.length) {
      return Center(
        child: FilledButton(
          onPressed: () => setState(() => index = 0),
          child: const Text('Start again'),
        ),
      );
    }
    final p = ranked[index];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              CircleAvatar(radius: 60, child: Text(p.name[0], style: const TextStyle(fontSize: 48))),
              const SizedBox(height: 16),
              Text('${p.name}, ${p.age}', style: Theme.of(context).textTheme.headlineSmall),
              Text('${p.city}. ${p.bio}', textAlign: TextAlign.center),
              Text('Likes ${p.likes.join(' and ')}'),
            ]),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          OutlinedButton(onPressed: () => setState(() => index++), child: const Text('Skip')),
          FilledButton(onPressed: () => like(p), child: const Text('Like')),
        ]),
      ],
    );
  }

  Widget matchList() => matches.isEmpty
      ? const Center(child: Text('No matches yet. Like someone in Discover.'))
      : ListView(children: [
          for (final p in matches)
            ListTile(
              leading: CircleAvatar(child: Text(p.name[0])),
              title: Text(p.name),
              onTap: () => openChat(p),
            ),
        ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Koottu')),
        body: tab == 0 ? discover() : matchList(),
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
  const ChatScreen({super.key, required this.person, required this.messages});
  final Person person;
  final List<String> messages;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void send() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    setState(() => widget.messages.add(text));
    input.clear();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.person.name)),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final m in widget.messages)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Card(
                        child: Padding(padding: const EdgeInsets.all(12), child: Text(m)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(hintText: 'Type a message'),
                  ),
                ),
                IconButton(onPressed: send, icon: const Icon(Icons.send)),
              ]),
            ),
          ]),
        ),
      );
}
