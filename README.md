# LearnLite Admin (UI)

UI for the LearnLite admin console. It has no backend and no Firebase. Every
page works on in-memory sample data, which resets when the app restarts. Any
email and password signs in.

| Page | What it does |
|---|---|
| Dashboard | Counts for modules, published modules, lessons, verified words, resources and quiz attempts. Also shows learner activity and recent uploads. |
| Modules | Search and filter modules. Publish or unpublish, create, edit (title, description, lessons) and delete. |
| Dictionary | Search entries. Add and edit entries, mark them verified (a source is required), set them back to pending, and hide or restore them. |
| Security | Overview, sessions, administrators and the audit log. |
| Settings | Data source, your session and role, the signed-in email and ID, and sign out. |

The sample words and lessons are placeholders, not real Subanen content.

## Run

```powershell
flutter run -d windows   # or: -d chrome, -d android
```

## Connect a backend later

The screens only use `AdminStore` ([lib/data/admin_store.dart](lib/data/admin_store.dart)).
Sample data lives in [lib/data/sample_data.dart](lib/data/sample_data.dart).
To use a real backend, replace the bodies of the store's load and save
methods. The models in [lib/learnlite/models.dart](lib/learnlite/models.dart)
keep `fromJson` factories for the JSON the original backend returned.

## Test

```powershell
flutter analyze
flutter test
```
