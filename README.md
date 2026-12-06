# Task Manager — iOS

SwiftUI app for the Task Manager backend (`mohebro/task-manager-backend`).
Same stage 1 as the web UI: log in, list tasks, create a task.

## Stage 1 — what is in

- Xcode project with a shared scheme (`TaskManager`), iOS 17.0+, Xcode 16+.
- Log in with JWT (`POST /auth/login`). The token is stored in the
  Keychain, never in UserDefaults. On launch the token is validated
  with `GET /auth/me`; a 401 drops it and shows the login screen.
- Task list: status filter (all + backlog / todo / doing / review /
  done), pagination (20 per page, "Load more"), pull to refresh.
- Create task: title + status + optional assignee (paste a user UUID).
- API base URL is configurable in the app (login screen -> "Change API
  address", or the ... menu on the task list). Default is
  `http://localhost:8080`. No localhost is hardcoded.
- Unit tests (XCTest, stubbed URLSession — no network, no live backend):
  API client request/response, task decoding, Keychain round-trip,
  base-URL config.
- SwiftLint (`--strict`) and SwiftFormat configs at the repo root.

## Stage 2 — step 2 (this PR)

- `TaskListViewModel` and `CreateTaskViewModel` (`TaskManager/ViewModels`):
  the loading/saving logic moved out of `TaskListView` /
  `CreateTaskView`, which are now thin — they render the ViewModel's
  state and forward actions. Both ViewModels take a `SessionProviding`
  (token + APIClient + signOut); `AppState` conforms, tests use a stub.
- The task operations the ViewModels need are a `TaskService` protocol
  (`TaskManager/Networking`); `APIClient` is the real implementation.
  ViewModel tests stub the service, so the cancellation tests are
  deterministic: on Linux, cancelling a Task does not stop a stubbed
  URLSession request (the response is still delivered), so a
  URLProtocol-based cancellation test cannot tell a working fix from
  a broken one.
- The CancellationError fix: a reload, page load or save that gets
  cancelled (filter changed, form dismissed mid-save) no longer shows
  an error banner — it is not a failure. Covered by unit tests that
  make the stub throw CancellationError and assert no error and
  unchanged state.
- `APIClient` also maps `URLError.cancelled` to `CancellationError`,
  since Task cancellation can arrive that way depending on the
  platform; covered by a client test. Without the mapping the
  ViewModels would show a network error for a cancelled request.
- No behaviour change otherwise: same screens, same requests.

## Stage 2 — step 1 (this PR)

- API client: `GET /tasks/:id`, `PATCH /tasks/:id` (partial fields,
  `clear_assignee`), `DELETE /tasks/:id` (204). A 404 maps to
  `APIError.notFound` so the views can tell "not yours / gone" apart
  from other server errors. No UI yet — the detail / edit / delete
  views come in the next steps.

## Not in stage 1

- No sign-up screen: register with `POST /auth/register` first.
- No task detail / edit / delete, no comments, no changelog — stage 2.
- No user picker for assignee: that needs `GET /users`, which lands
  with the backend seed work (Kian). Until then, paste a user UUID.
- No app icon yet (only an accent color asset).

## Run it

1. Start the backend (`docker compose up` in `task-manager-backend`).
   It listens on port 8080.
2. Open `TaskManager.xcodeproj` in Xcode, pick an iPhone simulator,
   Run. The old Mac cannot build iOS — CI is the reference check
   (see below); Hossein builds and tests on a real iPhone later.
3. If the backend is not on the same machine, set the API address in
   the app to the backend's address, e.g. `http://192.168.1.10:8080`.
4. Log in. Test accounts come from the backend seed
   (`./server seed`, backend PR #12): `ali@test.local`,
   `sara@test.local`, `kian@test.local`, password `test1234`.
   Or register your own user with `POST /auth/register`.

## API contract

Read from the backend on master, not guessed — sources:
`internal/model/task.go`, `internal/model/user.go`,
`internal/handler/auth_handler.go`, `internal/handler/task_handler.go`,
`internal/router/router.go`, `README.md`.

- `POST /auth/login` `{email, password}` -> 200 `{user, token}`;
  wrong credentials -> 401 `{error}`.
- `GET /auth/me` with `Authorization: Bearer <token>` -> 200 user.
- `GET /tasks?status=&limit=&offset=` -> 200 bare array `[task]`,
  oldest first. `status` is one of `backlog, todo, doing, review,
  done`. `limit` 1–100 (default 50 server-side; the app asks for 20),
  `offset` default 0. Invalid values -> 400.
- `POST /tasks` `{title, description, status, assignee_id}` -> 201
  task. `status` defaults to `backlog`; an unknown assignee or an
  empty title -> 400.
- `GET /tasks/:id` -> 200 task; 404 when the task does not exist or
  belongs to another owner.
- `PATCH /tasks/:id` `{title?, description?, status?, assignee_id?,
  clear_assignee?}` -> 200 task. Only the fields present are changed;
  `clear_assignee: true` removes the assignee. An empty update, or
  `assignee_id` together with `clear_assignee`, -> 400; 404 as above.
- `DELETE /tasks/:id` -> 204, no body; 404 as above.
- Task fields: `id, owner_id, assignee_id (nullable), title,
  description, status, created_at, updated_at`. Dates are RFC 3339
  (Go `time.Time`), with fractional seconds when non-zero — the app's
  decoder accepts both forms.
- Every error body is `{ "error": "..." }`.

One Swift naming note: the model is called `TaskItem`, not `Task`,
because Swift's concurrency `Task` type would collide with it in
every view that starts async work.

## Networking notes

- `NSAllowsLocalNetworking` is set in `Info.plist`: the app may use
  plain http only to localhost / the local network, which is exactly
  the Suz / local backend. A public backend must be https — reaching
  a public http host is blocked by App Transport Security on purpose.
- The JWT lives in the Keychain (generic-password item
  `com.mohebro.TaskManager.token`, account `jwt`). The base URL lives
  in UserDefaults; it is an address, not a secret.

## CI

GitHub Actions runs on every pull request to `master` and every push
to `master`: SwiftLint `--strict`, SwiftFormat `--lint`, `xcodebuild
build` on the iOS Simulator, `xcodebuild test` on a simulator picked
from the runner (with the `xcresult` uploaded), and an informational
`xccov` coverage report.

The workflow file (`.github/workflows/ci.yml`) is **not** in this PR:
the Muse GitHub App cannot push workflow files (403, same as the
backend CI file). Neo adds it from the GitHub web UI; after that,
push any commit to the PR branch (or close/reopen the PR) to trigger
the first run. The full workflow content was handed to Mouri with
this PR.

CI does **not** do: archive / `.ipa` / TestFlight (needs a
distribution certificate + provisioning — separate decision and
secrets, later with Neo), or real-device tests (needs a device farm).

## Checks (local, on a Mac with Xcode)

```bash
xcodebuild build -project TaskManager.xcodeproj -scheme TaskManager \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
xcodebuild test -project TaskManager.xcodeproj -scheme TaskManager \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO
swiftlint --strict
swiftformat --lint .
```
