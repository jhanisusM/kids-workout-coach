# Kids Workout Coach for iPhone

Native SwiftUI. Workout rules are not copied into Swift: at build time
`docs/session-engine.js`, `docs/program.js` and `docs/app.js` go into the app
and run in JavaScriptCore (`bridge.js` is the glue). Adds spoken cues,
haptics, and keeps the screen awake.

```bash
cd ios
xcodebuild -project KidsWorkoutCoach.xcodeproj -scheme KidsWorkoutCoach -destination 'platform=iOS Simulator,name=iPhone 17' test
```

TestFlight: `bash ios/scripts/build-for-transporter.sh TEAM_ID`, then drag
`ios/build/KidsWorkoutCoach.ipa` into Transporter. Bundle id
`io.github.jhanisusm.KidsWorkoutCoach`.

Demos are the GIFs in `docs/moves/` (one folder per extra buddy), bundled into the app.
