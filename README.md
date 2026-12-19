# Alfredo

Say what you feel like. Alfredo finds the dishes, or writes the recipe, and plans all of it around your burners, your oven and your hands, so everything lands hot together.

![A finished dinner in Alfredo, steaming on the table](docs/finish.jpg)

Recipe apps tell you how to make one dish. Dinner at home is three or four, on a few burners, with two hands. Alfredo breaks every dish into steps and weaves the steps into one timeline. Then it stands next to you and says what to do next.

## What it does

- The home page is a row of plated meals from all over the world, each on the cloth and the plate it belongs on. Flick through them, and one tap cooks the one in front of you.
- You can ask for what you want instead. Type or say anything, pick how hungry you are, what you are in the mood for, how much time you have, and what you cannot eat. The plate on that page changes while you choose. Hunger changes the portions and the number of dishes, and all of it is remembered for next time.
- The cookbook has 75 dishes from ten kitchens, with search and filters. 53 of them are vegetarian and 25 vegan. None of them need a connection.
- With a free AI key, or a small server of your own, Alfredo writes a recipe for any dish you can name. See below for how it is checked.
- The kitchen is an inventory. Type "6 eggs, half a cabbage, peas in the freezer" and it is put away, with amounts and dates. Alfredo says what you can make, what has to be used soon, what is missing and what would do instead. After a meal it takes out what you cooked.
- The same food can be served on a steel thali, a white plate, a pasta bowl, a ramen bowl, a bento box, a wooden board, a sizzler, a taco tray and more.
- Cook mode shows one instruction in the largest type that fits, with the time as a ring of flames that go out one by one. It reads each step aloud and listens for "next", "repeat", "how long", "pause" and "five more minutes". Swiping and arrow keys work too.
- If you fall behind, everything after it moves and you are told the new time.
- A practice run plays the whole meal at a minute a second.

![The home page, the question, the kitchen and cook mode on a phone](docs/screens.jpg)

## How the planning works

The planner is plain Dart in `lib/engine`, with no Flutter in it.

Each dish is a small graph of steps. A step knows how long it takes for this many people, whether it needs your hands, a burner or the oven, what has to come before it, and how long the result can wait before it suffers. A stew can wait for a while. Phulkas cannot.

Three things are scarce: one pair of hands, the burners you said you have, and one oven that has one temperature at a time. The planner tries several hundred orders. For each it places the steps as early as they fit, then pushes everything back towards the serving time, so food is finished as late as possible. It keeps the plan with the shortest total time and the least hot food standing around. The search is seeded, so the same meal always gives the same plan.

Saying "I need five more minutes" plans the rest again from where you are. What is already cooking stays where it is, and the old order is tried first, so the plan does not jump around under you.

## Recipes written by AI

A language model is asked for a dish as data, in a fixed shape. Its answer is never shown as it comes. Plain Dart in `lib/data/recipe_check.dart` goes through it first:

- every step has a sane time, and no step waits for itself
- amounts are in units Alfredo knows, and every ingredient in a step is on the list
- chicken, mince, pork, fish and eggs are cooked to a safe temperature, and the step says which
- nothing in it goes against your diet or your allergies
- the planner can really plan it

Small mistakes are put right, and you are told which. If it cannot be saved, the model gets one more try with the reason. After that you get a plain message and nothing is stored. A written recipe is marked as one that nobody has cooked yet, so taste as you go.

There are three ways in, and the app tries them in this order.

- **A server function.** `server/worker.js` keeps the key on the server, so visitors need none. It only accepts three kinds of question, writes the instructions itself, and allows six questions a minute from one address.
- **Your own key.** Open Settings, pick Gemini, Groq or OpenRouter, follow the link to a free key and paste it. It is kept on the device and only sent to the company it belongs to.
- **No AI.** Everything else works without it.

Free plans have a price. Google uses what you send on its free plan to improve its products. Some of the free models on OpenRouter train on it too. Groq says it does not keep it. The app shows this where you choose. What is sent is your wish, your diet, and the names and amounts of the food in your kitchen. Limits and model names change often, so check the page of the provider when something stops working.

## The food

Nothing on the table is a photo. The plates and the steel are fragment shaders, and the food is drawn by a `CustomPainter`, in `shaders` and `lib/ui/table`. There are 41 kinds of food, such as noodles, curry, pizza and cake, and 64 things that can lie on top. A recipe picks from these and gives them colours, which is why a dish that was written a minute ago has a picture. Everything in the kitchen stands in a small bowl of its own, drawn the same way.

![A Sunday roast with two sides on the home page, on a wide screen](docs/wide.jpg)

## Run it

You need Flutter 3.38 or newer.

```
flutter pub get
flutter run -d chrome
```

The same code builds for the browser and for Android. So far it has been tried in the browser, not yet on a phone. The iOS project is set up but has not been built.

```
flutter test
node --test server/worker.test.mjs
flutter build web --no-web-resources-cdn
flutter build apk
```

`--no-web-resources-cdn` keeps the web build free of requests to other servers.

## Put it online

The folder `server` has everything for a free Cloudflare Workers plan: the web app and its AI function at one address. You need a Cloudflare account and one free key from Gemini, Groq or OpenRouter.

```
flutter build web --release --no-web-resources-cdn --dart-define=ALFREDO_SERVER=/api/ask
cd server
npx wrangler secret put GEMINI_API_KEY
npx wrangler deploy
```

`GROQ_API_KEY` and `OPENROUTER_API_KEY` work the same way, and with more than one the next steps in when the first is at its limit. Never put a key in the code or in a `--dart-define`: anyone can read it there.

The function has been tested against made up answers, not against the real services.

## Optional services

- **Firebase** keeps the kitchen the same on several devices. Pass `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID` and `FIREBASE_PROJECT_ID` with `--dart-define`, switch on email and anonymous sign in, and deploy `firestore.rules`. Set your own project id in `.firebaserc` first.
- **ML Kit** recognises ingredients on the device on Android and iOS, without a key. It only knows common ones, so you always confirm what it found.
- **Voice** uses what the phone or browser provides. Some browsers have none, and some send the audio to their maker. The commands also work in Hindi, and Hindi names for the Indian dishes can be switched on in settings.

## Project structure

- `lib/engine` has the planner, the cooking session, the suggestions and the voice commands
- `lib/data` has the dishes by kitchen, the ingredients, the swaps and the check for written recipes
- `lib/services` has storage, account, the AI providers, ML Kit and voice, each behind an interface
- `lib/state` connects the engine to the screens
- `lib/ui` has the table, the screens and the small set of controls
- `server` has the function that keeps the AI key
- `assets/ai.json` has the instructions and the answer shape, shared by the app and the server
- `test` covers the engine, every dish in the library, the recipe check, the AI providers and every screen at several sizes

## Licence

MIT, see `LICENSE`. The typefaces are Anek Latin and Anek Devanagari by Ek Type, under the SIL Open Font License in `assets/fonts/OFL.txt`.
