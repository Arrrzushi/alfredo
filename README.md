<p align="center">
  <a href="https://alfredo.black-bow.workers.dev">
    <picture>
      <source media="(max-width: 600px)" srcset="docs/hero-tall.svg">
      <img src="docs/hero.svg" width="830" alt="Alfredo. Plates from ten kitchens slide past, each on its own tablecloth. The clock says 7:15.">
    </picture>
  </a>
</p>

# Alfredo

Say how hungry you are. Alfredo plans a whole dinner, so every dish is hot at the same time.

**[Try it in your browser](https://alfredo.black-bow.workers.dev)**

This is one evening with it.

## 7:15 You open the fridge and forget why

You do not need a recipe yet. Slide from "just a bite" to "starving" and watch the plate fill up. More hunger means bigger portions and more dishes.

<p align="center">
  <img src="docs/clock-0715.svg" width="380" alt="A ring of flames around a clock at 7:15 pm. I am starving.">
  <img src="docs/ask.webp" width="300" alt="On a phone, hunger goes from just a bite to starving. One small plate becomes four dishes, then a Japanese dinner in a bento box.">
</p>

## 7:16 Dinner could be from anywhere

Flick through the plates. There are 75 dishes from ten kitchens, and each one comes on the plate and cloth it belongs on. Or tell Alfredo what is in your kitchen, all in one line, and it looks for dinners you can make with it.

<p align="center">
  <img src="docs/flick.webp" width="300" alt="A thumb flicks through full tables on a phone: soup, tacos, tomato and egg, a steel thali, falafel and minestrone.">
  <img src="docs/kitchen.webp" width="300" alt="Six eggs, half a cabbage and peas in the freezer are typed in one line, and each is put in its place.">
</p>

## 7:17 Four dishes, two hands

Tonight it is teriyaki salmon, rice, miso soup and cucumber. Cooked one after the other, the first would be cold before the last was done. So Alfredo cuts all four into small steps and weaves them together, backwards from the moment you eat.

<p align="center">
  <picture>
    <source media="(max-width: 600px)" srcset="docs/plan-tall.svg">
    <img src="docs/plan.svg" width="830" alt="A timeline from 7:16 to 8:00. Four coloured rows, one for each dish, weave through a single row for your hands and all end in the same bento box.">
  </picture>
</p>

It tries several hundred orders. Your hands can only do one thing at a time, you only have so many burners, and the oven has one heat. The order that keeps the least hot food waiting wins.

## 7:47 Skin side down

Now it says one thing at a time, in letters you can read from across the room. The flames around the clock go out one by one. With wet hands, just say "next".

<p align="center">
  <img src="docs/cook.webp" width="300" alt="Cook mode on a phone. Skin side down, with a ring of flames counting down, then Hands free while the pans work.">
  <img src="docs/clock-0747.svg" width="380" alt="A clock at 7:47 pm. Most of its flames have gone out. Skin side down.">
</p>

## 7:54 The doorbell rings

Ask for five more minutes. Everything that has not started yet moves with you, and dinner is now at 8:05.

<p align="center">
  <img src="docs/clock-0754.svg" width="380" alt="A clock at 7:54 pm with only a few flames left. Wait, five more minutes!">
  <img src="docs/more.webp" width="300" alt="Five more minutes is pressed on a phone. The timer grows and dinner moves from 8:00 to 8:05.">
</p>

## 8:05 Dinner

Salmon, rice and soup are all hot. Nobody had to eat theirs first.

<p align="center">
  <img src="docs/finish.webp" width="300" alt="Serve now. The finished bento box steams on a bright yellow screen.">
  <img src="docs/clock-0805.svg" width="380" alt="The last flame has gone out at 8:05 pm. Dinner.">
</p>

<!-- AI SHOT -->

---

## Run it

You need Flutter 3.38 or newer. There is nothing to set up, and 75 dishes work without a connection.

```
flutter pub get
flutter run -d chrome
```

Built with Flutter and Dart. Nothing on the table is a photo: the plates are shaders and the food is drawn in code. [How it works](docs/how-it-works.md) has the planner, the AI checks, the server and the code layout.

<details>
<summary>What else it can do</summary>

- Pick a mood, a time limit, a diet or allergies. It remembers them.
- 53 dishes are vegetarian and 25 are vegan.
- The kitchen says what to use up soon, what is missing and what would do instead. After a meal it takes out what you cooked.
- A practice run plays the whole dinner at a minute a second.
- With a free AI key it can write a recipe for any dish you name. Plain code checks every recipe before you see it.

![The laptop view: a Sunday roast with two sides, ready at 8:55 pm](docs/wide.jpg)

</details>

<details>
<summary>What has not been tested</summary>

- It has been tried in the browser, not yet on a phone. The Android app builds. The iOS project is set up but has not been built.
- The AI recipes have been tested against made up answers, not against the real services.
- A recipe written by AI is marked as one that nobody has cooked yet, so taste as you go.

</details>

## Licence

MIT, see [LICENSE](LICENSE). The typefaces are Anek Latin and Anek Devanagari by Ek Type, under the SIL Open Font License in `assets/fonts/OFL.txt`.
