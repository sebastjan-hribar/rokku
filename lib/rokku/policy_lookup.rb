# frozen_string_literal: true

module Rokku
  # Finds the policy class from namespace + resource (the standard pattern).
  # Skipped when authorized? / authorize! get a policy: argument.
  #
  # One name per action, in <Ns>::Policies::, with the resource kept as
  # modules, so app/policies/ mirrors app/actions/:
  #   Fsm::Actions::WorkOrders::Update   -> Fsm::Policies::WorkOrdersPolicy
  #   Fsm::Actions::Admin::Users::Index  -> Fsm::Policies::Admin::UsersPolicy
  #                                         (app/policies/admin/users_policy.rb)
  #
  # One convention instead of options: a flat Fsm::Policies::AdminUsersPolicy
  # is not looked for. Neither is the Rokku 2 location (<Ns>::<Res>Policy,
  # outside Policies::): on Hanami 3 that only works if the app loads policy
  # files itself, and eager loading raises Zeitwerk::NameError. Apps that keep
  # their policies there must stay on Rokku 2.
  module PolicyLookup
    # The resource parts are joined with "::" so they stay modules: a nested
    # action's policy lives in a folder that mirrors app/actions/.
    #   namespace "Fsm", resource ["Admin", "Users"] -> "Fsm::Policies::Admin::UsersPolicy"
    def self.policy_name(namespace:, resource:)
      "#{namespace}::Policies::#{resource.join("::")}Policy"
    end

    # A missing policy is a setup error, not a denial: raising makes the test
    # suite fail at once, instead of every request being quietly refused.
    def self.find!(namespace:, resource:, action_class_name:)
      name = policy_name(namespace: namespace, resource: resource)
      policy_class = resolve(name)
      return policy_class if policy_class

      raise PolicyNotFound.new(policy_name: name, action_class_name: action_class_name)
    end

    # Asking first turns "missing" into nil, because const_get raises
    # NameError for a constant that doesn't exist. const_defined? also sees
    # policies Zeitwerk hasn't loaded yet; const_get then loads the file.
    def self.resolve(name)
      return nil unless Object.const_defined?(name)

      Object.const_get(name)
    end
  end
end
