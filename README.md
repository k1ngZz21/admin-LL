# LearnLite Admin

Admin console for LearnLite. Admins sign in with their LearnLite Firebase
account (project `learnlite-f1dd5`). From the console they manage the modules,
lessons and Subanen dictionary stored on the LearnLite server
(`project LL/backend/learnlite_api`).

| Page | What it does |
|---|---|
| Dashboard | Counts for modules, published modules, lessons, verified words, resources and quiz attempts. Also shows learner activity and recent uploads. |
| Modules | Search and filter modules. Publish or unpublish, create, edit (title, description, lessons) and delete. A lesson's quiz and media are kept when you save it. |
| Dictionary | Search entries. Add and edit entries, mark them verified (a source is required), set them back to pending, and hide or restore them. |
| Settings | Server address and status, the signed-in email and UID (with a copy button), and sign out. |

Sign-in checks, in order: Firebase email and password, a verified email
(the screen can resend the verification email), then the server's admin
list. "Forgot password?" sends Firebase's reset email. If the server later
rejects the session, the console returns to sign-in and says why. Lists can
be sorted, and every control works with the keyboard (Tab, Enter, Space).

## 1. Start the LearnLite server with admin routes on

The quickest way is `project LL/backend/start_admin_server.ps1`. It creates
`.venv` if missing and sets the variables below. Add `-Web` when the admin runs
in a browser. Or set them yourself, from `project LL/backend`:

```powershell
$env:FIREBASE_ENABLED = "true"
$env:FIREBASE_PROJECT_ID = "learnlite-f1dd5"
$env:LEARNLITE_LEGACY_ROUTES = "true"            # admin routes are off by default
$env:FIREBASE_ADMIN_UIDS = "<your Firebase UID>" # comma-separated list of admins
# Only when running the admin in a browser (flutter run -d chrome):
# $env:CORS_ORIGINS = "http://localhost:5000"
.venv\Scripts\python -m uvicorn learnlite_api.main:app --host 127.0.0.1 --port 8000
```

The admin account must have a **verified email**. To find your UID, open
Firebase Console > Authentication > Users. You can also sign in to the
console: if your UID is not in the list, the error message says so.

## 2. Run the admin

The LearnLite project's public Web API key is built in as the default, so no
`--dart-define` is needed for the local server. To override it, get the key
from Firebase Console > Project settings > General.

```powershell
flutter run -d windows `
  --dart-define=FIREBASE_API_KEY=<web API key> `
  --dart-define=LEARNLITE_API_BASE_URL=http://127.0.0.1:8000
```

In a browser, use a fixed port, so the server's `CORS_ORIGINS` can allow it.
The default random port (for example `localhost:24150`) changes every run:

```powershell
flutter run -d chrome --web-port 5000 `
  --dart-define=FIREBASE_API_KEY=<web API key> `
  --dart-define=LEARNLITE_API_BASE_URL=http://127.0.0.1:8000
# and on the server: $env:CORS_ORIGINS = "http://localhost:5000"
```

If the page shows `Failed to fetch dynamically imported module:
https://www.gstatic.com/flutter-canvaskit/...`, the browser cannot reach
Google's CDN (an ad blocker, antivirus or network filter). Build with the web
renderer bundled and serve it locally instead:

```powershell
flutter build web --release --no-web-resources-cdn `
  --dart-define=FIREBASE_API_KEY=<web API key> `
  --dart-define=LEARNLITE_API_BASE_URL=http://127.0.0.1:8000
py -3 -m http.server 5000 --bind 127.0.0.1 --directory build\web
```

Debug web builds load several hundred scripts before the app starts, which is
slow from a OneDrive folder. A LearnLite loading screen shows until the app
draws. If startup fails, the error appears on that screen instead of a blank
page. If it stays on "Still loading", check whether the VS Code debugger is
paused or `flutter run` has stopped.

Sign-in calls the Firebase Auth REST API directly. No native Firebase plugin
or `firebase_options.dart` is needed, so the admin runs on Windows, web and
mobile.

## Test

```powershell
flutter analyze
flutter test
```

The tests use a fake Firebase and a fake LearnLite server. They make no
network calls.

## Note on data flow

Edits are saved in the LearnLite **server** database. Phones download
published modules and active dictionary entries from `GET /content/sync`:
automatically when a signed-in learner opens the app (at most every 30
minutes), or with Downloads > **Sync now**. Only **published** modules reach
phones. Unpublishing a module or hiding an entry removes it from phones at
their next sync, and learner progress is kept.
