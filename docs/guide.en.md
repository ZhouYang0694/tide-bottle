# Using Tide Bottle

[English overview](../README.md) · [中文使用指南](../使用说明.md)

## Your first tide

Unzip the macOS download, move the app into **Applications** and open it. The round-bottom bottle and calico goldfish start at the bottom right of the desktop. The first launch plays an accelerated tide cycle for about 35 seconds, then restores the real water level. Replay it any time with **Preview a tide cycle** in the bottle’s menu.

Drag the glass to move it. Double-click for settings, or right-click for the same shortcuts as the menu bar icon. The app remembers your pet’s position and height. **Move to the bottom-right corner** puts it back in reach.

## Build a work profile

Each profile has an allowlist, a blocklist and an action for all other windows. An allowlisted window lowers the tide. A blocklisted one raises it. Unlisted windows hold the level by default. For example, in **Everyday work**, Notes and TextEdit lower the tide, and Chess and Apple TV raise it.

To create a task, open **Work profiles → New profile…**. Enter a name and choose whether to copy the current rules. **Create and switch** opens the new profile. Use the menu beside the active profile to rename or delete it. The **Writing** preset starts with Pages, Notes and TextEdit on the allowlist. **Development** includes Xcode, Visual Studio Code and Terminal.

For two projects in the same browser, leave the browser itself unlisted. In profile A, allowlist the first project window. Switch to profile B and blocklist that same window, then allowlist the second one. Switching profiles preserves the water level. Each task keeps its own rules.

## Add an app, window, title or website

Use **Add manually** to choose a running app. **Browse…** also lets you select one that is closed. To start from a real window, switch to it, open the bottle’s menu and choose **Add from window…**.

| Match | What the rule follows |
| --- | --- |
| Whole app | Every window of the selected app. Choose this for a desktop app such as ChatGPT. A keyword is optional. |
| This window | One open macOS window, even after its title changes. Its rule expires when the window closes. Tabs in that same browser window share its identity. |
| Title contains | A word or phrase in a title. Detection prefills the current title. Shorten it to match future windows with similar titles. |
| Website domain | A domain and its subdomains, in Safari and Google Chrome. Paste a domain or URL. |

When multiple rules match, a **whole-app** rule takes priority, followed by **this window**, **title contains**, then **website domain**. Within a profile, saving the same target to the opposite list asks for confirmation. **Cancel** leaves the existing rule in place.

Whole-app matching works on first launch. For titles and browser domains, enable **Read window titles and websites**, then allow Tide Bottle in **System Settings → Privacy & Security → Accessibility**. Without that access, a temporary window rule can expire when its window leaves the visible desktop. The app processes detections locally. Only title keywords you explicitly save enter the rule list.

## Time the tide and reminders

Under **Tide & reminders**, adjust **Low tide to the third mark** and **Ebb by one mark** separately. Drag the sliders, or enter a duration and press Return or Tab. The minimum is one whole second. The slider starts at one second to one hour and extends when you enter a longer duration. Valid inputs include `90`, `1:30` and `1m 30s`.

At the default pace, a continuous rise from low tide reaches the first mark after 2 minutes, the second after 5 and the third after 8. It takes another 2 minutes to reach the brim. Ebbing takes 2 minutes per interval, including the distance from the brim back to the third mark. A shallow pool always remains for the fish.

Each marked crossing flashes three times. You can choose **Silent**, **Water drop** or **Glass chime** and preview the sound. When jumps are enabled the fish leaps once at the third mark, and repeatedly while the bottle stays full. With jumps off, the full bottle still splashes. macOS **Reduce Motion** replaces these effects with a still high-tide cue.

Use **Count as work** to reclassify the most recent rising session and recalculate the water level. **Take a 5-minute break** pauses the timer and can end early. The timer also pauses during screen lock, display or system sleep, and while the app is closed.

## Let the fish play

Choose **Enter play mode** from the sidebar, the bottle or the menu bar. The fish chases bubbles and pops them into stars. Window detection, tide timing and mark reminders pause. **Back to work** resumes the previous task at its saved water level. You can also choose a different work profile. Tide Bottle remembers play mode if you quit and reopen it.

## Change the glass, fish and language

Open **Bottle & fish** to pair any of the three bottle shapes with the cloud puffer, calico goldfish or pudding ray. **Import a fish…** accepts PNG or WebP. Use a transparent background to show the silhouette. The height slider ranges from 84 to 230 points.

**App language** follows macOS by default. Choose **English** or **简体中文**, quit the app from its menu, then reopen it. Factory labels follow the new language. Names and keywords you typed stay as you wrote them.

For the download, first-launch guidance and build requirements, see the [project overview](../README.md).
