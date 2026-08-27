# System Hardware Monitor

A cross-platform, 3-tier system that reads live CPU and RAM usage directly from Windows via native OS APIs and streams it to a mobile app over the local network.

Instead of opening Task Manager, this pulls hardware telemetry from a low-level C engine, bridges it through a Java server, and displays it live on a Flutter mobile app.

![App screenshot](./screenshot.jpeg)

## Architecture

```
┌─────────────────┐        stdout         ┌──────────────────┐        HTTP           ┌─────────────────┐
│   C Engine      │  ── JSON per line ──  │   Java Server    │  ── GET /api/stats─▶  │  Flutter App   │
│  (Windows API)  │                       │  (ProcessBuilder │                       │  (Android/iOS)  │
│                 │                       │   + HttpServer)  │                       │                 │
│ GetSystemTimes  │                       │                  │                       │ Polls every 3s  │
│GlobalMemoryStatus│                      │                  │                       │ Live gauges     │
└─────────────────┘                       └──────────────────┘                       └─────────────────┘
```

**Why this design:** each layer does one job. C is the only layer with direct hardware/OS access, chosen for near-zero overhead when polling system counters. Java owns process lifecycle management and exposes the data over the network via a plain REST endpoint (no external dependencies — built on the JDK's own `HttpServer`). Flutter is the presentation layer, decoupled from both by a simple HTTP/JSON contract, so any client that can make a GET request could consume this API.

## Tech Stack

- **C** — native Windows API calls (`GetSystemTimes`, `GlobalMemoryStatusEx`)
- **Java** — `ProcessBuilder` for inter-process communication, `com.sun.net.httpserver.HttpServer` for the REST API
- **Flutter / Dart** — cross-platform mobile UI, polling-based live updates

## Features

- Real-time CPU usage, computed from OS-level tick deltas (not cumulative)
- Real-time RAM usage (used/total in MB, plus percentage)
- Auto-refreshing dashboard (every 3 seconds) with manual refresh and pull-to-refresh
- Color-coded status thresholds (green / orange / red)
- Graceful error screen when the server is unreachable, with retry

## Project Structure

```
SystemHardwareMonitor/
├── c-engine/
│   └── monitor.c            # Polls CPU + RAM, prints JSON to stdout
├── java-server/
│   └── SystemMonitorServer.java   # Launches monitor.exe, serves /api/stats over HTTP
└── flutter_app/
    └── lib/
        └── main.dart         # Mobile dashboard UI
```

## Setup & Run

### Prerequisites
- Windows machine (the C engine uses Windows-only APIs)
- MinGW-w64 (or MSVC) for compiling C
- JDK 11+ for the Java server
- Flutter SDK + an Android device (USB debugging enabled) or emulator
- Laptop and phone on the same Wi-Fi network

### 1. Build the C engine
```powershell
cd c-engine
gcc monitor.c -o monitor.exe
```

### 2. Run the Java server
```powershell
cd java-server
javac --add-modules jdk.httpserver SystemMonitorServer.java
java --add-modules jdk.httpserver SystemMonitorServer
```
This launches `monitor.exe` internally and serves the latest reading at:
```
http://localhost:8080/api/stats
```

### 3. Configure and run the Flutter app
Find your laptop's local IP:
```powershell
ipconfig
```
Set it in `flutter_app/lib/main.dart`:
```dart
const String laptopIp = 'YOUR_LAPTOP_IP'; // e.g. 192.168.1.23
```
Then, with your phone connected:
```powershell
cd flutter_app
flutter run
```

## API

`GET /api/stats`

```json
{
  "cpu_percent": 23.30,
  "ram_used_mb": 10692,
  "ram_total_mb": 11975,
  "ram_percent": 89.00
}
```

## Known Limitations / Future Improvements

- Server IP is currently hardcoded in the Flutter app — a settings screen for entering it at runtime would remove the need to rebuild when switching networks
- Windows-only, due to the C engine's direct use of the Windows API — a Linux/macOS engine would need `/proc` parsing or platform-specific equivalents
- No historical data — a rolling chart of CPU/RAM over time would be a natural next feature
- No authentication on the HTTP endpoint — fine for a local trusted network, not suitable for exposure beyond that

## What This Project Demonstrates

- Inter-process communication between C and Java (`ProcessBuilder`, stdout streaming)
- Native OS API usage for hardware-level telemetry
- A REST API built with zero external dependencies
- A cross-platform mobile client consuming a custom backend over a local network