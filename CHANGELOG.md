# Changelog

All notable changes to Rokku are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Rokku uses [Semantic Versioning](https://semver.org/).

## [Unreleased] — 3.0.0

Phase 1 of Rokku 3: Hanami 3 compatibility fixes. Existing Rokku 2 policies keep working.

### Added

- `permission: :archive?` for custom (non-REST) actions: names the policy method to call.
- `policy:` escape hatch: `authorized?(user, policy: Fsm::Policies::WorkOrdersPolicy, action: :update)` skips reading the class name, for classes that don't follow `<App>::Actions::<Resource>::<Action>` or checks against another policy.
- `authorize!(user)`: raises `Rokku::NotSignedIn` for a signed-out user and `Rokku::NotAuthorized` when the role check fails, so a base action can map them once (redirect to sign-in / 403) in `handle_exception`.
- Error classes under `Rokku::Error`: `NotSignedIn`, `NotAuthorized`, `PolicyNotFound`, `TargetNotInferable`.
- Roles are read from `user.roles` only (an array, or a single string as in Rokku 2) and normalised to strings. A user object without `roles` raises `Rokku::Error`: that is a setup mistake, not a denial.
- Nested actions such as `Fsm::Actions::Admin::Users::Index` are checked against `Fsm::Policies::AdminUsersPolicy` or `Fsm::Policies::Admin::UsersPolicy`.

### Changed

- Reading the policy from the action's class name stays the standard pattern: one `before :check_authorization` in the base action covers every route. The class name is anchored on the `Actions` segment instead of fixed positions, and errors list every policy name Rokku tried.
- **Breaking for custom actions:** Rokku no longer builds the method name at runtime (`"#{action.downcase}?"`). The seven REST actions map through an explicit table (`Rokku::RestActions::PERMISSIONS`); any other action (`Archive`, `MarkDone`) must pass `permission: :archive?`, otherwise it is denied with a warning.
- The generator writes policies as `<App>::Policies::<Name>Policy` (and `<Slice>::Policies::<Name>Policy`), which is where Hanami's autoloader expects them. Rokku still finds policies in the old `<App>::<Name>Policy` location.
- Generated policies start with empty role lists instead of commented-out ones, so an untouched policy denies everyone.
- In manual mode, only the keywords you pass (`namespace:`, `resource:`, `action:`) are overridden; the others are inferred from the action.
- Requires Ruby 3.3 or newer (as Hanami 3 does).
- The gem installs only the `rokku` executable (it also installed `console` and `setup` before).

### Fixed

- A signed-out user (`nil`) is denied instead of raising `NoMethodError`.
- A role list left commented out in a policy denies instead of raising `NoMethodError`.
- An action without a matching policy method (e.g. a custom `Archive`) is denied, with a warning outside production.
- A missing policy raises `Rokku::PolicyNotFound` naming every constant Rokku looked for.

### Upgrade notes

- Move policies into the `Policies` module (`Myapp::TasksPolicy` → `Myapp::Policies::TasksPolicy`). Until then, `Myapp::App.autoloader.eager_load` raises `Zeitwerk::NameError`.
- Policies take roles in `initialize`, so keep Hanami from registering them as container components:

  ```ruby
  # config/app.rb
  config.no_auto_register_paths += ["policies"]
  ```

## [2.0.0]

- Hanami 2.x support.
