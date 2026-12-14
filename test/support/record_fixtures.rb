# frozen_string_literal: true

# Phase 3 stand-ins: users with the attributes record rules read, records,
# a policy with if: lines, and a fake relation for list filters.

# A user as Hanami's repo would load it: roles plus what the rules compare.
StaffUser = Data.define(:id, :roles, :company_id, :project_ids)

# A record as a ROM struct would carry it.
WorkOrder = Data.define(:id, :company_id, :technician_id, :project_id, :status)

# Records the calls a repo's relation would receive, as readable text, so a
# test can compare the filter with what it expects. No database needed.
class FakeRelation
  attr_reader :query

  def initialize(query = "work_orders")
    @query = query
  end

  def where(condition)
    FakeRelation.new("#{query} WHERE #{FakeRelation.describe(condition)}")
  end

  def union(other)
    FakeRelation.new("(#{query}) UNION (#{other.query})")
  end

  # {company_id: 3, status: ["open"]} -> "company_id = 3 AND status = [\"open\"]"
  def self.describe(condition)
    return condition.to_s unless condition.is_a?(Hash)

    condition.map { |column, value| "#{column} = #{value.inspect}" }.join(" AND ")
  end
end

module Testapp
  module Actions
    module WorkOrders
      class Index < FakeAction
        # index_scope is private, as in a real action; the tests call it
        # through this method, the way the action's handle would.
        def list_filter(user)
          index_scope(user)
        end
      end

      class Show < FakeAction; end

      class Update < FakeAction; end

      class Destroy < FakeAction; end
    end
  end

  module Policies
    class WorkOrdersPolicy < Rokku::Policy
      # Office roles: their own company
      allow :index, :show, roles: %w[dispatcher viewer], if: same(:company_id)

      # Technician: work orders assigned to them, plus open ones in their company
      allow :index, :show, roles: %w[technician], if: owner(:technician_id)
      allow :index, roles: %w[technician], if: [same(:company_id), state(:status, %w[open])]
      allow :update, roles: %w[technician], if: [owner(:technician_id), state(:status, %w[open in_progress])]

      # Project manager: work orders of their projects
      allow :index, :update, roles: %w[project_manager], if: within(:project_id)

      # Admin: everything, no conditions
      allow :index, :show, :update, :destroy, roles: %w[admin]
    end
  end
end
