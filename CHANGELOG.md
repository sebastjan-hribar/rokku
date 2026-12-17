# Changelog

All notable changes to Rokku are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Rokku uses [Semantic Versioning](https://semver.org/).

## [Unreleased] — 3.0.0

Rokku 3, phases 1 to 4 and 7: Hanami 3 compatibility, convention over configuration, policies written as `allow` lines, record rules, field rules, and a Rack middleware.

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
- Record rules after `if:`: `owner(:technician_id)`, `same(:company_id)`, `within(:project_id)` (reads `user.project_ids`) and `state(:status, %w[open])`. A list means all must hold:

  ```ruby
  allow :update, roles: %w[technician], if: [owner(:technician_id), state(:status, %w[open in_progress])]
  ```

  Rules never query the database: the user and the record must carry the values. A `nil` on the user never matches.
- `authorize!(user, record: work_order)` and `authorized?(user, record: work_order)` check one record against the `if:` rules. Without a record they stay the role check, so the base action's `before` hook passes a role whose lines are conditional, and the action checks the record once it has loaded it. A `nil` record raises `Rokku::Error` (return 404 first).
- `index_scope(user)` returns the list filter from the policy's `index` lines, for the repo: `user_repo.all_by_name(scope: index_scope(current_user))`. Conditions become `where` calls, several lines are joined with `union`, an unconditional line leaves the relation unchanged, and a role without an `index` line gets no rows.
- Field rules: `permit` says which fields a role may set in an action, `permit_values` which values a role may give a field. A field no `permit` line names can't be set by anyone.

  ```ruby
  permit :create, :update, fields: %i[name surname email], roles: %w[super_admin company_admin translator]
  permit :create, :update, fields: %i[company_id], roles: %w[super_admin]
  permit_values :roles, roles: %w[company_admin], only: %w[company_admin company_pm translator]
  ```
- `permitted_params(user, params: request.params[:user])` in a create or update action returns the validated params (symbol keys; string keys raise `Rokku::Error`), or raises `Rokku::NotAuthorized` (403) for a field or value the role may not set, naming it (`…: field company_id`). Hanami's `params` block still declares and validates the params.
- `field_permissions(user)` in a new or edit action returns what the form may show, for the view: `permissions.field?(:company_id)`, `permissions.value?(:roles, "translator")`. New uses the create lines, edit the update lines.
- `Rokku::Middleware`: a role check for mounted Rack apps without Hanami actions, such as the Sidekiq dashboard. Signed out or a user that no longer exists: redirect to `/login`; wrong role: 403. An error while loading the user is not hidden.

  ```ruby
  Sidekiq::Web.use Rokku::Middleware,
    roles: %w[super_admin],
    load_user: ->(user_id) { Hanami.app["repos.user_repo"].find_by_id(user_id) }
  mount Sidekiq::Web, at: "/sidekiq"
  ```

  The user id is read from `session[:current_user]` and signed-out visitors go to `/login`; neither is configurable.
- `rules_for(role)` shows what a role may do, for the console: `WorkOrdersPolicy.rules_for("technician") # => {index: [[owner(:technician_id)]], update: [[owner(:technician_id), state(:status, ["open"])]]}`. Each value has one group of conditions per `allow` line; `[[]]` is a line without `if:`. `fields_for(role)` and `values_for(role)` do the same for the `permit` and `permit_values` lines.
- Custom actions work without configuration: the action name in `allow` is the action's class name in snake_case (`MarkDone` → `allow :mark_done`).
- `authorize!(user)`: raises `Rokku::NotSignedIn` for a signed-out user and `Rokku::NotAuthorized` when the role check fails, so a base action can map them once (redirect to sign-in / 403) in `handle_exception`.
- Error classes under `Rokku::Error`: `NotSignedIn`, `NotAuthorized`, `PolicyNotFound`, `TargetNotInferable`.
- Roles are read from `user.roles`, which must be an array of role names. A user object without `roles`, or with roles that aren't an array, raises `Rokku::Error`.
- Nested actions such as `Fsm::Actions::Admin::Users::Index` are checked against `Fsm::Policies::Admin::UsersPolicy` (`app/policies/admin/users_policy.rb`, mirroring `app/actions/`). One name per action; a flat `AdminUsersPolicy` is not looked for.

### Changed

- **Breaking: policies are written as `allow` lines.** Rokku 2's role lists (`@authorized_roles_for_*` and one method per action) are no longer read; a policy that doesn't inherit from `Rokku::Policy` raises `Rokku::Error`. The generator writes the new format.
- **Breaking: convention over configuration.** `authorized?` and `authorize!` take the user and, optionally, `record:`; Rokku 2's `namespace:`, `resource:` and `action:` are gone (passing them raises `ArgumentError`). Everything comes from the action's class name, so one `before :check_authorization` in the base action covers every route. Anything that breaks the convention raises a `Rokku::Error` saying what to change; only facts about the request (signed out, wrong role) deny.
- **Breaking:** Rokku looks for policies only in `<App>::Policies::` (and `<Slice>::Policies::`), which is where Hanami's autoloader expects them. The Rokku 2 location `<App>::<Name>Policy` is no longer searched; apps that keep it stay on Rokku 2. The generator writes the new location.
- Requires Ruby 3.3 or newer (as Hanami 3 does).
- The gem installs only the `rokku` executable (it also installed `console` and `setup` before).

### Fixed

- A signed-out user (`nil`) is denied instead of raising `NoMethodError`.
- An untouched generated policy denies everyone (empty role lists) instead of crashing with `NoMethodError`, as a commented-out Rokku 2 role list did.
- An action without an `allow` line (e.g. a custom `Archive`) raises `Rokku::Error` saying which line to add.
- A missing policy raises `Rokku::PolicyNotFound` naming the policy class Rokku expected.

### Upgrade notes

- Required: drop Rokku 2's `namespace:`, `resource:` and `action:` keywords (they now raise `ArgumentError`), pass a record as `record:`, and give users a `roles` array.
- Required: move every policy into the `Policies` module (`Myapp::TasksPolicy` → `Myapp::Policies::TasksPolicy`; the file stays in `app/policies/`). Rokku 3 raises `Rokku::PolicyNotFound` for a policy left outside it.
- Required: rewrite each policy as `class TasksPolicy < Rokku::Policy` with one `allow` line per action. Each `@authorized_roles_for_update = %w[admin]` becomes `allow :update, roles: %w[admin]`, and the `update?` methods go.
- Keep Hanami from registering policies as container components:

  ```ruby
  # config/app.rb
  config.no_auto_register_paths += ["policies"]
  ```

## [2.0.0]

### Changed

- **Breaking:** supports Hanami ~> 2.0 applications only. For Hanami 1.3, use Rokku 0.7.0.
- **Breaking:** application policies are created in `app/policies`, slice policies in `slices/<slice>/policies`.
- **Breaking:** Rokku must be included in the base action explicitly: `include Hanami::Rokku`.
- **Breaking:** Rokku no longer relies on an instance variable such as `@user`; the user is passed to the method as an argument.

## [0.7.0]

### Changed

- Policies are scoped under the application module, so two applications can each have a `Dashboard` policy.
- README update.

## [0.6.0]

### Added

- `commands.rb` behind `bin/rokku`.

### Changed

- Roles may be a string or an array.
- Tests refactored; small style changes.

## [0.5.1]

### Changed

- README update; tests refactored.

## [0.5.0]

### Added

- Rokku moved out of Tachiban into its own gem.
