# Web location and compass — Build 08

- Deploy the app over HTTPS; browser geolocation and device-orientation access are permission- and secure-context-sensitive.
- Ask for location only after the user presses the location button. A manual coordinate entry remains available.
- On iOS Safari, the live compass permission request must originate from a user gesture; the UI supplies an explicit activation button when the package reports `permissionRequired`.
- If the browser reports no sensor, denied permission, or insecure context, show the numeric Qibla bearing and a clear unavailable state. Never animate a fabricated heading.
- Desktop browsers and desktop Flutter targets may not have a compass sensor. The numeric bearing remains available without a live dial.

Web SQLite/WASM setup remains a separate requirement described in the main README.
