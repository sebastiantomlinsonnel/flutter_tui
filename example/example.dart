// The Flutter counter app, in the terminal.
//
//   dart run example/example.dart
//
// Tab moves between buttons, Enter/Space or a click presses them,
// Ctrl+C quits.
import 'package:flutter_tui/flutter_tui.dart';

Future<void> main() => runApp(const CounterApp());

class CounterApp extends StatelessWidget {
  const CounterApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const TuiApp(title: 'Counter', home: CounterPage());
}

class CounterPage extends StatefulWidget {
  const CounterPage({super.key});

  @override
  State<CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<CounterPage> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: const AppBar(title: Text('Counter')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 1,
          children: [
            const Text('You have pushed the button this many times:'),
            Text(
              '$_count',
              style: TextStyle(
                color: theme.heading,
                fontWeight: FontWeight.bold,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                ElevatedButton(
                  onPressed: () => setState(() => _count--),
                  child: const Text('-'),
                ),
                ElevatedButton(
                  autofocus: true,
                  onPressed: () => setState(() => _count++),
                  child: const Text('+'),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomBar: StatusBar(
        children: const [KeyHint('Tab', 'Next'), KeyHint('Enter', 'Press')],
        trailing: [
          TextButton(onPressed: SystemNavigator.pop, child: const Text('Quit')),
        ],
      ),
    );
  }
}
