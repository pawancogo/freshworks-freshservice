# frozen_string_literal: true

module Policy
  module Ticket
    class XlaPolicy < ApplicationRecord
      include ::Policy::Concerns::BasePolicy
      include ::Policy::Concerns::Escalations

      # Scope to only ticket + xla_policy records
      default_scope -> {
        where(
          module_type: ::Policy::Constants::MODULE_TYPE[:ticket],
          policy_type: ::Policy::Constants::POLICY_TYPE[:xla_policy]
        )
      }

      belongs_to_account
      belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :ticket_xla_policies

      before_validation :assign_position_for_activation, if: :requires_position_for_activation?

      private

      def requires_position_for_activation?
        active? && position.blank?
      end

      def assign_position_for_activation
        max_position = self.class.where(workspace_id: workspace_id).maximum(:position)
        self.position = max_position.to_i + 1
      end
    end
  end
end
