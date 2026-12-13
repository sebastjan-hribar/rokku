# Changelog

All notable changes to Rokku are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Rokku uses [Semantic Versioning](https://semver.org/).

## [Unreleased] — 3.0.0

Phase 1 of Rokku 3: Hanami 3 compatibility fixes, built on convention over configuration. Role-list policies keep working once they live in `Policies::`.

### Added

- Custom actions work without configuration: the policy method is the action's name in snake_case (`MarkDone` → `mark_done?`).
- `authorize!(user)`: raises `Rokku::NotSignedIn` for a signed-out user and `Rokku::NotAuthorized` when the role check fails, so a base action can map them once (redirect to sign-in / 403) in `handle_exception`.
- Error classes under `Rokku::Error`: `NotSignedIn`, `NotAuthorized`, `PolicyNotFound`, `TargetNotInferable`.
- Roles are read from `user.roles`, which must be an array of role names. A user object without `roles`, or with roles that aren't an array, raises `Rokku::Error`.
- Nested actions such as `Fsm::Actions::Admin::Users::Index` are checked against `Fsm::Policies::Admin::UsersPolicy` (`app/policies/admin/users_policy.rb`, mirroring `app/actions/`). One name per action; a flat `AdminUsersPolicy` is not looked for.

### Changed

- **Breaking: convention over configuration.** `authorized?(user)` and `authorize!(user)` take only the user; Rokku 2's `namespace:`, `resource:` and `action:` are gone. Everything comes from the action's class name, so one `before :check_authorization` in the base action covers every route. Anything that breaks the convention raises a `Rokku::Error` saying what to change; only facts about the request (signed out, wrong role) deny.
- **Breaking:** Rokku looks for policies only in `<App>::Policies::` (and `<Slice>::Policies::`), which is where Hanami's autoloader expects them. The Rokku 2 location `<App>::<Name>Policy` is no longer searched; apps that keep it stay on Rokku 2. The generator writes the new location.
- Generated policies start with empty role lists instead of commented-out ones, so an untouched policy denies everyone.
- Requires Ruby 3.3 or newer (as Hanami 3 does).
- The gem installs only the `rokku` executable (it also installed `console` and `setup` before).

### Fixed

- A signed-out user (`nil`) is denied instead of raising `NoMethodError`.
- A role list left commented out in a policy raises `Rokku::Error` naming the policy method, instead of a cryptic `NoMethodError` from inside the policy.
- An action without a matching policy method (e.g. a custom `Archive`) raises `Rokku::Error` saying which method to add.
- A missing policy raises `Rokku::PolicyNotFound` naming the policy class Rokku expected.

### Upgrade notes

- Required: call `authorized?(user)` / `authorize!(user)` without keyword arguments, and give users a `roles` array.
- Required: move every policy into the `Policies` module (`Myapp::TasksPolicy` → `Myapp::Policies::TasksPolicy`; the file stays in `app/policies/`). Rokku 3 raises `Rokku::PolicyNotFound` for a policy left outside it.
- Policies take roles in `initialize`, so keep Hanami from registering them as container components:

  ```ruby
  # config/app.rb
  config.no_auto_register_paths += ["policies"]
  ```

## [2.0.0]

- Hanami 2.x support.
