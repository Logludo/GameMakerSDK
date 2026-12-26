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
4. Open `scripts/scr_LOGLUDO/scr_LOGLUDO.gml` and set `global.logludo_settings.game_ID = "YOUR_GAME_ID_HERE";`.

## Key Features

- **Automatic Session & Crash Tracking**: `session_start`, `session_end` (with bundled aggregates), `scene_exit`, 10-second `performance` pings, and `exception_unhandled_handler` crash recovery.
- **Scenelytics™ 2D & UI**: `track_path()`, `start_link()` / `get_link()` / `clear_link()`, `Ctrl+Shift+F9` / `F10` room captures, and UI tracking (`track_ui`, `track_ui_rect`, `track_ui_instance`, `track_ui_impression`, `track_ui_miss`).
- **Funnels, Experiments & Aggregators**: `funnel_step()`, `funnel_dropoff()`, `experiment()`, `when_experiments_ready()`, and `aggregate_add()` / `aggregate_pop()` / `aggregate_get_all()`.
- **PlayLytics™ Playtest Exports**: Set `global.logludo_settings.playtest_mode = true` (or call `logludo_enable_playlytics(opts)`) to mount the `F8` in-game feedback overlay.

## Documentation

Check out the [Official Documentation](https://docs.logludo.com/gamemaker/)!
