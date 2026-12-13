# Changelog

All notable changes to Rokku are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Rokku uses [Semantic Versioning](https://semver.org/).

## [Unreleased] — 3.0.0

Rokku 3, phases 1 and 2: Hanami 3 compatibility, convention over configuration, and policies written as `allow` lines.

### Added

- `Rokku::Policy`, the parent class for every policy. A policy lists which roles may run which actions, one `allow` line each:

  ```ruby
  module Fsm
    module Policies
      class WorkOrdersPolicy < Rokku::Policy
        allow :index, :show, roles: %w[admin dispatcher technician]
        allow :destroy,      roles: %w[admin]
        allow :mark_done,    roles: %w[technician]
      end
    end
  end
  ```

  Several lines for the same action are combined with OR. An empty role list denies everyone. The rules are fixed the first time the policy is used.
- `rules_for(role)` shows what a role may do, for the console: `WorkOrdersPolicy.rules_for("technician") # => {index: [], show: [], mark_done: []}`. Each value lists the record conditions (none yet).
- Custom actions work without configuration: the action name in `allow` is the action's class name in snake_case (`MarkDone` → `allow :mark_done`).
- `authorize!(user)`: raises `Rokku::NotSignedIn` for a signed-out user and `Rokku::NotAuthorized` when the role check fails, so a base action can map them once (redirect to sign-in / 403) in `handle_exception`.
- Error classes under `Rokku::Error`: `NotSignedIn`, `NotAuthorized`, `PolicyNotFound`, `TargetNotInferable`.
- Roles are read from `user.roles`, which must be an array of role names. A user object without `roles`, or with roles that aren't an array, raises `Rokku::Error`.
- Nested actions such as `Fsm::Actions::Admin::Users::Index` are checked against `Fsm::Policies::Admin::UsersPolicy` (`app/policies/admin/users_policy.rb`, mirroring `app/actions/`). One name per action; a flat `AdminUsersPolicy` is not looked for.

### Changed

- **Breaking: policies are written as `allow` lines.** Rokku 2's role lists (`@authorized_roles_for_*` and one method per action) are no longer read; a policy that doesn't inherit from `Rokku::Policy` raises `Rokku::Error`. The generator writes the new format.
- **Breaking: convention over configuration.** `authorized?(user)` and `authorize!(user)` take only the user; Rokku 2's `namespace:`, `resource:` and `action:` are gone. Everything comes from the action's class name, so one `before :check_authorization` in the base action covers every route. Anything that breaks the convention raises a `Rokku::Error` saying what to change; only facts about the request (signed out, wrong role) deny.
- **Breaking:** Rokku looks for policies only in `<App>::Policies::` (and `<Slice>::Policies::`), which is where Hanami's autoloader expects them. The Rokku 2 location `<App>::<Name>Policy` is no longer searched; apps that keep it stay on Rokku 2. The generator writes the new location.
- Requires Ruby 3.3 or newer (as Hanami 3 does).
- The gem installs only the `rokku` executable (it also installed `console` and `setup` before).

### Fixed

- A signed-out user (`nil`) is denied instead of raising `NoMethodError`.
- An untouched generated policy denies everyone (empty role lists) instead of crashing with `NoMethodError`, as a commented-out Rokku 2 role list did.
- An action without an `allow` line (e.g. a custom `Archive`) raises `Rokku::Error` saying which line to add.
- A missing policy raises `Rokku::PolicyNotFound` naming the policy class Rokku expected.

### Upgrade notes

- Required: call `authorized?(user)` / `authorize!(user)` without keyword arguments, and give users a `roles` array.
- Required: move every policy into the `Policies` module (`Myapp::TasksPolicy` → `Myapp::Policies::TasksPolicy`; the file stays in `app/policies/`). Rokku 3 raises `Rokku::PolicyNotFound` for a policy left outside it.
- Required: rewrite each policy as `class TasksPolicy < Rokku::Policy` with one `allow` line per action. Each `@authorized_roles_for_update = %w[admin]` becomes `allow :update, roles: %w[admin]`, and the `update?` methods go.
- Keep Hanami from registering policies as container components:

  ```ruby
  # config/app.rb
  config.no_auto_register_paths += ["policies"]
  ```

## [2.0.0]

- Hanami 2.x support.
