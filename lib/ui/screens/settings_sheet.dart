import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/account.dart';
import '../../services/assistant.dart';
import '../../services/spotter.dart';
import '../../state/kitchen.dart';
import '../theme/tokens.dart';
import '../widgets/controls.dart';
import '../widgets/stove.dart';

void showSettings(BuildContext context) => showSheet<void>(context, (_) => const _Settings());

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final k = context.watch<Kitchen>();
    final account = context.read<Account>();
    final gemini = context.read<Assistant>().available;
    final eyes = context.read<Spotter>().available;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Your kitchen', style: anek(32, weight: 760, width: 104, height: 1.1)),
        const SizedBox(height: 18),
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
        const SizedBox(height: 22),
        _Sync(account),
        const SizedBox(height: 22),
        Text('What this build can do', style: anek(19, weight: 680, width: 96)),
        _Fact('Planning, timers, pantry and shopping', 'Always on, without a connection'),
        _Fact('Free questions and reading photos with Gemini', gemini ? 'On' : 'Off. Build with GEMINI_API_KEY to switch it on'),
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
          Text('No account needed. Nothing leaves this device.', style: anek(15.5, color: Tone.wet)),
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
              Text(signedIn ? 'Synced as ${p.email}' : 'Sync your pantry', style: anek(19, weight: 680, width: 96)),
              Text(
                signedIn
                    ? 'The pantry, the list and the thali follow you to your other devices.'
                    : p != null
                    ? 'Backed up from this device. Add an email to reach it from another one.'
                    : 'Use the same pantry and shopping list on every phone in the house.',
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
