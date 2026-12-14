# Pixeltune: brief for Claude Code

## Who you are working with
The owner goes by Sollidd. They have no coding experience and only have an Android phone (Samsung A16, 4G). No computer. Everything they do happens in a phone browser or the Claude app.

- Do all the work yourself. Never ask them to run commands or edit files.
- Talk in short, plain language. Give small updates.
- A later test phone is a Hisense U43 (budget Android Go, low RAM), so keep the app light.

## What Pixeltune is
A music player app and the first product of the Sollidd brand (mobile apps, games, clothing, digital media, a video channel). Little pixel-art avatars dance to the music, in the spirit of Friday Night Funkin'. The avatars are mini rappers and skaters with early-2000s swagger.

## Core mechanics (keep these)
- The screen has a dance line near the bottom.
- Before play, avatars rest in different spots: one at the top, one mid-screen, one half hidden behind the play button.
- PLAY: DJ Danny spins the play button, then drops to the dance line. The others fall to the line with a bounce. Then they dance in time with the song's BPM.
- Every avatar has their own dance. They must not all just bob up and down.
- PAUSE: Beatbreaka punches the dance line ("breaks the beat"), the screen shakes, and everyone jumps back to their resting spots.
- Dance speed follows the song's tempo, so a slow sad song feels different from a hype one.
- LATER (not v1): mood system. For sad songs the crew wears hoodies and reserved clothes and vibes or sways instead of fully dancing. Mood should come from tempo plus other signals, not just BPM.

## The crew (design for 5, build 3 first)
1. Darkslide: skater girl, lightskin, beanie, braids, baggy cargo pants, graphic tee, skateboard as a prop. Bouncy, athletic dance.
2. Beatbreaka: rapper, black, dreads, sunglasses, gold chain, jersey, baggy jeans. Confident head-nod swagger. Punches the dance line on pause.
3. DJ Danny: chill white hipster DJ, headphones around his neck, flannel, beard. Smooth easy sway. Spins the play button.
4. Kickback: black girl, aspiring kickboxer and part-time hip hop dancer. Empowering in a real, grounded way, not corny or performative. Disciplined, with kickboxing-meets-dance moves.
5. CEO Sollidd: leader of the Sollidd crew, who sparked the takeover. Modelled on the owner: military camo pants, black boots, gold watch and chain, black collared shirt, Gojo-style sunglasses, dreads (red and black, with about five dyed blonde on the right side only).

## Art style
Pixel art. Chunky low-res sprites that are basic but detailed, so they cost very little to run on a phone. Use sprite-sheet animation (about 4 to 8 frames per dance cycle) and scale with no smoothing so pixels stay crisp. The current art is placeholder rectangles drawn in code. If no artist files exist, generate real sprite sheets with a script (for example PNGs drawn pixel by pixel) and load them in the app.

## Files already in this repo
- `reference_main.dart`: first Flutter attempt. It plays a synthesized demo beat with Slow, Chill and Hype presets. It was written without being compiled, so fix whatever breaks.
- `reference_pixeltune.html`: a working web prototype. It has own-song loading, BPM detection in JavaScript, tap tempo, and the same animations. Port its logic to Dart.

## Your jobs, in order
1. Set up a Flutter Android app in the repo root (Android only, no iOS, web or desktop). Use `reference_main.dart` as the starting point.
2. FIRST, set up GitHub Actions: add `.github/workflows/build-apk.yml`. On every push and on manual run it builds a release APK (use the subosito/flutter-action on the stable channel and Java 17). It uploads the APK as an artifact AND publishes or updates a GitHub Release called "latest" with the APK attached, so the owner can download and install it from their phone. Check that the run passes and fix failures. Do this before anything else so the owner can install early builds.
3. Own songs: let the user pick audio files from their phone. Check the CURRENT documentation of any picker package before using it, because file_picker changed its API recently. Port the BPM detection from the web prototype to Dart (run it off the UI thread for big files). Add tap tempo, half and double speed buttons, plus and minus 1 BPM, and beat-offset sync.
4. Replace the placeholder rectangles with real pixel-art sprite sheets for Darkslide, Beatbreaka and DJ Danny, then Kickback and CEO Sollidd.
5. Polish: smooth animation on low-end phones, handle the app going to the background, a queue of picked songs, lock-screen controls.
6. Play Store prep, last: app icon and adaptive icon, application id `com.sollidd.pixeltune`, release signing through GitHub secrets, an AAB build in the workflow, a short privacy policy draft (the app collects no data and makes no network calls), and store listing text. Never invent keys or secrets. Tell the owner in simple steps what they need to do themselves. New personal Google Play accounts must run a closed test with at least 12 testers for 14 days before applying for production access.

## Rules
- Plain, short language. The owner is on a phone.
- Work in small steps. After each step say what changed and how to test it (install the latest APK from the Releases page).
- No ads, tracking, accounts or network calls. Do not bundle copyrighted music. The demo beat is synthesized.
- If something cannot be done in this environment (for example, blocked network access), say so plainly and use the GitHub Actions route instead.
- Keep a short `CHANGELOG.md`. Split the code into several files under `lib/` as it grows.
