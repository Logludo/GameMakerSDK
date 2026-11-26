# LogLudo GameMaker SDK (`LogLudo/GameMakerSDK`)

> **Repository**: `LogLudo/GameMakerSDK`  
> **Target Engine**: GameMaker Studio 2.3+  
> **Language**: GameMaker Language (GML)  
> **Core Script**: `scripts/scr_LOGLUDO/scr_LOGLUDO.gml`  

---

## 1. Overview & Architectural Principles

The `GameMakerSDK` repository contains the native GameMaker Studio 2.3+ client library for LogLudo. Designed from the ground up for high-performance indie and commercial games, the SDK adheres to three non-negotiable performance principles:

1. **Zero Frame Drops**: Telemetry writes must never interrupt game step events, draw events, or physics loops.
2. **Asynchronous Non-Blocking HTTP**: Network requests use GameMaker's asynchronous HTTP events (`http_post_string`), with automatic request queuing.
3. **Resilient Offline Buffering**: Events generated while offline or during packet loss are buffered in memory and persisted locally with an LRU cap, preventing memory leaks and data loss.

---

## 2. Architecture & Event Pipeline

```mermaid
graph TD
    subgraph GameLoop["GameMaker Engine Runtime"]
        GameEvents["Game Logic (Player Move, Death, Level Complete)"]
        TrackCall["logludo_track(category, action, payload)"]
        Buffer["In-Memory Event Queue"]
        FlushTrigger{"Flush Check (Size >= 50 or Time >= 30s)"}
    end

    subgraph AsyncNetwork["Asynchronous Network Engine"]
        BatchSerializer["JSON Serializer"]
        AsyncHTTP["http_post_string() Async Call"]
        AsyncEvent["Async HTTP Callback Event (ev_http)"]
    end

    subgraph EdgeAPI["LogLudo Cloudflare Gateway"]
        APIGateway["POST https://api.logludo.com/v0/events"]
    end

    GameEvents --> TrackCall
    TrackCall --> Buffer
    Buffer --> FlushTrigger

    FlushTrigger -->|"Threshold Reached"| BatchSerializer
    BatchSerializer --> AsyncHTTP
    AsyncHTTP --> APIGateway

    APIGateway -->|"HTTP 202 (batch_queued)"| AsyncEvent
    AsyncEvent -->|"Clear Buffer on Success"| Buffer
```

---

## 3. Core Capabilities

### 3.1. Telemetry Tracking
- **Automatic Session Tracking**: Dispatches `session_start` with client OS and resolution; records `session_end` on game exit.
- **Categorized Event Telemetry**: Dispatches strictly validated categories (`session_start`, `session_end`, `error`, `progression`, `monetization`, `gameplay`, `design`, `performance`).
- **Spatial Coordinates**: Tracks player `(x, y)` position and `recentPath` histories for Scenelytics visualizations.

### 3.2. Scenelytics Room Capture
- Automatically captures room layouts, camera views, and tile coordinates.
- Encodes surface buffers to Base64 and transmits them asynchronously to `api.logludo.com/v0/capture`.
- Enables heatmap and path visualization directly overlaying the game's actual graphical environments.

### 3.3. Unhandled Exception & Crash Capture
- Hooks into GameMaker's `exception_unhandled_handler`.
- Captures stack traces, room name, active instance count, and hardware state, dispatching an immediate emergency payload before the application terminates.

---

## 4. Quickstart Integration

### Initialization (e.g. in `obj_logludo_init` Create Event):
```gml
// Initialize LogLudo SDK with your Game ID and API Key
logludo_init("your_game_id", "your_public_api_key", {
    game_version: "1.0.0",
    enable_scenelytics: true,
    batch_size: 50,
    flush_interval_seconds: 30
});
```

### Tracking Custom Events:
```gml
// Track gameplay progression
logludo_track("progression", "level_complete", {
    level_id: "world_1_stage_3",
    score: 14500,
    time_taken_seconds: 142
});

// Track Funnel Progression steps (automatically guarded once-per-user without identifying the player):
LOGLUDO.funnel_step("tutorial_complete_aXz1");

// Or optionally attach extra contextual metrics:
LOGLUDO.funnel_step("tutorial_complete_aXz1", {
    duration_sec: 42,
    attempts: 1
});

// Track player death with coordinates for Scenelytics
logludo_track("gameplay", "player_death", {
    hazard: "lava_pit",
    x: x,
    y: y,
    room_name: room_get_name(room)
});
```

---

## 5. Directory Structure

```text
GameMakerSDK/
├── scripts/
│   └── scr_LOGLUDO/
│       ├── scr_LOGLUDO.gml    # Primary GML SDK implementation
│       └── scr_LOGLUDO.yy     # GameMaker asset metadata
├── objects/                   # Optional drop-in controller objects
├── docs/
│   └── README.md              # This repository documentation
└── Logludo SDK.yyp            # GameMaker Studio 2.3+ project manifest
```
