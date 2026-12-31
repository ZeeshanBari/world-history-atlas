# World History Atlas for iPhone and iPad

A small Swift app that shows `../index.html` from its own files, so the atlas works with no network.

- **Offline:** the page, the fonts and all history are in the app. Only Wikipedia and other source pages need the network.
- **New atlas builds:** at each start the app looks for a newer `index.html` on the public page. It shows it at the next start. If that page does not start, the app goes back to its own copy.
- **Progress:** the app keeps a second copy of the review list and settings, which is part of the iPhone backup.
- **Voice:** Listen uses the best English voice on the phone.

`Web/app.css` and `Web/app.js` are what the app adds to the page. Do not put app changes into `index.html`.

## Build

`brew install xcodegen && cd ios && xcodegen && open HistoryAtlas.xcodeproj`. It needs iOS 17.5 or later.

## TestFlight

Each push that changes `ios/` runs `.github/workflows/ios.yml`: tests in a simulator, then an upload to TestFlight, unless a test really failed. If the Mac was too busy to test, the run shows a warning and still uploads. The upload needs three repository secrets from an App Store Connect team key with the Admin role: `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_PRIVATE_KEY` (the full text of the `.p8` file). The app record must exist in App Store Connect with the bundle ID `com.zeeshanbari.historyatlas`.
