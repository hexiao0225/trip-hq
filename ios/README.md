# Trip HQ for iPhone

A native SwiftUI app (iOS 17+) over the same bookings as the website. Private to the family through TestFlight, not for the App Store.

- **Trip:** the timeline, trip switcher, per-person filter and up-next card. Finished bookings fold away.
- **Booking page:** big local times, tap to copy the confirmation code, Apple Maps (Google Maps doesn't load in mainland China).
- **Review:** accept or discard bookings read from forwarded emails.
- **Offline:** the last synced copy is kept on the phone. Viewing works with no signal; changes need a connection.

## How it fits together

The app talks to `/api/app/*` on the website (`src/lib/app-api.ts`). Trips, people and the sign-in question all come from `src/lib/config.ts`, so **adding a trip only needs a website deploy, not a new app build**. Signing in stores a token in the Keychain, renewed on every sync.

Responses are decoded strictly: adding fields on the server is safe, but removing or renaming one breaks installed builds.

## Build

`TripHQ.xcodeproj` is generated. After changing `project.yml` or adding files: `cd ios && xcodegen generate`.

## Test

With a local Postgres and `.env.local` set up as in the main README, using `APP_PASSCODE=testdog`:

```bash
npm run db:push
psql "$DATABASE_URL" -f ios/TripHQUITests/sample-data.sql
npx next dev -p 4987
cd ios && xcodebuild test -project TripHQ.xcodeproj -scheme TripHQ -destination 'platform=iOS Simulator,name=iPhone 17'
```

Never point this at the production database: the test adds, edits and deletes bookings.

## Release to TestFlight

1. Raise `CURRENT_PROJECT_VERSION` in `project.yml`, then `xcodegen generate`.
2. Deploy the website first if the API changed.
3. `cd ios && ./tools/testflight.sh`

TestFlight builds stop opening 90 days after upload, so upload a new one before then.
