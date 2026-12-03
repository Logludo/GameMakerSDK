# LogLudo GameMaker SDK

Lightweight, pure-GML telemetry for GameMaker. Built to give you clear player insights without bloating your project or collecting player PII.

## Why LogLudo?
* **Zero PII by design:** No IP addresses, no device fingerprinting, and no persistent user IDs. Events rely on anonymous session context (like `days_since_install` and sticky A/B buckets `1–10`), keeping your game GDPR, CCPA, and COPPA exempt out of the box.
* **100% Pure GML:** No native DLLs, `.so` files, or platform-specific wrappers to maintain. Works anywhere GameMaker exports.
* **Tiny footprint:** Batches events quietly in the background so your frame pacing stays untouched.

## Installation

1. Grab the latest `LogLudoSDK.yymps` from the [Releases](https://github.com/Logludo/GameMakerSDK/releases) tab (or clone this repo to inspect the demo project).
2. In GameMaker, go to **Tools → Import Local Package** and select `LogLudoSDK.yymps`.
3. Import `obj_LOGLUDO` and `scr_LOGLUDO` into your project.

## Documentation

Check out the [Official Documentation](https://docs.logludo.com/gamemaker/)!
