# frozen_string_literal: true

module Rokku
  # The policy method an action asks: the action's name in snake_case with a
  # question mark.
  #   "Update"    -> :update?
  #   "Index"     -> :index?
  #   "MarkDone"  -> :mark_done?
  #
  # A documented exception to "Explicit over magic": the method name is built
  # from the action's class name, the same way the policy name is. One rule
  # instead of a table plus an option, and custom actions just work. The name
  # is only ever called after LegacyCheck has checked that the policy defines it.
  module PolicyMethod
    def self.for(action_name)
      # "MarkDone" -> ["Mark", "Done"]: a word starts at each capital letter.
      words = action_name.scan(/[A-Z][a-z0-9]*/)
      snake_case = words.map(&:downcase).join("_")
      :"#{snake_case}?"
    end
  end
end
