# frozen_string_literal: true

module Rokku
  # The argument checks that allow, permit, permit_values and
  # Rokku::Middleware share. They run while a policy or the app loads, so a
  # mistake stops the boot with a message instead of failing a request.
  #
  # owner: names who is being checked (the policy class, Rokku::Middleware),
  # so the message says which file to open.
  module Validate
    # roles: a list of role names, as stored in the users' text[] column.
    # An empty list is allowed: it denies everyone.
    def self.roles!(roles:, owner:)
      return if roles.is_a?(Array) && roles.all?(String)

      raise Error, "#{owner}: roles is a list of role names, e.g. roles: %w[admin dispatcher]. Got #{roles.inspect}."
    end

    # actions: at least one, each a symbol (allow :index, :show / permit :update).
    # line: the DSL word, so the message shows the line to write.
    def self.actions!(actions:, owner:, line:)
      if actions.empty?
        raise Error, "#{owner}: #{line.capitalize} needs at least one action, e.g. #{line} :index."
      end

      invalid_actions = actions.reject { |action| action.is_a?(Symbol) }
      return if invalid_actions.empty?

      raise Error, "#{owner}: Actions are symbols, e.g. #{line} :index. Got #{invalid_actions.inspect}."
    end
  end
end
