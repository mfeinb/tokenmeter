# Tokenmeter

A macOS menu bar app that shows your Claude Code token usage in real time.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)

## What it shows

Click the menu bar icon to see:
- **Current session** — output, input, and cache tokens for the active Claude Code session
- **Today** — all tokens used today, with progress bar if you set a daily limit
- **This month** — monthly totals with progress bar and remaining count

The icon turns yellow → orange → red as you approach your configured limit.

## Installation

### Option A — Build from source (Xcode required)

```
git clone https://github.com/feinberg/tokenmeter
cd tokenmeter
open Tokenmeter.xcodeproj
```

Then in Xcode: **Product → Run** (for development) or **Product → Archive** (to get a distributable `.app`).

### Option B — Download release

Download `Tokenmeter.zip` from [Releases](../../releases), unzip, and drag `Tokenmeter.app` to `/Applications`.

On first launch, right-click → Open to bypass Gatekeeper (the app is not notarized).

## Setup

1. Launch the app — the hexagon icon appears in the menu bar
2. Click the icon → gear → **Settings**
3. Set your **monthly token limit** (check your Claude plan for the limit)
4. Choose which thresholds trigger a notification (75%, 90%, 95%)

## How it works

Reads `~/.claude/projects/**/*.jsonl` — the same conversation files Claude Code writes locally. No network requests, no API calls.

## Requirements

- macOS 14 (Sonoma) or later
- Claude Code installed and used at least once
