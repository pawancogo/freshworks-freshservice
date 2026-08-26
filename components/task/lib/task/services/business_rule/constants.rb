# frozen_string_literal: true

module Task
  module Services
    module BusinessRule
      module Constants
        ENTITY_SERIALIZER_FIELDS = [
          :status, :group_id, :title, :workspace_id, :description,
          :owner_id, :user_id, :planned_start_date, :planned_end_date, :planned_effort,
          :due_date, :custom_field_attributes, :notify_before
        ].freeze
      end
    end
  end
end
