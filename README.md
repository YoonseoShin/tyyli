# Tyyli

Tyyli is an AI personal stylist for iPhone. It puts together outfits from the
clothes you already own based on your style, the weather, and your plans.

## Try the iOS beta

**[Download Tyyli on TestFlight](https://testflight.apple.com/join/D7Vt6hNE)**

1. Install [Apple TestFlight](https://apps.apple.com/app/testflight/id899247664)
   on your iPhone.
2. Open the invitation on that iPhone and install Tyyli.
3. Set up your style profile. Add a top and bottom or a dress to **My Closet**,
   then tap **Generate outfits** on Home once your items are analyzed.

You can get started without a Tyyli account and send feedback through
TestFlight.

## How Tyyli works

### Build your digital closet

- **Add a photo** from your camera or library.
- **Tyyli analyzes the item** and saves details like its clothing type, colors,
  and warmth. It uses those details to put outfits together later.
- **Find a piece in a full outfit photo.** Tap **Crop & search** and drag a box
  around the piece you want, like the jacket in a photo of someone wearing it.
  Tyyli searches online for similar items using the selected part of the photo.
- **Choose your closet image.** Keep your own photo or use an image from the
  search results. You can switch back to your photo anytime.

### Get outfits that fit your plans

- **Add your schedule.** Enter a one-time plan or set it to repeat daily or
  on selected weekdays. Choose how casual or dressy each plan is.
- **Generate outfit picks.** Tyyli uses that day's schedule, the weather, and
  your style to suggest an all-day outfit from your closet.
- **Request an outfit just for one plan.** Turn on the additional outfit
  option when adding a plan you want a separate look for.

> **A day with class and a dressy dinner**
>
> Set class to repeat on Tuesdays and Thursdays, then add dinner as a one-time
> plan. Tyyli can suggest an outfit for the whole day and a dressier option
> just for dinner if you request one.

### Make the outfit your own

Tyyli uses AI to put together outfits from your closet based on today's
weather, your plans, and your personal style.

- **See why it works.** Read how the pieces go together and fit your day.
- **Swap a piece** for something else in your closet, or tap **Regenerate**
  for a new idea.
- **Save an outfit to History.** Tap **Wearing today** to log the outfit and
  revisit it later. Tyyli considers what you wore over the past week when
  suggesting new combinations.

### Chat with the AI Stylist

Ask for outfit ideas, help styling a piece, or shopping advice. The AI Stylist
uses your closet, preferences, weather, and plans to make its suggestions
relevant to you.

- “What shoes from my closet go with my navy trousers?”
- “What should I wear to dinner if it's raining?”
- “What kind of jacket should I buy to go with what I already own?”

## Your data

Your closet photos, profile, plans, and outfit history stay on your device.
When you use an AI feature, Tyyli sends the information needed for that request
to the server. [Privacy policy](https://github.com/YoonseoShin/tyyli/blob/release/PRIVACY.md)

<details>
<summary>Run from source with Expo Go</summary>

This section is for developers who want to run the `release` branch locally.
The development launcher connects Expo Go to a Jac server on your computer.

Use the project's pinned Jac version, **0.37.25**, and an Expo Go client
compatible with **Expo SDK 58**. Put the phone and computer on the same local
network.

```bash
git clone --branch release https://github.com/YoonseoShin/tyyli.git
cd tyyli
jac setup
cp .env.example .env
```

If you already have a local `.env`, keep it in place. Set
`ANTHROPIC_API_KEY` in that file to use Claude features. Set `SERPAPI_KEY`
if you also want to test online product lookup. Keep the values in the local
`.env` file, which Git ignores.

```bash
./scripts/dev_mobile.sh
```

Scan the QR code on your phone. Keep the terminal running while using Expo Go
and press `Ctrl+C` when you're done.

</details>
