# frozen_string_literal: true

module Policy
  module Ticket
    class XlaPolicyBlueprint < ::Policy::PolicyBlueprint
      # XLA: dedicated view so field order is not affected by parent :common merge.
      # Order: identity and meta first, then condition_data, action_data, escalations. No draft_policy.
      # escalations comes from policy.escalation.escalation_config (escalations table), not policy_details.
      view :xla_common do
        fields :id, :name, :description, :module_type, :policy_type, :workspace_id,
               :created_by, :updated_by, :created_at, :updated_at, :position, :active,
               :is_default, :status, :api_name
        field :condition_data do |policy|
          policy.condition_data
        end
        field :action_data do |policy, options|
          if options.fetch(:normalize_action_data, true)
            ::Policy::Policies::Ticket::XlaActionDataNormalizer.expand_to_response_format(policy.action_data)
          else
            policy.action_data
          end
        end
        field :escalations do |policy|
          policy.escalations
        end
      end

      view :list_compact do
        fields :id, :name, :description, :position, :active
      end
    end
  end
end
