# Tide Bottle

English · [简体中文](README.zh-CN.md)

A tiny fish lives in a glass bottle on your Mac. Stay in a work app and the water falls. Spend time in an app you marked as distracting and it slowly rises. At the third mark, your fish jumps. Stay until the bottle fills and it keeps leaping through the spray.

![Three Tide Bottle pets in motion: a puffer swimming with the tide, a goldfish jumping from a full bottle, and a ray playing with bubbles](docs/media/tide-bottle.gif)

[Download for macOS](https://github.com/ZhouYang0694/tide-bottle/releases/latest) · [English user guide](docs/guide.en.md)

## Get started

1. Download the **macOS universal ZIP** from the release, unzip it and move the app to **Applications**. The same download runs on Apple silicon and Intel Macs with macOS 13 or later.
2. Open the app. A glass bottle appears in the bottom-right corner and plays a short tide cycle. Drag the glass to move it. Double-click it to open settings.
3. In **Work profiles**, choose **Add manually → Whole app**. Put an app you work in, such as ChatGPT, on the **Allowlist**. Its windows now lower the water. A whole-app rule needs only the app name.

The app uses a local ad hoc signature. Apple has not notarized this build. If macOS asks you to review the first launch, follow [Apple’s guide to opening Mac apps](https://support.apple.com/en-us/102445).

## Decide what moves the tide

| In the current profile | What happens | Example |
| --- | --- | --- |
| Allowlist | The water gradually falls | Work in any window of the ChatGPT app |
| Blocklist | The water gradually rises | Watch Apple TV |
| Unlisted | Hold steady, rise or ebb. The default is hold. | Leave new apps and sites unclassified |

Add a rule by hand, or switch to a window and choose **Add from window** in the bottle’s menu. Save the whole app, just that open window, a keyword from its title, or the website domain in Safari or Google Chrome. When the same target is already on the other list, the app asks before moving it.

**Everyday work**, **Writing** and **Development** are editable starting points. Create a blank profile or copy the current one. A browser window can count as work for one task and distraction for another. The water stays at its current level when you switch.

![English Work profiles settings with the active profile, both lists and the unlisted action](docs/media/work-profiles-en.png)

## Make the bottle yours

- **Mix the glass and the fish.** Pair any of three bottle shapes with the cloud puffer, calico goldfish or pudding ray. You can also import a transparent PNG or WebP and adjust the bottle height.
- **Set your own pace.** Drag a slider or type a whole-second duration, such as `90`, `1:30` or `1m 30s`. At the default pace the three marks arrive after 2, 5 and 8 minutes. Overflow begins at 10 minutes. Each mark flashes, with an optional water-drop or glass sound.
- **Let the fish play.** Play mode pauses window detection and the tide while the fish chases bubbles. Return to work at the same water level. For a short pause, use the five-minute break.
- **Choose your language.** The app follows macOS by default. Choose **Bottle & fish → App language** to select English or 简体中文, then quit and reopen the app. Your own profile names, title keywords and rules carry over.

![English appearance settings showing the selected round-bottom jar and calico goldfish, bottle height and app language](docs/media/appearance-en.png)

## Privacy and accessibility

Tide Bottle works offline. Your rules, water level, settings, imported fish and the latest correctable rising session stay on your Mac. Whole-app rules work immediately. To recognize window titles and supported browser domains, turn on **Read window titles and websites** and grant **Accessibility** access in System Settings. Only title keywords you choose to save become part of your rules.

The pet respects **Reduce Motion**. At high tide it shows a still splash, and play mode shows a still fish and bubble. The settings window uses Liquid Glass on macOS 26 and later and system materials on earlier supported releases.

## Build from source

On a Mac, install Xcode or Apple’s Command Line Tools with the **macOS 26 SDK or newer**, then run this from the repository root.

```sh
./build.sh
```

The script runs the rule, timing, profile, overflow and language checks in English and Simplified Chinese, then produces the universal `桌角潮汐瓶.app` alongside the script. The build uses Apple’s tools and the artwork included in this repository.
