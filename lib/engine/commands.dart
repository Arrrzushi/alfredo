/// Turns what someone shouts across the kitchen into a command.
library;

sealed class Command {
  const Command();
}

class Next extends Command {
  const Next();
}

class Repeat extends Command {
  const Repeat();
}

class HowLong extends Command {
  const HowLong();
}

class Pause extends Command {
  const Pause();
}

class Resume extends Command {
  const Resume();
}

class GoBack extends Command {
  const GoBack();
}

class NeedMore extends Command {
  const NeedMore(this.minutes);
  final int minutes;
}

const _numbers = {
  'one': 1, 'a': 1, 'ek': 1, 'two': 2, 'do': 2, 'three': 3, 'teen': 3, 'four': 4, 'char': 4,
  'five': 5, 'paanch': 5, 'panch': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10,
  'das': 10, 'fifteen': 15, 'twenty': 20,
};

bool _has(String text, String words) =>
    RegExp('(^| )(?:$words)( |\$)').hasMatch(text);

/// Returns null when it does not sound like a command. English, and the Hindi
/// people actually use while cooking.
Command? parseCommand(String spoken) {
  final t = spoken
      .toLowerCase()
      .replaceAll(RegExp("[^a-z0-9 ]"), ' ')
      .replaceAll(RegExp(' +'), ' ')
      .trim();
  if (t.isEmpty) return null;

  // "How much time is left" must not read as asking for more time.
  if (_has(t, 'how long|how much time|how much longer|time left|kitna time|kitni der|kitna samay')) {
    return const HowLong();
  }
  final more = RegExp(r'(?:^| )(\w+)(?: more)? (?:more )?(?:minutes?|mins?|minute)(?: |$)').firstMatch(t);
  final asks = _has(t, 'more|extra|need|give me|wait|late|aur|ruko|chahiye|add');
  if (more != null && asks) {
    final n = int.tryParse(more[1]!) ?? _numbers[more[1]];
    if (n != null && n > 0) return NeedMore(n.clamp(1, 30));
  }
  if (_has(t, 'more time|need time|not yet|running late|aur time|thoda time')) return const NeedMore(5);
  if (_has(t, 'go back|back|undo|wapas|peeche')) return const GoBack();
  if (_has(t, 'repeat|again|say that|what did you say|pardon|phir se|fir se|dobara|kya bola')) return const Repeat();
  if (_has(t, 'resume|continue|carry on|start again|unpause|chalu')) return const Resume();
  if (_has(t, 'pause|stop|hold on|wait|ruko|ruk jao|bas')) return const Pause();
  if (_has(t, 'next|done|finished|ready|go on|aage|agla|ho gaya|hogaya|ho gya')) return const Next();
  return null;
}
