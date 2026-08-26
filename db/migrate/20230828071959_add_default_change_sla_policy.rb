# frozen_string_literal: true
class AddDefaultChangeSlaPolicy < ActiveRecord::Migration[5.2]
  shard :all
  SLA_DETAILS = [
    {
      name: 'Sla for low priority',
      priority: 1,
      resolution_time: 1209600, #2 Weeks
      override_bhrs: false,
      resolution_time_unit: 3 # days
    },

    {
      name: 'Sla for medium priority',
      priority: 2,
      resolution_time: 604800, #1 week
      override_bhrs: false,
      resolution_time_unit: 3 # days
    },

    {
      name: 'Sla for high priority',
      priority: 3,
      resolution_time: 259200, # 3 days
      override_bhrs: false,
      resolution_time_unit: 2 # hours
    },

    {
      name: 'Sla for urgent priority',
      priority: 4,
      resolution_time: 86400, #24 hours
      override_bhrs: false,
      resolution_time_unit: 2 # hours
    }
  ]

  SLA_POLICY = {
    name: 'Default SLA Policy - Changes',
    description: 'default policy',
    is_default: true,
    sla_details_attributes: SLA_DETAILS
  }

  class << self
    
    def scoper(account)
      if Workspace.multi_workspace_mode?
        account.global_workspace_from_cache.make_current
      elsif Workspace.single_workspace_mode
        Workspace.primary_workspace.make_current
      else
        account
      end
    end
    def up       
      AccountIterator.each(joins: :subscription) do |account|
        begin
          return unless account.sla_policies.change_default.nil?
          default_policy = scoper(account).sla_policies.change.default.new(SLA_POLICY)
          default_policy.save!
        ensure
          Workspace.reset_current
        end
      end
    end

    def down
      AccountIterator.each(joins: :subscription) do |account|
        account.sla_policies.change.default.destroy_all
      end
    end
  end
end
