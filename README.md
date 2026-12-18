# Alfredo

A cooking app that plans every dish of an Indian meal around your burners and your hands, so it all lands hot together.

![A finished thali in Alfredo: dal, aloo gobi, raita, rice and phulka, steaming](docs/finish.jpg)

Recipe apps tell you how to make one dish. Dinner at home is five, on three burners, with two hands. Alfredo takes the dishes you want on the plate, breaks them into steps and weaves the steps into one timeline. Then it stands next to you and says what to do next.

## What it does

- You lay a thali by dragging or tapping dishes. There are ten, from dal tadka to sooji halwa, and the amounts follow the number of people.
- It works out one plan for the whole meal: what your hands do, what each burner does, and when to start so dinner is at eight.
- Cook mode shows one instruction in the largest type that fits, with the time as a ring of flames that go out one by one. It reads each step aloud and listens for "next", "repeat", "how long", "pause" and "five more minutes", in English or Hindi. Swiping and arrow keys work too.
- If you fall behind, everything after it moves and you are told the new time.
- The pantry knows what you have and what has to be used soon. It decides which dishes are offered first, and the shopping list is simply what is missing.
- A practice run plays the whole meal at a minute a second.

![The home screen, the plan, and cook mode](docs/screens.jpg)

## How the planning works

The planner is plain Dart in `lib/engine`, with no Flutter in it.

Each dish is a small graph of steps. A step knows how long it takes for this many people, whether it needs your hands, a burner, or both, what has to come before it, and how long the result can wait before it suffers. Dal can simmer for a while. Phulkas cannot.

Two things are scarce: one pair of hands, and the burners you said you have. The planner tries several hundred orders. For each it places the steps as early as they fit, then pushes everything back towards the serving time, so food is finished as late as possible. It keeps the plan with the shortest total time and the least hot food standing around. The search is seeded, so the same meal always gives the same plan.

A typical dinner of dal, rice, aloo gobi, phulka and raita for four comes out at 65 minutes on two or more burners, with the four hot dishes ready within six minutes of each other. On one burner it is 83 minutes and 15 minutes apart, and the app says so instead of hiding it.

Saying "I need five more minutes" plans the rest again from where you are. What is already cooking stays where it is, and the old order is tried first, so the plan does not jump around under you.

The tests check every combination of up to five dishes on one to four burners: hands are never in two places, burners are never overbooked, and nothing starts before the step it depends on.

## The thali

Nothing on the plate is a photo. The steel, the bowls and the food are fragment shaders and a `CustomPainter`, in `shaders` and `lib/ui/thali`. Drag across the bare steel and the light moves over the brushing. While you cook, the bowls fill up with the progress of each dish.

![The plan and the plate on a wide screen](docs/wide.jpg)

## Run it

You need Flutter 3.38 or newer.

```
flutter pub get
flutter run -d chrome
```

The same code builds for the browser and for Android. So far it has been tried in the browser, not yet on a phone. The iOS project is set up but has not been built.

```
flutter test
flutter build web --no-web-resources-cdn
flutter build apk
```

`--no-web-resources-cdn` keeps the web build free of requests to other servers.

## What needs a key

Nothing, for planning, cooking, voice, the pantry and the list. They work offline and are saved on the device.

- **Gemini** answers free questions and reads photos of ingredients. Build with `--dart-define=GEMINI_API_KEY=...`. The key ends up inside the app, so restrict it to your own app or use it only for yourself. `GEMINI_MODEL` picks another model.
- **Firebase** keeps the pantry the same on several devices. Pass `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID` and `FIREBASE_PROJECT_ID` the same way, switch on email and anonymous sign in, and deploy `firestore.rules`. Set your own project id in `.firebaserc` first.
- **ML Kit** recognises ingredients on the device on Android and iOS, without a key. It only knows common ones, so you always confirm what it found.

Speech recognition uses what the phone or browser provides. Some browsers have none, and some send the audio to their maker.

## Project structure

- `lib/engine` has the dishes as data types, the planner, the cooking session and the voice commands
- `lib/data` has the ten dishes and their ingredients
- `lib/services` has storage, account, Gemini, ML Kit and voice, each behind an interface
- `lib/state` connects the engine to the screens
- `lib/ui` has the thali, the screens and the small set of controls
- `shaders` has the steel, the bowls, the food and the steam
- `test` covers the engine, the pantry logic, the Gemini client and every screen at several sizes

## Licence

MIT, see `LICENSE`. The typefaces are Anek Latin and Anek Devanagari by Ek Type, under the SIL Open Font License in `assets/fonts/OFL.txt`.
