# frozen_string_literal: true

module Rokku
  # The seven REST actions and the policy method each one calls.
  #
  # An explicit table instead of building "#{action}?" at runtime, so a grep
  # for :update? leads here. Any other action (Archive, MarkDone) has no entry:
  # pass permission: :archive? to authorized? / authorize! instead.
  module RestActions
    PERMISSIONS = {
      "new" => :new?,
      "create" => :create?,
      "show" => :show?,
      "index" => :index?,
      "edit" => :edit?,
      "update" => :update?,
      "destroy" => :destroy?
    }.freeze

    # "Update", "update" and :update all give :update?; anything else gives nil.
    def self.permission_for(action_name)
      key = action_name.to_s.downcase
      PERMISSIONS[key]
    end
  end
end
