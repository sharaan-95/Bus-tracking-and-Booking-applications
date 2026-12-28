# Bus India (Phases 1 and 2)
All bus, fare and position data is **demo data**. Without a server URL, bookings stay on the phone.

## Build the APK
Needs Flutter and the Android SDK (`flutter doctor`). In this folder:

    flutter create . --platforms=android --org com.example
    rm -rf test
    cp .env.example .env
    flutter pub get

In `android/app/src/main/AndroidManifest.xml` add above `<application`:

    <uses-permission android:name="android.permission.INTERNET"/>

For a plain `http://` laptop server, also add `android:usesCleartextTraffic="true"` inside the `<application` tag.

    flutter build apk --release --dart-define-from-file=.env

APK: `build/app/outputs/flutter-apk/app-release.apk`. It uses the debug signing key, so set up your own key before publishing.

## Optional tracking server
`GET {url}/api/buses/{busId}/location` returns `{"progress": 0.4}`. If unreachable, the app simulates.

## Remaining phases
3. GPS feed from buses and a map view.
4. Payment gateway, with secret keys on the server only.

## Run the server (Node 20.6+)
    cd server
    cp .env.example .env    # fill in two long random strings
    node --env-file=.env server.js

In the app's Settings, save `http://<laptop-ip>:3000` (same Wi-Fi), then register. Apply the cleartext change above first.

Send a test position (bus ID format: From-To-number, e.g. Coimbatore-Chennai-0):

    curl -X POST http://localhost:3000/api/buses/Coimbatore-Chennai-0/location -H "x-driver-key: YOUR_KEY" -d '{"progress":0.4}'

This is for local testing. Before public hosting add HTTPS, rate limits, a real database and server-side fares.
