// A deploy dashboard: a resizable split view, a keyboard-driven list,
// progress bars, switches, a slider and tabs.
//
//   dart run example/dashboard.dart
//
// ↑/↓ picks a service, Tab moves between controls, drag the divider to
// resize, Ctrl+C quits.
import 'package:flutter_tui/flutter_tui.dart';

Future<void> main() =>
    runApp(const TuiApp(title: 'Deploy', home: DashboardPage()));

enum Health { healthy, deploying, queued, degraded }

class Service {
  final String name;
  final String region;
  final String version;
  final double progress;
  final Health health;

  const Service(
    this.name,
    this.region,
    this.version,
    this.progress,
    this.health,
  );
}

const List<Service> services = [
  Service('api-gateway', 'eu-west-1', 'v2.14.0', 1, Health.healthy),
  Service('auth', 'eu-west-1', 'v1.9.3', 1, Health.healthy),
  Service('billing', 'us-east-1', 'v3.2.0', 0.64, Health.deploying),
  Service('search', 'us-east-1', 'v0.8.1', 0.21, Health.deploying),
  Service('notifications', 'ap-south-1', 'v1.0.0', 0, Health.queued),
  Service('media-worker', 'ap-south-1', 'v4.1.2', 1, Health.degraded),
  Service('analytics', 'eu-central-1', 'v2.0.7', 1, Health.healthy),
];

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _picked = 2;
  double _split = 0.36;
  double _replicas = 6;
  bool _autoScale = true;
  bool _canary = false;

  Color _healthColor(Health health) => switch (health) {
    Health.healthy => Colors.green,
    Health.deploying => Colors.cyan,
    Health.queued => Colors.grey,
    Health.degraded => Colors.amber,
  };

  Widget _list(ThemeData theme) => DecoratedBox(
    decoration: BoxDecoration(
      border: theme.defaultBorder,
      title: ' Services ',
      titleStyle: TextStyle(color: theme.heading),
    ),
    child: Padding(
      padding: const EdgeInsets.all(1),
      child: SelectionList(
        autofocus: true,
        itemCount: services.length,
        selected: _picked,
        onSelect: (i) => setState(() => _picked = i),
        itemBuilder: (context, i, selected, focused) {
          final service = services[i];
          final back = selected
              ? (focused ? theme.primary : theme.selectionInactive)
              : null;

          return Container(
            color: back,
            child: Row(
              children: [
                Text(
                  ' ● ',
                  style: TextStyle(
                    color: _healthColor(service.health),
                    backgroundColor: back,
                  ),
                ),
                Expanded(
                  child: Text(
                    service.name,
                    style: TextStyle(backgroundColor: back),
                  ),
                ),
                Text(
                  '${service.version} ',
                  style: TextStyle(
                    color: selected ? null : theme.muted,
                    backgroundColor: back,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _details(ThemeData theme) {
    final service = services[_picked];
    final percent = (service.progress * 100).round();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 1,
        children: [
          Row(
            spacing: 2,
            children: [
              Text(
                service.name,
                style: TextStyle(
                  color: theme.heading,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                service.health.name,
                style: TextStyle(color: _healthColor(service.health)),
              ),
              const Spacer(),
              Text(service.region, style: TextStyle(color: theme.muted)),
            ],
          ),
          Row(
            spacing: 2,
            children: [
              const SizedBox(width: 9, child: Text('Rollout')),
              Expanded(
                child: LinearProgressIndicator(value: service.progress),
              ),
              SizedBox(width: 4, child: Text('$percent%')),
            ],
          ),
          Row(
            spacing: 2,
            children: [
              const SizedBox(width: 9, child: Text('Replicas')),
              Expanded(
                child: Slider(
                  value: _replicas,
                  min: 1,
                  max: 12,
                  divisions: 11,
                  onChanged: (v) => setState(() => _replicas = v),
                ),
              ),
              SizedBox(width: 4, child: Text('${_replicas.round()}')),
            ],
          ),
          SwitchListTile(
            title: const Text('Auto-scale'),
            subtitle: const Text('Add replicas under load'),
            value: _autoScale,
            onChanged: (v) => setState(() => _autoScale = v),
          ),
          CheckboxListTile(
            title: const Text('Canary release (5% of traffic)'),
            value: _canary,
            onChanged: (v) => setState(() => _canary = v),
          ),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 1,
            children: [
              TextButton(onPressed: () {}, child: const Text('Roll back')),
              ElevatedButton(onPressed: () {}, child: const Text('Deploy')),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: const AppBar(title: Text('Deploy dashboard')),
      body: SplitView(
        axis: Axis.horizontal,
        fraction: _split,
        minFirst: 24,
        minSecond: 40,
        onChanged: (f) => setState(() => _split = f),
        first: _list(theme),
        second: _details(theme),
      ),
      bottomBar: const StatusBar(
        children: [
          KeyHint('↑↓', 'Service'),
          KeyHint('Tab', 'Next'),
          KeyHint('Space', 'Toggle'),
          KeyHint('Ctrl+C', 'Quit'),
        ],
        trailing: [Text('7 services · 2 deploying')],
      ),
    );
  }
}
