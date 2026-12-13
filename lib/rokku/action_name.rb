# frozen_string_literal: true

module Rokku
  # The action name a policy's allow lines use: the last part of the action's
  # class name in snake_case.
  #   "Update"    -> :update
  #   "Index"     -> :index
  #   "MarkDone"  -> :mark_done
  #
  # A documented exception to "Explicit over magic": the name is built from
  # the action's class name, the same way the policy name is. One rule instead
  # of a table plus an option, and custom actions just work.
  module ActionName
    def self.for(class_name_segment)
      # "MarkDone" -> ["Mark", "Done"]: a word starts at each capital letter.
      words = class_name_segment.scan(/[A-Z][a-z0-9]*/)
      snake_case = words.map(&:downcase).join("_")
      snake_case.to_sym
    end
  end
end
