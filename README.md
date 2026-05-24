# AirPodsBatteryTracker

AirPodsBatteryTracker is an experimental SwiftUI iOS app created to explore whether a third-party app can detect separate battery percentages for the left AirPod, right AirPod, and charging case.

The initial product idea is to let a user start tracking when both AirPods have different battery levels, then notify them when the two AirPods return to the same percentage.

## Current MVP

- SwiftUI interface with compact battery cards.
- Mock battery provider for the demo tracking flow.
- Manual tracking state and equality detection.
- Local notifications when simulated AirPods become equal.
- English and Spanish localization.
- Bluetooth diagnostics screen for research.

## Bluetooth Research

The app includes an experimental `SystemBatteryDataProvider` that uses only public iOS APIs:

- `CoreBluetooth` to scan for BLE peripherals and inspect public services only after explicit user action.
- Standard Battery Service `0x180F` and Battery Level characteristic `0x2A19`, when a peripheral exposes them.
- `UIDevice` battery only as a reference for the iPhone battery, not as AirPods data.

In testing, AirPods can appear in Bluetooth diagnostics, but they do not reliably expose the standard Battery Service needed to read individual left, right, and case percentages from third-party apps.

The app intentionally does not use private APIs, IOKit hacks, undocumented selectors, or invented battery values.

## Provider Setup

The main product flow stays on mock data by default:

```swift
BatteryProviderFactory.useExperimentalSystemProvider = false
```

The experimental system provider is available for research, but it does not map generic Bluetooth battery data to left/right/case unless real public data allows that distinction.

## Build

Open `AirPodsBatteryTracker.xcodeproj` in Xcode and run the `AirPodsBatteryTracker` scheme on an iPhone or simulator.

No external dependencies are required.
