# QuickTranslate

**English** · [Українська](README.uk.md)

<img src="docs/icon.png" width="96" align="right" alt="QuickTranslate icon">

A tiny macOS menu bar translator. Press a shortcut, type, and the translation shows up as you type. It uses Apple's built-in translation with the languages you have downloaded, so everything stays on your Mac.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/panel-dark.png">
    <img src="docs/panel.png" width="440" alt="QuickTranslate panel">
  </picture>
</p>
<p align="center">
  <img src="docs/menu.png" width="300" alt="QuickTranslate menu">
</p>

- **One shortcut** opens a small Liquid Glass panel under the menu bar icon. The shortcut is ⌃⌥T by default and you can change it to any combination you like.
- **Live translation** while you type, by Apple's Translation framework.
- **On-device only.** The app lists just the languages you downloaded in System Settings and translates offline with them.
- **Detect Language** for the text you type, or pick the language yourself. ⇄ swaps the languages.
- **↩ copies the translation** and closes the panel, so you can paste it right away. Closing after copying can be turned off.
- **✕ clears the text**, ⌘Z brings it back.
- **The panel grows with the text** and starts as small as one line.
- **Lightweight.** Native Swift, no dependencies, about 13 MB of memory and 0% CPU when idle. No Accessibility or Input Monitoring permissions.

Requires macOS 26.4 or later on Apple Silicon.

## Install

Download `QuickTranslate.zip` from [Releases](../../releases), unzip it and move `QuickTranslate.app` to Applications.

The app is not notarized by Apple, so macOS blocks it on first launch. Open **System Settings → Privacy & Security** and click **Open Anyway**, or run:

```bash
xattr -dr com.apple.quarantine /Applications/QuickTranslate.app
```

## Add languages

QuickTranslate shows only the languages downloaded for on-device translation. To add one, open **System Settings → General → Language & Region**, click **Translation Languages…** at the bottom and download the language. The **Download More Languages…** item at the end of the panel's language lists opens the same settings.

## Usage

QuickTranslate lives in the menu bar as a translate icon <img src="docs/menubar-icon.png" height="22" alt="menu bar icon" align="absmiddle">.

| Action | Result |
|---|---|
| Press the shortcut (⌃⌥T by default) or click the icon | Open / close the panel |
| Type | The translation appears below |
| ↩ | Copy the translation (and close the panel, if **Close After Copying** is on) |
| ⇧↩ | New line |
| ✕ / ⌘Z | Clear the text / bring it back |
| Esc or click outside | Close the panel |
| Right-click the icon | Menu: change shortcut, close after copying, download languages, launch at login |

**Changing the shortcut:** right-click the icon → **Change Shortcut…** and press the new combination. It needs ⌃, ⌥ or ⌘ plus a key, or an F-key on its own.

## Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```bash
bash build.sh            # build/QuickTranslate.app
bash build.sh install    # build, copy to /Applications and launch
bash build.sh dist       # build/QuickTranslate.zip to share
```

## How it works

QuickTranslate calls Apple's Translation framework through `TranslationSession(installedSource:target:preferredStrategy:)` with the `lowLatency` strategy. That strategy uses only the on-device models from **Translation Languages**. `LanguageAvailability` with the same strategy tells which languages are downloaded. The language of the typed text is detected with `NLLanguageRecognizer`.

The panel is a non-activating `NSPanel` with an `NSGlassEffectView`, so it takes keyboard focus without pulling focus away from the app you were in. The translation session is created when the panel opens and released when it closes. The global shortcut uses Carbon `RegisterEventHotKey`, which needs no special permissions.

The app icon is drawn by `Tools/make-icon.swift` during the build.

## Why isn't it notarized?

Notarization needs a paid Apple Developer account ($99 a year), and QuickTranslate is a free hobby project, so the release is only ad-hoc signed. That is why macOS asks you to confirm the first launch.

If you'd rather not trust a downloaded binary, the whole app is about 1,000 lines of Swift with no dependencies. Read it and build it yourself with `bash build.sh install`: an app you build on your own Mac opens without any warning. The SHA-256 of the release zip is listed in the release notes.

## License

[MIT](LICENSE)
