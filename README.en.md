# SolarLocal

[Deutsch](README.md) · **English**

[![Android](https://img.shields.io/badge/Android-176B47)](#install-on-android) [![Windows](https://img.shields.io/badge/Windows-1266AA)](#desktop-and-development) [![Linux](https://img.shields.io/badge/Linux-394457)](#desktop-and-development)

Monitor your solar installation on Android, Windows or Linux. See how much power your panels produce, what your home uses, how much charge is left in your battery and whether you’re importing or exporting electricity. SolarLocal reads measurements over your home network and stores them on your device. Monitoring needs no account, internet connection or cloud service.

## Install on Android

- **Have an invitation?** [Join the internal test on Google Play](https://play.google.com/apps/internaltest/4700453730394020606). Open the link with the Google account invited to the test, opt in and follow the Play Store installation link. The link alone does not grant access.
- **No invitation?** [Download the Solaranlage Dev APK](https://github.com/TKlerx/solar-local/releases/download/dev-latest/solar-local-dev.apk) · [SHA-256 checksum](https://github.com/TKlerx/solar-local/releases/download/dev-latest/solar-local-dev.apk.sha256) · [Build and commit](https://github.com/TKlerx/solar-local/releases/tag/dev-latest)

The development build has a purple DEV icon. It may be unstable and keeps its settings and data separate from the Play and Preview apps. To update Dev, install the new APK over the existing Dev app without uninstalling it first.

| Energy flow | Demo | History |
| :---: | :---: | :---: |
| ![Energy flow dashboard](docs/play/dashboard.png) | ![App in demo mode](docs/play/demo.png) | ![Locally recorded readings](docs/play/history.png) |

Android screenshots with simulated readings.

## Compatibility

| Inverter | Local connection | Tested with |
| --- | --- | --- |
| RCT Power Storage DC/AC and Power Inverter | TCP 8899 | Reference simulator, not validated per model and firmware |
| Huawei SUN2000 via EMMA | Modbus TCP, usually port 502 | Physical EMMA-A02 with two SUN2000 inverters and a SCharger |
| Huawei SUN2000 directly or via WLAN/FE Smart Dongle | Modbus TCP | Simulator. Available readings depend on the model, firmware and meter. |

## Connect your inverter

1. Connect your phone or computer to the same home network as your inverter. Check the [setup guide for RCT Power, Huawei SUN2000 and EMMA](docs/supported-inverters.md) for model-specific requirements. Huawei and wallbox support are experimental.
2. Select **Find inverter**. If your inverter doesn’t appear, find its local IPv4 address in your router’s device list and select **Enter IP address**.
3. Choose **Connect and save** to test and save the connection. To explore without hardware, choose **View demo** instead.

The dashboard refreshes every 30 seconds by default while open. Moving dots show the direction of power flow. If the connection drops, the dots stop and the last saved readings remain visible.

## History and privacy

**History** shows locally recorded measurements, even offline. Export them as CSV for analysis or use the backup option in settings to restore readings and display preferences on another device. The app does not import earlier readings from the inverter’s logger.

Optional Android background measurements run roughly every 15 minutes. Android may delay them. This feature needs precise location access set to **Allow all the time** so the app can check the Wi-Fi network and access point before connecting. It skips measurements if it cannot confirm the saved access point. **Background sampling help** below the switch explains the required Android location and battery settings. The dashboard and settings warn you if access is missing or the phone uses an unconfirmed access point on your home Wi-Fi. See the [privacy policy](PRIVACY.md).

## Desktop and development

- **Windows:** Extract the entire `Solaranlage-Windows-x64` archive from a successful Windows validation run and open `Solaranlage.exe`.
- **Linux:** Extract the x86-64 package and run `./solaranlage`. Keep the `lib` and `data` directories alongside the executable.

For build instructions, diagnostics, integration tests and licensing, see the [full German documentation](README.md).
