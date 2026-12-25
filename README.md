# Food Storage Organizer

A shared shopping list and food storage manager for households, built with Flutter for iPhone and Mac.

Every device keeps a complete local copy of the data, so the app works fully offline. Devices in the same household find each other on the local network and sync directly via WebRTC. There is no server, no cloud and no user account.

> **Status:** Early development. The features below are planned and are being implemented step by step.

## Planned features

- Shared shopping list with categories, quantities and notes
- Food storage with locations, batches and expiration dates
- Move purchased items from the shopping list into storage in one step
- Barcode scanning with product lookup via Open Food Facts
- Suggestions when stock falls below a minimum level
- Overview of food that is about to expire
- Secure device pairing via QR code

## How sync works

1. Devices discover each other via Bonjour (mDNS).
2. They verify each other using signed messages.
3. Changes are exchanged over an encrypted WebRTC data channel.

Changes made offline are merged the next time two devices meet on the same Wi-Fi network.

## Platforms

iOS 15 or later and macOS 12 or later.

## Documentation

The full specification (in German) is located in [`specs`](specs/README.md).