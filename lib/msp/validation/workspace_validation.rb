# frozen_string_literal: true

module Msp
  module Validation
    module WorkspaceValidation
      extend ActiveSupport::Concern

      module ClassMethods
        def validate_workspace_id(mod:, message:, **options)
          validate(options) do
            errors.add(:workspace_id, message: message, workspace_id: workspace_id) unless WorkspaceStrategies::Identifier.new(module_type: mod).allowed_workspace_ids.include?(workspace_id)
          end
        end
      end
    end
  end
end
