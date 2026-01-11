# Smart home usage tracking contracts

## Summary

This pull request introduces two Clarity smart contracts that record how people actually interact with their smart-home devices:

- A frustration tracker for repeated voice-command attempts.
- A laziness tipping-point tracker that compares app usage to physical button presses.

Together, they turn everyday "Alexa, ALEXA, ALEXA!" moments and app-vs-switch decisions into measurable on-chain data.

## Changes

- Added `contracts/voice-command-frustration-threshold.clar`
  - Records individual voice-command sessions with:
    - Device identifier
    - Number of wake-word attempts
    - Whether the session ultimately succeeded
  - Maintains per-user aggregates:
    - Total number of sessions
    - Total attempts across all sessions
    - Maximum attempts seen in any single session
  - Exposes read-only views for:
    - Fetching a specific session by id
    - Fetching raw per-user stats
    - Computing the users average attempts per session
    - Fetching the maximum attempts ever recorded for a user

- Added `contracts/app-vs-physical-button-laziness-tipping-point.clar`
  - Tracks, per user and device:
    - App-based interactions
    - Physical button/switch interactions
  - Exposes read-only views for:
    - Raw app/physical counters
    - Total interactions
    - A laziness index (percentage of interactions via app)

## Design notes

- Both contracts are self-contained:
  - No cross-contract calls
  - No trait usage
- Storage is intentionally simple:
  - Per-session records for detailed inspection
  - Per-user (and per-user/per-device) aggregates for cheap queries
- All user identity comes from `tx-sender` so no additional authentication layer is required.

## Validation

- Ran `clarinet check` to validate contract syntax and type safety.
- Addressed all reported errors; remaining items are warnings related to untrusted input, which is expected because callers supply device identifiers directly.

## Deployment / usage notes

- Deploy the contracts to the desired Stacks network using your usual Clarinet or deployment workflow.
- Off-chain tools (analytics dashboards, scripts, etc.) can:
  - Periodically scan new sessions and usage counters.
  - Compute higher-level metrics such as frustration distributions or laziness thresholds.
  - Feed insights back into product decisions (e.g., when to simplify voice commands or redesign the app UI).