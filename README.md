# Power Dashboard

A battery capsule for the Omarchy bar and a panel that shows charge, battery health and what keeps the machine busy. It is derived from the built-in `omarchy.power` and replaces it while enabled.

![Battery icon: with the percentage, charging, low, and without the number](screenshots/icon.png)

The capsule fills with the charge level and the number is cut out of it, so it stays readable at any level. A bolt shows while charging, and it turns red at 20% or below on battery.

![Preview](preview.png)

- **Charge ring** with the charge limit marked on it, time left and power draw
- **Battery health**: capacity now against new, a verdict, and charge cycles
- **History** of the last 24 hours, with screen-on time
- **Busiest apps** by CPU use (screen and GPU power are not included)
- **Charge limit**, one-time top-up and **power profile**
- English and Indonesian

## Install

    omarchy plugin add https://github.com/rafaelnuansa/omarchy-power.git --enable

## Use

Click the battery to open the panel. Right-click it to show or hide the percentage. The arrow keys and `Enter` work in the panel.

The widget is hidden on machines without a battery. On short screens the list of busy apps is left out. Details that a battery does not report are left out too.

## Permissions

Reads `/sys/class/power_supply`, Omarchy's battery history (`~/.local/state/omarchy/battery/usage.json`) and, while the panel is open, the process list through `top`. The charge limit and power profile are changed only when you use their controls, through Omarchy's own `omarchy-battery-limit` and `omarchy-powerprofiles-set`. It makes no web requests.

## Dependencies

Omarchy 4.6+, `upower`, `power-profiles-daemon`, `procps-ng`. A charge limit needs a laptop that supports it.

## Test

    node test.js

## Remove

    omarchy plugin remove rafael.power

## Credits

Based on the Omarchy power plugin (MIT). The capsule's look is inspired by One UI and [end-4's dotfiles](https://github.com/end-4/dots-hyprland); no code was taken from them.
