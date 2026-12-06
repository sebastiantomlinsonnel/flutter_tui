// A small config maker: a form of fields, switches and choices that
// builds a command line, like the yt and Inno builders.
//
//   dart run example/form.dart
import 'package:flutter_tui/flutter_tui.dart';

Future<void> main() =>
    runApp(const TuiApp(title: 'Download options', home: OptionsPage()));

class OptionsPage extends StatefulWidget {
  const OptionsPage({super.key});

  @override
  State<OptionsPage> createState() => _OptionsPageState();
}

class _OptionsPageState extends State<OptionsPage> {
  final _url = TextEditingController();
  final _folder = TextEditingController(text: '~/Downloads');
  String _format = 'mp4';
  String _quality = 'best';
  bool _subtitles = false;
  bool _audioOnly = false;

  @override
  void dispose() {
    _url.dispose();
    _folder.dispose();
    super.dispose();
  }

  String get _command => [
    'yt-dlp',
    if (_audioOnly) '-x' else '-f $_quality',
    if (!_audioOnly) '--merge-output-format $_format',
    if (_subtitles) '--write-subs',
    '-P "${_folder.text}"',
    if (_url.text.isNotEmpty) _url.text,
  ].join(' ');

  Future<void> _save() async {
    final ok = await showConfirm(
      context,
      title: 'Save preset',
      message: 'Save these options as your default preset?',
    );
    if (!mounted || !ok) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Preset saved')));
  }

  Widget _row(String label, Widget field) => Row(
    children: [
      SizedBox(width: 14, child: Text(label)),
      Expanded(child: field),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
      },
      child: Scaffold(
        appBar: const AppBar(title: Text('Download options')),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 1,
            children: [
              TextField(
                controller: _url,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Link',
                  labelWidth: 14,
                  hintText: 'https://…',
                ),
                onChanged: (_) => setState(() {}),
              ),
              TextField(
                controller: _folder,
                decoration: const InputDecoration(
                  labelText: 'Save to',
                  labelWidth: 14,
                ),
                onChanged: (_) => setState(() {}),
              ),
              _row(
                'Quality',
                Align(
                  alignment: Alignment.centerLeft,
                  child: DropdownButton<String>(
                    value: _quality,
                    items: [
                      for (final q in ['best', '1080p', '720p', '480p'])
                        DropdownMenuItem(value: q, child: Text(q)),
                    ],
                    onChanged: (q) => setState(() => _quality = q!),
                  ),
                ),
              ),
              _row(
                'Format',
                Row(
                  spacing: 2,
                  children: [
                    for (final f in ['mp4', 'mkv', 'webm'])
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Radio<String>(
                            value: f,
                            groupValue: _format,
                            onChanged: (v) => setState(() => _format = v!),
                          ),
                          Text(' $f'),
                        ],
                      ),
                  ],
                ),
              ),
              SwitchListTile(
                title: const Text('Audio only'),
                subtitle: const Text('Extract the sound track'),
                value: _audioOnly,
                onChanged: (v) => setState(() => _audioOnly = v),
              ),
              CheckboxListTile(
                title: const Text('Download subtitles'),
                value: _subtitles,
                onChanged: (v) => setState(() => _subtitles = v),
              ),
              const Divider(),
              Text('Command', style: TextStyle(color: theme.heading)),
              Text(_command, style: TextStyle(color: theme.muted)),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 1,
                children: [
                  TextButton(
                    onPressed: SystemNavigator.pop,
                    child: const Text('Quit'),
                  ),
                  ElevatedButton(onPressed: _save, child: const Text('Save')),
                ],
              ),
            ],
          ),
        ),
        bottomBar: const StatusBar(
          children: [
            KeyHint('Tab', 'Next field'),
            KeyHint('Space', 'Toggle'),
            KeyHint('Ctrl+S', 'Save'),
            KeyHint('Ctrl+C', 'Quit'),
          ],
        ),
      ),
    );
  }
}
