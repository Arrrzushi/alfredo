import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart' hide Provider;
import 'package:url_launcher/url_launcher.dart';

import '../../services/account.dart';
import '../../services/assistant.dart';
import '../../services/spotter.dart';
import '../../state/kitchen.dart';
import '../theme/tokens.dart';
import '../widgets/choices.dart';
import '../widgets/controls.dart';
import '../widgets/icons.dart';
import '../widgets/stove.dart';

/// [ai] opens it at the part about writing recipes.
void showSettings(BuildContext context, {bool ai = false}) => showSheet<void>(context, (_) => ai ? const _JustAi() : const _Settings());

class _JustAi extends StatelessWidget {
  const _JustAi();

  @override
  Widget build(BuildContext context) => const Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [_Ai(big: true)]);
}

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final account = context.read<Account>();
    final eyes = context.read<Spotter>().available;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Your kitchen', style: anek(32, weight: 760, width: 104, height: 1.1)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Text('People at the table', style: anek(19, weight: 680, width: 96))),
            StepDial(text: '${k.people}', what: 'people', less: k.people > 1 ? () => k.people-- : null, more: k.people < 8 ? () => k.people++ : null),
          ],
        ),
        const SizedBox(height: 14),
        Text('Burners', style: anek(19, weight: 680, width: 96)),
        const SizedBox(height: 8),
        StovePicker(value: k.burners, onChanged: (n) => k.burners = n),
        const SizedBox(height: 14),
        _Switch(
          title: 'Read steps aloud',
          note: 'While cooking, so you can keep your eyes on the pan',
          on: k.speaks,
          onChanged: (v) => k.speaks = v,
        ),
        const SizedBox(height: 14),
        _Switch(
          title: 'Hindi names',
          note: 'Next to the English ones, for the Indian dishes',
          on: k.hindi,
          onChanged: (v) => k.hindi = v,
        ),
        const SizedBox(height: 26),
        const _Ai(),
        const SizedBox(height: 26),
        _Sync(account),
        const SizedBox(height: 22),
        Text('What this build can do', style: anek(19, weight: 680, width: 96)),
        const _Fact('Recipes, planning, timers, inventory and shopping', 'Always on, without a connection'),
        _Fact('Recognising ingredients on the device', eyes ? 'On' : 'Only in the Android and iPhone app'),
        _Fact('Sync between devices', account.available ? 'On' : 'Off. Build with the FIREBASE flags to switch it on'),
        const SizedBox(height: 18),
        QuietButton(
          'Licences',
          onPressed: () => showLicensePage(context: context, applicationName: 'Alfredo'),
        ),
      ],
    );
  }
}

/// Who writes the recipes that are not in the library. The server when this
/// build has one, a key of your own, or nobody.
class _Ai extends StatefulWidget {
  const _Ai({this.big = false});
  final bool big;

  @override
  State<_Ai> createState() => _AiState();
}

class _AiState extends State<_Ai> {
  late final _ai = context.read<Assistant>();
  KitchenAssistant? get _own => _ai is KitchenAssistant ? _ai : null;
  late Provider _provider = _own?.key?.provider ?? Provider.gemini;
  late String _model = _own?.key?.model ?? _provider.models.first;
  final _key = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  void _pick(Provider p) => setState(() {
    _provider = p;
    _model = _own?.key?.provider == p ? _own!.key!.model : p.models.first;
    _problem = null;
  });

  Future<void> _save() async {
    final text = _key.text.trim();
    if (text.isEmpty) {
      setState(() => _problem = 'Paste the key first.');
      return;
    }
    final k = OwnKey(_provider, text, _model);
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      await KitchenAssistant.tryKey(k);
    } on AssistantProblem catch (e) {
      problem = e.message;
    } catch (_) {
      problem = '${_provider.title} could not be reached. Try again in a moment.';
    }
    if (!mounted) return;
    if (problem == null) {
      await _own?.setKey(k);
      _key.clear();
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _problem = problem;
      });
    }
  }

  Future<void> _open() async {
    final at = Uri.parse(_provider.page);
    try {
      if (await launchUrl(at, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Fall through: the address can always be pasted.
    }
    await Clipboard.setData(ClipboardData(text: _provider.page));
    if (mounted) setState(() => _problem = 'The page did not open. Its address is copied: ${_provider.page}');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _ai,
    builder: (context, _) {
      final own = _own;
      final key = own?.key;
      final server = own?.hasServer ?? false;
      final title = Text('Recipes written by AI', style: widget.big ? anek(30, weight: 760, width: 94, height: 1.08) : anek(19, weight: 680, width: 96));
      final note = anek(widget.big ? 17.5 : 16, height: 1.36, color: Tone.wet);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title,
          const SizedBox(height: 4),
          Text(
            server
                ? 'On, through the server this site runs. No key needed. What you ask for and what is in your kitchen go to it, and from there to the AI company behind it.'
                : key != null
                ? 'On, with your own ${key.provider.title} key. It stays on this device and is only sent to ${key.provider.title}.'
                : 'Off. With a free key Alfredo can write a recipe for any dish you name, answer questions and read photos. The ${context.read<Kitchen>().library.length} dishes in the cookbook need none of it.',
            style: note,
          ),
          const SizedBox(height: 12),
          if (key != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in key.provider.models)
                  Choice(m.split('/').last, on: key.model == m, single: true, fill: Tone.steel, onPressed: () => own!.setKey(OwnKey(key.provider, key.key, m))),
              ],
            ),
            const SizedBox(height: 8),
            Text(key.provider.privacy, style: anek(15.5, height: 1.35, color: Tone.wet)),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: QuietButton('Forget the key', color: Tone.chilli, onPressed: () => own!.setKey(null))),
          ] else if (own != null) ...[
            if (server) ...[Text('You can still use a key of your own, for when the server is busy.', style: note), const SizedBox(height: 12)],
            Slots<Provider>(label: 'Whose AI', options: [for (final p in Provider.values) (p, p == Provider.gemini ? 'Gemini' : p.title)], value: _provider, onChanged: _pick),
            const SizedBox(height: 10),
            Text(_provider.privacy, style: anek(15.5, height: 1.35, color: Tone.wet)),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: QuietButton('Get a free key', glyph: Glyph.link, label: 'Get a free key from ${_provider.title}, opens ${Uri.parse(_provider.page).host}', onPressed: _open)),
            const SizedBox(height: 12),
            TextBar(controller: _key, hint: 'Paste the ${_provider == Provider.gemini ? 'Gemini' : _provider.title} key', secret: true, fill: Tone.steel, onSubmitted: (_) => _save()),
            const SizedBox(height: 10),
            MainButton(_busy ? 'Checking the key' : 'Check and use it', height: 52, size: 19, onPressed: _busy ? null : _save),
          ],
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(liveRegion: true, child: Text(_problem!, style: anek(16.5, weight: 600, height: 1.3, color: Tone.chilli))),
            ),
        ],
      );
    },
  );
}

class _Fact extends StatelessWidget {
  const _Fact(this.title, this.state);
  final String title;
  final String state;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tone.steel, width: 2))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: anek(17, weight: 600, height: 1.25)),
          Text(state, style: anek(15.5, height: 1.3, color: Tone.wet)),
        ],
      ),
    ),
  );
}

class _Switch extends StatelessWidget {
  const _Switch({required this.title, required this.note, required this.on, required this.onChanged});
  final String title;
  final String note;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: anek(19, weight: 680, width: 96)),
              Text(note, style: anek(15.5, height: 1.3, color: Tone.wet)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch(
          value: on,
          onChanged: onChanged,
          activeThumbColor: Tone.bright,
          activeTrackColor: Tone.leaf,
          inactiveThumbColor: Tone.wet,
          inactiveTrackColor: Tone.steel,
          trackOutlineColor: WidgetStatePropertyAll(on ? Tone.leaf : Tone.wet),
        ),
      ],
    ),
  );
}

class _Sync extends StatefulWidget {
  const _Sync(this.account);
  final Account account;

  @override
  State<_Sync> createState() => _SyncState();
}

class _SyncState extends State<_Sync> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _problem;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _try(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final k = context.read<Kitchen>();
    try {
      await action();
      k.push();
    } on AccountProblem catch (e) {
      _problem = e.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    if (!a.available) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Saved on this device', style: anek(19, weight: 680, width: 96)),
          Text('No account needed.', style: anek(15.5, color: Tone.wet)),
        ],
      );
    }
    return StreamBuilder<Person?>(
      stream: a.changes,
      initialData: a.person,
      builder: (context, snap) {
        final p = snap.data;
        final signedIn = p != null && !p.isGuest;
        return AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(signedIn ? 'Synced as ${p.email}' : 'Sync your kitchen', style: anek(19, weight: 680, width: 96)),
              Text(
                signedIn
                    ? 'The kitchen, the list and your recipes follow you to your other devices.'
                    : p != null
                    ? 'Backed up from this device. Add an email to reach it from another one.'
                    : 'Use the same kitchen and shopping list on every phone in the house.',
                style: anek(15.5, height: 1.3, color: Tone.wet),
              ),
              const SizedBox(height: 12),
              if (signedIn)
                QuietButton('Sign out', onPressed: _busy ? null : () => _try(a.signOut))
              else ...[
                TextBar(controller: _email, hint: 'Email', keyboard: TextInputType.emailAddress, action: TextInputAction.next, fill: Tone.steel, autofill: const [AutofillHints.email]),
                const SizedBox(height: 8),
                TextBar(controller: _password, hint: 'Password', secret: true, fill: Tone.steel, autofill: const [AutofillHints.password]),
                if (_problem != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(liveRegion: true, child: Text(_problem!, style: anek(16, weight: 600, color: Tone.chilli))),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    QuietButton(_busy ? 'One moment' : 'Sign in', onPressed: _busy ? null : () => _try(() => a.signIn(_email.text.trim(), _password.text))),
                    QuietButton('Create account', onPressed: _busy ? null : () => _try(() => a.create(_email.text.trim(), _password.text))),
                    if (p == null) QuietButton('Back up without email', onPressed: _busy ? null : () => _try(a.signInAsGuest)),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
